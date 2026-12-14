#!/usr/bin/env python3
"""Kokoro TTS worker for Gerry Deck.

Runs only on 127.0.0.1. The PowerShell deck agent proxies /tts requests here
so the ONNX model and ef_dora voice stay loaded between phrases.
"""

import argparse
import base64
import hashlib
import json
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

import soundfile as sf
from kokoro_onnx import Kokoro

VOICE = "ef_dora"
LANG = "es"
COMMON_PHRASES = [
    "Aquí estoy, Gerry.",
    "Va, lo cancelo.",
    "Listo, Gerry.",
    "Te escucho, Gerry.",
    "Bueno, vamos a trabajar.",
    "Vale, cuídate.",
    "Hola, Gerry. Soy Muse. Así te voy a hablar, con calma y clarito.",
]


class KokoroWorker:
    def __init__(self, root: Path, model: Path, voices: Path, cache: Path):
        self.root = root
        self.model = model
        self.voices = voices
        self.cache = cache
        self.cache.mkdir(parents=True, exist_ok=True)
        self.lock = threading.Lock()
        self.started_at = time.time()
        self.engine = Kokoro(str(model), str(voices))
        available = getattr(self.engine, "voices", {})
        if VOICE not in available:
            raise RuntimeError(f"La voz {VOICE} no está en {voices}")
        self.voice_count = len(available)

    def status(self):
        return {
            "ok": True,
            "installed": True,
            "voiceReady": True,
            "engine": "kokoro",
            "voice": VOICE,
            "lang": LANG,
            "root": str(self.root),
            "modelPath": str(self.model),
            "voicesPath": str(self.voices),
            "cachePath": str(self.cache),
            "voiceCount": self.voice_count,
            "uptimeSec": round(time.time() - self.started_at, 1),
            "error": "",
        }

    def synthesize(self, text: str, rate: float = 0.96):
        started = time.time()
        text = " ".join(str(text or "").split())[:600].strip()
        if not text:
            return {"ok": False, "engine": "kokoro", "voice": VOICE,
                    "error": "sin_texto", "ms": 0}
        try:
            speed = float(rate)
        except (TypeError, ValueError):
            speed = 0.96
        speed = max(0.8, min(1.1, speed))
        key = hashlib.sha256(
            f"{VOICE}|{LANG}|{speed:.3f}|{text}".encode("utf-8")
        ).hexdigest()
        cache_file = self.cache / f"{key}.wav"
        cached = cache_file.exists() and cache_file.stat().st_size > 44
        if not cached:
            with self.lock:
                # Another request may have filled the cache while waiting.
                if not (cache_file.exists() and cache_file.stat().st_size > 44):
                    samples, sample_rate = self.engine.create(
                        text, voice=VOICE, speed=speed, lang=LANG
                    )
                    tmp = cache_file.with_suffix(".tmp.wav")
                    sf.write(str(tmp), samples, sample_rate, format="WAV")
                    tmp.replace(cache_file)
        audio = base64.b64encode(cache_file.read_bytes()).decode("ascii")
        return {
            "ok": True,
            "cached": cached,
            "installed": True,
            "voiceReady": True,
            "engine": "kokoro",
            "voice": VOICE,
            "lang": LANG,
            "audio": audio,
            "mime": "audio/wav",
            "error": "",
            "ms": round((time.time() - started) * 1000),
        }

    def prewarm(self):
        results = []
        for phrase in COMMON_PHRASES:
            try:
                result = self.synthesize(phrase, 0.96)
                results.append({
                    "text": phrase,
                    "ok": bool(result.get("ok")),
                    "cached": bool(result.get("cached")),
                    "ms": result.get("ms", 0),
                    "error": str(result.get("error", "")),
                })
            except Exception as exc:  # keep exact diagnostic for the deck
                results.append({
                    "text": phrase,
                    "ok": False,
                    "cached": False,
                    "ms": 0,
                    "error": f"{type(exc).__name__}: {exc}",
                })
        return {
            "ok": bool(results and all(item["ok"] for item in results)),
            "engine": "kokoro",
            "voice": VOICE,
            "phrases": results,
            "status": self.status(),
        }


def make_handler(worker: KokoroWorker):
    class Handler(BaseHTTPRequestHandler):
        server_version = "GerryDeckKokoro/5.6"

        def log_message(self, _format, *_args):
            return

        def send_json(self, payload, status=200):
            body = json.dumps(payload, ensure_ascii=False).encode("utf-8")
            self.send_response(status)
            self.send_header("Content-Type", "application/json; charset=utf-8")
            self.send_header("Content-Length", str(len(body)))
            self.send_header("Cache-Control", "no-store")
            self.end_headers()
            self.wfile.write(body)

        def read_json(self):
            length = int(self.headers.get("Content-Length") or 0)
            if length <= 0:
                return {}
            raw = self.rfile.read(length)
            try:
                return json.loads(raw.decode("utf-8"))
            except Exception:
                return {}

        def do_GET(self):
            if self.path.split("?", 1)[0] in ("/status", "/health"):
                self.send_json(worker.status())
            else:
                self.send_json({"ok": False, "error": "no_encontrado"}, 404)

        def do_POST(self):
            path = self.path.split("?", 1)[0]
            try:
                if path == "/tts":
                    obj = self.read_json()
                    self.send_json(worker.synthesize(obj.get("text", ""), obj.get("rate", 0.96)))
                elif path == "/prewarm":
                    self.read_json()
                    self.send_json(worker.prewarm())
                else:
                    self.send_json({"ok": False, "error": "no_encontrado"}, 404)
            except Exception as exc:
                self.send_json({
                    "ok": False,
                    "engine": "kokoro",
                    "voice": VOICE,
                    "error": "kokoro_error",
                    "detail": f"{type(exc).__name__}: {exc}",
                }, 500)

    return Handler


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--root", required=True)
    parser.add_argument("--model", required=True)
    parser.add_argument("--voices", required=True)
    parser.add_argument("--cache", required=True)
    parser.add_argument("--port", type=int, default=8767)
    args = parser.parse_args()
    worker = KokoroWorker(
        Path(args.root), Path(args.model), Path(args.voices), Path(args.cache)
    )
    server = ThreadingHTTPServer(("127.0.0.1", args.port), make_handler(worker))
    print(json.dumps(worker.status(), ensure_ascii=False), flush=True)
    server.serve_forever()


if __name__ == "__main__":
    main()

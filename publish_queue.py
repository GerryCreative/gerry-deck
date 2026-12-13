import json, subprocess, base64, sys, pathlib, datetime

def run(args):
    return json.loads(subprocess.check_output(["/opt/hatch/bin/spotify-api"] + args, text=True))

d = run(["get-queue"])

def item(x, creators=None):
    if not x:
        return None
    cs = creators if creators is not None else x.get("creators", [])
    return {
        "name": x.get("name"),
        "artist": ", ".join(c.get("name", "") for c in cs),
        "uri": x.get("uri"),
        "url": x.get("url"),
    }

currently = None
try:
    np = run(["now-playing"])
    if np.get("item"):
        currently = item(np["item"], np.get("creators", []))
except Exception:
    currently = None

queue = {
    "updatedAt": datetime.datetime.now(datetime.timezone.utc).isoformat(),
    "currently": currently,
    "queue": [item(x) for x in d.get("upcoming", [])[:30]],
}
pathlib.Path("/tmp/queue.json").write_text(json.dumps(queue, ensure_ascii=False))
sys.path.insert(0, str(pathlib.Path.home() / "workspace/custom-connectors/custom.github/bin"))
from github import call
st, cur = call("GET", "/repos/GerryCreative/phonebox-muse/contents/queue.json")
payload = {"message": "Cola Spotify deck", "content": base64.b64encode(json.dumps(queue, ensure_ascii=False).encode()).decode()}
if st == 200:
    payload["sha"] = cur.get("sha")
print(call("PUT", "/repos/GerryCreative/phonebox-muse/contents/queue.json", payload)[0], len(queue["queue"]))

# Gerry Deck — PhoneBox con Muse integrada

Versión simulada v1.0. Panel horizontal 12x6, páginas Home / Gerry Creative / Música / Muse / Shortcuts / Personalizar, swipe + tabs.

## Simulación
Abrir `index.html?sim=1` en navegador horizontal. En simulación todo lo de PC/Spotify es mock visible (registro en pantalla), fotos de ejemplo, datos GC reales desde data.json público.

## PC real
Agente PowerShell local `agent/agent.ps1` en 127.0.0.1:8766, whitelist, sin puertos públicos:
`/photos.json /photo /choose-folder /open /app /control /volume /spotify /now-playing /config`
Porta retrato: `Documents\phone box` recursivo, rota 15s. Accesos abren en PC. Spotify: teclas multimedia + búsqueda en laptop, ahora suena por sesión multimedia de Windows.

Instalador: `setup.ps1` (una línea tipo PhoneBox cuando se publique el repo). APK Android WebView horizontal: estructura en `android/`, pendiente compilar con GitHub Actions y probar en cel real.

## Muse voz
Al tocar avatar: va a conversación dentro del deck, reconocimiento es-MX si el navegador lo permite, TTS voz femenina es-MX/es-ES disponible, historial en texto, estados escuchando/pensando/hablando, tocar de nuevo interrumpe. Muse completa no corre local gratis: chat local responde comandos/datos; puente a Muse app solo si Gerry lo pide.

## Límites honestos
No probado aún en PC/cel de Gerry. Temperaturas/FPS requieren LibreHardwareMonitor/RTSS. Cola Spotify real requiere API/token; en simulación cola mock completa.

## Calidad de voz
Muse elige la mejor voz femenina es-MX/es-ES disponible, prefiere voces Google/Microsoft/naturales, habla a velocidad 0.96 con tono 1.03, en frases cortas con pausas, sin leer símbolos/emojis/URLs y con cantidades en palabras. En Personalizar se puede cambiar voz y velocidad y probar. La calidad final depende de las voces instaladas en el cel/PC; se recomienda la voz femenina de Google/Android en español si está disponible. Si suena robotizada, instalar/activar esa voz en Ajustes de texto a voz del teléfono.

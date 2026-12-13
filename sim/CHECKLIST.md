# Simulación v1.8 — Muse aprende preguntando
Test DOM/lógica node sim/test_deck.js: 38/38 PASS. JS node --check OK.
Nuevos checks v1.8:
- Desconocido “modo taller” → Muse pregunta: No sé qué es eso todavía. ¿Qué quieres que haga cuando me digas “modo taller”?
- Enseñanza “sube el volumen al 80” → confirma Ya aprendí; repetir “modo taller” ejecuta volumen PC 80%.
- Volumen directo “pon el volumen al 35 por ciento” funciona sin enseñar.
- Enseñar abrir MakerWorld y decir respuesta personalizada; repetir ejecuta.
- Lista de aprendidos en Personalizar con Borrar; borrar quita el comando.
- Se mantiene v1.7: cotizador, portada Spotify, estética, voz, etiquetas, slider, Home 10s, Guardar sync.
Aprendidos en config.learnedCommands, guardados y sincronizados con Guardar/saveAndSync.
SHA-256 index.html local: 1ce36046c868914d7f05d13d42b8fa6976ba9d2c2faf38bd9586d788e5b376cd
No probado en cel/PC real: enseñanza por voz real, volumen PC real, TTS audible.

## v2.0
- Porta retrato solo foto, sin nombre, object-fit fill, estatica sin scroll.
- Spotify now-playing: enumera sesiones WinRT, elige Spotify/Playing, Await-WinRT AsTask, fallback titulo ventana Spotify, panel refresca 2.5s y tolera vacios transitorios.
- Simulacion 42/42 PASS.

## v2.4 multi-órdenes
Simulación test_deck.js: 49/49 PASS. Pausa+bloquea, Queen+volumen80+MakerWorld, pedidos/ventas/filamento, 5 órdenes, desconocida ejecuta demás y pregunta para aprender, cotización no se rompe.

## v2.5
- Vocabulario amplio: pon/dale play, enciende/prende/continúa la música reproducen sin pausar si ya suena; apaga/para/detén/quita la música pausan sin encender si ya está en pausa; salta/brinca siguiente; regresa anterior.
- Cola: antes de saltar refresca queue.json + now-playing, recalcula por uri/título, si cambió/desactualizada avisa y no salta a ciegas; salto exacto dentro de la lista verificando now-playing.
- Salvapantallas nocturno 00:00-07:00: solo reloj tenue, tocar despierta, 10 s inactividad vuelve; fuera de horario Home a los 10 s.
- Comandos de Gerry sembrados por defecto, visibles y borrables en Personalizar (borrar no resiembra).
- Simulación test_deck.js: 71/71 PASS.

## v2.6 rutinas tipo Alexa/Google
- Por defecto: "ya me voy" silencia, bloquea PC y apaga pantalla. "ya llegué" / "vamos a chambear" / "vamos a trabajar" prenden pantalla, quitan silencio, volumen 30% y ponen Spotify; Windows no desbloquea con contraseña, queda en pantalla de bloqueo y Muse lo dice claro.
- Editor en Personalizar desde computadora: crear/editar/borrar, nombre, varias frases, descripción, agregar/quitar/reordenar acciones del catálogo, probar con botón, Guardar/sync.
- Voz/texto dispara rutinas; multi-órdenes y aprendizaje se mantienen.
- Simulación test_deck.js: 82/82 PASS.
- Espacio de Ajustes ajustes.html (solo configuración, móvil): rutinas, color, etiquetas, voz, accesos/íconos, carpeta foto, comandos aprendidos. Guardar publica config versionada al agente PC /config; deck polling agente+config remota cada 2 s, aplica sin recargar con confirmación visual. Sin token en navegador: config.json remoto lo publica Muse/cron, ajustes en red del agente sincroniza directo.
- Simulación: 85/85 PASS.

## v2.8 rutinas respuesta corta
- ya me voy -> "Vale, cuídate." acciones en fondo, sin listar
- ya llegué/a trabajar -> "Bueno, vamos a trabajar." acciones en fondo
- Respuesta configurable por rutina en deck Personalizar y Ajustes (rReply)
- Errores de rutina se avisan; éxitos no se listan. Multi-órdenes confirman breve
- Simulación 90/90 PASS, auto-update v2.8, setup15 respaldo auditado

## v2.9 respuestas inferidas + unmute/Spotify recovery
- Toda rutina sin reply manual (o reply genérico Va, Gerry) infiere respuesta corta por frase/nombre/descripción/acciones: buenas noches -> Vale, descansa; buenos días, modo cine/juego/fiesta/relax/estudio, ya me voy, a trabajar, etc. Reply manual manda. Acciones en fondo sin listar.
- Unmute/volumen deterministas Core Audio IAudioEndpointVolume SetMute/SetMasterVolumeLevelScalar, endpoint devuelve muted real; volumen con unmute=1. Fallback teclas solo si Core Audio falla, reportado honesto.
- Spotify colgado: agente detecta proceso Responding=false, cierra Spotify, reabre app PC, espera respuesta y ensure_play da play; orden ya llegué pantalla -> unmute -> volumen 30 -> Spotify recuperado play.
- Simulación 100/100 PASS.

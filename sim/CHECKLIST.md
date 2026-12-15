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

## v3.1 puente Muse + mascota viva
- Dile a Muse / recuérdame en mi teléfono -> inbox config+agente /inbox, respuesta Va, se lo paso a Muse en tu teléfono.
- Cron deck-muse-inbox cada 1m lee inbox.json/config.json phonebox-muse, deduplica y marca procesado.
- Lupe: 12 impresas, falta armar, $510 por cobrar.
- Animaciones: sentada, saludando, bailando audífonos/notas, escuchando/pensando/hablando, durmiendo salvapantallas; idle mirando/jugando/parpadea/bosteza/saluda ocasional, transiciones suaves.
- Simulación 123/123 PASS.

## v3.2 cámara frontal remota
- WebRTC PeerJS cloud 1.5.4; ningún frame va a GitHub.
- ID secreto local persistente gerry-deck-cam-<32 hex> en clave local separada, nunca en config/config.json; Personalizar muestra código para copiar al espacio.
- Interruptor Cámara remota desactivado por defecto; sin preview ni imagen de cámara en el deck.
- Solo contesta llamadas metadata {app:'gerry-deck-camera',version:1} estando activada; getUserMedia frontal 640x480 15fps audio:false; al colgar detiene tracks.
- Android permiso CAMERA pedido al activar; WebChromeClient solo concede a http://127.0.0.1:8766.

## v3.7 permiso cámara explícito
- Personalizar: estado Permiso de cámara concedido/no, botón Pedir permiso de cámara y Abrir ajustes de la app si denegado.
- Activar Cámara remota pide permiso nativo antes de iniciar PeerJS; callback Android onRequestPermissionsResult avisa a JS y solo entonces conecta.
- WebChromeClient concede video solo a origen local y solo si Android ya concedió CAMERA; audio solo si RECORD_AUDIO concedido.
- Si el panel se autoactualizó pero el APK es viejo sin puente MuseCamera, el deck lo dice y pide instalar v3.7 setup24.

- v4.1: rutinas/comandos visibles con origen/fecha, borrar individual/automáticas con tombstones; cámara TURN PeerJS, diagnóstico y respaldo fotos JPEG AES-GCM MQTT sin imagen en deck.

- v4.2 Muse despierta: finanzas/material/pedidos/filamento/reparto/rutinas con data.json vivo, fondo material=costo recuperado, efectivo=caja-por pagar.

## v4.5 Bambu Lab
- [x] Barra superior solo cuando una impresora imprime/pausa/prepara; oculta sin imprimir.
- [x] Dos impresoras simuladas: nombre, %, tiempo restante, capa/total y archivo.
- [x] Configuración en Personalizar: nombre, IP, serie y código de acceso por impresora.
- [x] Agente MQTT TLS puerto 8883 usuario bblp, reporte y pushall por serie.
- [x] Código guardado solo en PC/disco y enmascarado al leer configuración.
- [ ] Probar en impresoras reales de Gerry con IP/serie/código y confirmar si su firmware exige modo LAN/desarrollador.


## v4.8 Bambu diagnóstico
- [x] Personalizar: probar cada impresora, IP/puerto 8883, TLS, MQTT auth, serie, último reporte, estado idle/imprimiendo y error exacto.
- [x] Barra de prueba por impresora aunque no imprima; barra superior solo imprimiendo.
- [x] Polling sin solapar, errores visibles, guardar y probar sin caché.
- [ ] Probar en impresora real de Gerry y leer diagnóstico si no aparece progreso.

- [x] Auto-Home 20 s en todas las ventanas, incluida Personalizar/configuración; tocar, mover, deslizar o escribir reinicia el contador.

## v4.9 Bambu visible + Home deslizable
- Personalizar lista Impresoras guardadas con nombre/IP/serie/estado; guardar confirma y sincroniza PC->deck en segundos, polling config 3s/status 5s sin recargar.
- Barra fija arriba todas ventanas: imprimiendo nombre/%/restante; reposo conectada/en reposo, sin tapar reloj/widgets.
- Home espacio Accesos desliza izquierda/derecha entre Accesos e Impresoras; si imprimen, Imprimiendo principal automática con impresora1 primeros 3 espacios e impresora2 abajo 3; si no, Accesos principal.
- Simulación 271/271 PASS.

## v5.0 gesto Accesos/Impresoras
- Deslizar dentro del widget solo mueve Accesos/Impresoras, con arrastre suave y umbral; no cambia la ventana completa.

## v5.1 Bambu UI panel completo
- Sin barra superior de impresoras.
- Accesos/Impresoras dos paneles completos con snap; al deslizar cambia completo y accesos quedan ocultos.
- Si imprime, Impresoras principal automática.
- Simulación 274/274 PASS.

## v5.2 voz solo al tocar
- [x] Sin palabras de activación ni escucha continua wake.
- [x] Muse solo escucha tras toque; conversación Ollama/voz/destinatario se mantiene tras toque.
- [x] Frases/parciales wake sin toque se ignoran.

## v5.3 voz al tocar sin quedarse escuchando
- [x] Toque manual siempre es destinatario, también en frases ambiguas.
- [x] Parcial nativo/web + 1.2 s de silencio se toma como final, detiene escucha y procesa.
- [x] “¿Me escuchas bien?” responde local “Aquí estoy, Gerry. Te escucho, dime.”
- [x] Watchdog/logs si no llega final o no hay frase.

## v5.4 voz audible + silencio 5 s
- [x] Kokoro: si genera audio pero autoplay/reproducción falla, fallback Android/navegador inmediato; error visible en Diagnóstico de voz.
- [x] Android TTS: estado listo/error, volumen media STREAM_MUSIC (si está en 0 sube a 60%), foco de audio, KEY_PARAM_STREAM y callback de error a navegador.
- [x] Probar voz desbloquea audio, asegura volumen de voz >=80% y muestra motor/volumen media.
- [x] Si Gerry deja de hablar, a los 5 s de silencio Muse deja de escuchar, procesa y responde; sin frase cierra a los 5 s y vuelve normal sin responder.
- [ ] Probar en cel/PC reales: Probar voz, Kokoro ef_dora y frase tras toque.

## v5.5 escucha máximo 8 s + voz audible
- Escucha solo al tocar; máximo 8 s total aunque haya música/ruido (JS + Android).
- Parciales sin palabras o repetidos no reinician el silencio; 5 s de silencio real finaliza.
- Probar voz: tono 880 Hz + voz, ruta altavoz del teléfono, volumen media visible, error exacto Android/Kokoro, fallback si no arranca sonido.

## v5.6 Kokoro ef_dora en vez de Piper
- [x] Kokoro es el motor principal; configuración anterior `piper` migra a `kokoro`.
- [x] Worker persistente local en 127.0.0.1:8767, voz `ef_dora`, idioma `es`, caché WAV y precalentado de frases comunes.
- [x] Entorno/modelo/caché en `E:\GerryDeck\kokoro` cuando el disco E está conectado; respaldo local si no está.
- [x] Si Kokoro tarda, falla o el audio no arranca, fallback Android/navegador con error visible.
- [ ] Probar en PC/cel reales: setup44 genera una frase real, Probar voz se oye por altavoz y el deck muestra v5.6.

## v5.7 Probar voz audible en el teléfono
- [x] Kokoro WAV se reproduce primero con MediaPlayer nativo Android en STREAM_MUSIC, altavoz/ruta diagnosticada y volumen media asegurado.
- [x] La escucha se pausa antes de reproducir y no vuelve hasta terminar el audio más el margen anti-eco.
- [x] Probar voz solo marca éxito si hay inicio real de audio en el teléfono; el texto generado no cuenta como prueba.
- [x] Si Kokoro nativo no arranca, intenta WebAudio y luego Android/navegador; cada respaldo debe confirmar inicio.
- [x] Diagnóstico visible: motor real, ruta, volumen de voz, volumen media, inicio/fin y error exacto.
- [ ] Probar en cel real: Probar voz se oye por altavoz y el diagnóstico dice inicio confirmado.

- v5.8: voz simple tocar-una frase-responde-termina; fondo Bambu/now-playing silencioso sin encimar; registro errores E:\GerryDeck\memoria\errores-deck.json. Sim 305/305.

## v5.9 rendimiento sin congelamientos
- [x] Agente PC concurrente (pool de runspaces): Ollama/Kokoro/Bambu no bloquean Spotify, fotos ni config.
- [x] Timeouts cortos: Ollama 15 s, Kokoro 12 s, prewarm en segundo plano, Bambu reporte 3 s, now-playing cache 3 s.
- [x] Fondo espaciado: config 5 s, remoto 20 s, now-playing 6 s, Bambu 20/15 s, queue 60 s, GC 120 s.
- [x] Spotify estable: no borra estado por timeout, progreso real sin envolver, render solo si cambia.
- [x] Fotos precargadas independientes del agente.
- [x] Error congelamiento-agente registrado para E:\\GerryDeck\\memoria\\errores-deck.json.
- [ ] Probar en cel/PC reales: hablar con música sonando, widget Spotify y fotos sin trabarse.

## v6.0 fluidez al pensar
- [x] Local instantáneo con datos GC en caché; no espera red para responder.
- [x] Ollama corto y caliente: contexto breve, historial 4, num_predict 80, keep_alive 30m, precalentado al cargar, timeout 8-9 s.
- [x] Sin mensajes en pantalla de tardó/escuchando/pensando; estados Dime/Va/Listo/Tócame.
- [x] Una frase por toque, responde y termina.
- [x] Error fluidez-pensar registrado para E:\GerryDeck\memoria\errores-deck.json.
- [ ] Probar en cel/PC reales: preguntar por voz y que responda rápido lo preguntado.

## v6.1 sin Muse en el deck
- Eliminado todo lo de Muse: mascota/avatar (Home, chat y salvapantallas), página de chat/cotizador, voz/escucha, rutinas, comandos aprendidos, puente "dile a Muse", Ollama y Kokoro (UI en panel y Ajustes, rutas /ollama /tts /inbox /speak /avatar en el agente).
- Home: el espacio de Muse queda vacío, sin rellenar. 5 ventanas: Home, Gerry Creative, Música, Shortcuts, Personalizar. Auto-home 20 s igual.
- Intacto: foto, reloj/clima, accesos/impresoras deslizable, Spotify/cola, control PC, GC pedidos/filamento/ventas, cámara remota, modo anclado, Bambu diagnóstico, tema/widgets, porta retrato, nota/checklist, registro de errores en E:\GerryDeck\memoria\errores-deck.json.
- Datos en disco no borrados: memoria, rutinas/comandos guardados, modelos Ollama/Kokoro y config quedan en E:\GerryDeck, solo ya no se usan ni se muestran.
- Simulación test_deck.js: 28/28 PASS (ausencia de Muse + funciones conservadas). JS node --check OK. Agente: llaves balanceadas, sin PowerShell local para ejecutar.
- setup51 pendiente de autorización expresa de Gerry tras aviso de riesgo del instalador anterior; el panel se actualiza solo por auto-update, el agente nuevo llega con setup51.

## v6.2 controles PC / conexión
- [x] Estado visible PC conectada/desconectada en Home (reloj) y controles, latido /ping cada 5 s.
- [x] Botón Reconectar PC en Home y Control PC; reconexión automática con reintentos.
- [x] Mute/bloquear/apagar pantalla/volumen: reintento tras reconectar y mensaje honesto si no llega (ya no finge éxito).
- [x] Agente /ping y /control con error exacto y acción desconocida rechazada.
- [x] Error controles-desconectados registrado para E:\GerryDeck\memoria\errores-deck.json.
- [x] Simulación 32/32 PASS. Sin Muse, espacio Home vacío intacto.
- [ ] setup52 pendiente de autorización expresa de Gerry tras aviso de riesgo del instalador anterior: debe registrar arranque automático del agente (tarea al iniciar sesión + watchdog que revive agente y adb reverse) y verificar /ping v6.2.
- [ ] Probar en cel/PC reales: mute, bloquear, apagar pantalla y reconexión tras cerrar el agente.


## v6.3 mute interruptor
- [x] Mute en Home y Control PC alterna silenciar/sonar con estado visible y aria-pressed.
- [x] Estado real leído de la PC en /ping al cargar/reconectar; solo cambia con confirmación del agente.
- [x] Simulación silenciar → desmutear → silenciar.
- [ ] setup54 auditado como servido y prueba en cel/PC reales.

# Simulación v1.7 — cotizador + portada Spotify
- Cotizador voz/texto/formulario: costo g/1000*kg + horas*3.10 + argolla $2 llavero; PLA $400/kg, silk $450/kg; calculadora costo*1.7; sugerido +$8 chico/+$10 mediano/+$15 grande/+$20 XL, nunca final, sin IVA
- Ejemplos PASS: llavero 40g 1h = costo $21, calculadora $36, sugerido $46; llavero 8.25g 30m37s = $7/$12/$20
- Mayoreo interno 10-19 5%, 20-49 8%, 50+ 13%, unitario hacia arriba, total, anticipo 50%/saldo, sin % al cliente: PASS
- Sin gramos/tiempo pregunta y completa con siguiente mensaje: PASS
- Spotify widget teléfono: portada cuadrada redondeada izquierda (128px grande/84px Home), fondo difuminado de portada, título/artista, progreso, controles, volumen slider: PASS layout/código
- Portada real: agente /now-playing devuelve cover base64 del Thumbnail de sesión multimedia Windows (cache por canción); fallback iTunes Search API por artista+título (600x600); fallback final ícono Spotify, nunca T: PASS simulación iTunes, real pendiente PC
- Suite sim/test_deck.js: 28/28 PASS, JS node --check OK
- Mantiene v1.6 estética/cache/voz/etiquetas/volumen/Home 10s/Guardar sync
- No probado en cel/PC real: thumbnail Spotify Windows, cotización por voz real, TTS

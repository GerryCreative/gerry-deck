# Evolucionar el deck sin romper lo probado
## Registro de herramientas
`TOOLS` en index.html: cada herramienta declara desc, perm (read/local/whitelist), critical[] y run().
Muse solo ejecuta herramientas registradas; acciones criticas (shutdown/restart) piden confirmacion.
Agregar herramienta: entrada en TOOLS + comando en COMMANDS + endpoint whitelist en agent/agent.ps1 si toca PC + prueba en simulacion.
## Comandos
`registerCommand(/regex/i,'herramienta',handler)` — el chat local busca coincidencia, aprende frecuencia en config.learned.
## Widgets
Widget = tarjeta en pagina 12x6 + toggle en Personalizar + estado en config.widgets. No mover widgets probados sin version nueva.
## Preferencias aprendidas
config.learned.frequent, tema, accesos, nota, checklist persisten en localStorage y /config del agente.
## Proactividad
`proactive()` revisa filamento <=150g, pedidos en curso/entrega cercana, utilidad negativa/deuda, y sugiere en Muse chat al abrir.
## Versiones
Cada version: checklist simulacion completo (reloj, swipe, tema, widgets, foto, acceso PC, control, Spotify, Muse texto/voz, datos GC) + screenshots. No actualizar cosita por cosita en el cel de Gerry.

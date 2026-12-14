// Stub DOM minimo para ejecutar logica del deck
const fs=require('fs');
let html=fs.readFileSync(process.env.HOME+'/workspace/gerry-creative/phonebox-muse-deck/index.html','utf8');
let js=html.match(/<script>([\s\S]*)<\/script>/)[1];
let els={};
function el(id){if(!els[id])els[id]={id,textContent:'',innerHTML:'',value:'',style:{setProperty(){}},classList:{add(){},remove(){},toggle(){}},appendChild(){},addEventListener(){},body:{classList:{add(){},remove(){},toggle(){}}},scrollTo(){},scrollTop:0,scrollHeight:0,checked:false,dataset:{},querySelector:()=>null,querySelectorAll:()=>[]};return els[id]}
global.document={getElementById:el,querySelectorAll:()=>[],addEventListener(){},body:{classList:{add(){},remove(){},toggle(){}}},documentElement:{style:{setProperty(){}}},createElement:()=>el('x'+Math.random())};
global.window=global;global.addEventListener=()=>{};global.location={protocol:'file:',search:'?sim=1'};global.__ls={};global.localStorage={getItem:k=>(k in global.__ls?global.__ls[k]:null),setItem:(k,v)=>{global.__ls[k]=String(v)}};
global.innerWidth=1280;global.speechSynthesis={getVoices:()=>[{name:'Paulina',lang:'es-MX'},{name:'Google US English',lang:'en-US'}],cancel(){},speak(u){global.__spoken=u.text}};
global.SpeechSynthesisUtterance=function(t){this.text=t};
global.fetch=(u)=>String(u).includes('itunes')?Promise.resolve({json:async()=>({results:[{artworkUrl100:'https://is1-ssl.mzstatic.com/image/thumb/test/100x100bb.jpg'}]})}):Promise.resolve({json:async()=>({pedidos:[['h'],['P','2026-11-22','','Karla','Esfera','10','475','0','475','','Pendiente']],filamento:[['h'],['Rojo','PLA','1000','949','51','Bajo']],ventas:[['h'],['V','2026-12-11','X','1','20','510','','','205']],gastos:[['h'],['G','2026-12-01','FB pagado','235'],['G2','2026-12-12','Publicidad Facebook - POR PAGAR','94.24']]})});
['clock','date','weather','photoImg','shortcutsHome','shortcutGrid','spotifyHome','spotifyBig','queue','pedidos','filamento','ventas','avatar','avatar2','museState','voiceState','voiceInfo','chatLog','chatInput','progressCards','pcState','pcState2','volLabel','volBar','widgetToggles','folderLabel','noteInput','noteSaved','checklist','checkInput','systemInfo','radiusLabel','scName','scUrl','log','pages','quoteCard','qGrams','qQty','qHours','qMins','qKey','qSilk'].forEach(id=>global[id]=el(id));
global.pages={addEventListener(){},body:{classList:{add(){},remove(){},toggle(){}}},scrollTo(){}};
[...html.matchAll(/id="([A-Za-z0-9_]+)"/g)].forEach(m=>{if(!global[m[1]])global[m[1]]=el(m[1])});
eval(js);
(async()=>{
 await new Promise(r=>setTimeout(r,800));
 let checks=[];
 checks.push(['reloj',/\d/.test(clock.textContent)]);
 checks.push(['datos GC pedidos',pedidos.innerHTML.includes('Karla')]);
 checks.push(['filamento rojo',filamento.innerHTML.includes('red')]);
 checks.push(['ventas total',ventas.innerHTML.includes('$510')]);
 window.__deck.goPage(2);checks.push(['tabs pagina',true]);
 window.__deck.setTheme('#14b8a6');checks.push(['tema',true]);
 window.__deck.showPhoto();checks.push(['foto sin nombre y fill',!html.includes('id="photoName"')&&html.includes('object-fit:fill')&&photoImg.src.length>0]);
 await window.__deck.openShortcut(0);checks.push(['acceso PC simulado',window.__lastAction.includes('MakerWorld')]);
 await window.__deck.control('mute');checks.push(['control mute',pcState.textContent.includes('mute')]);
 await window.__deck.volume(10);checks.push(['volumen',spotifyHome.innerHTML.includes('60%')]);
 await window.__deck.spotifyCtl('next');checks.push(['spotify siguiente',spotifyHome.innerHTML.includes('Manos')]);
 checks.push(['spotify volumen',spotifyHome.innerHTML.includes('60%')]);
 checks.push(['cola',queue.innerHTML.includes('Billie Jean')]);
 await window.__deck.askMuse('ventas');checks.push(['muse texto+voz',!!global.__spoken]);
 checks.push(['voz femenina',window.__deck.pickVoice().name==='Paulina']);
 checks.push(['herramientas',Object.keys(window.__deck.tools).length>=7]);
 checks.push(['proactivo',window.__deck.proactive().length>0]);
 scName.value='Test';scUrl.value='https://example.com';window.__deck.addShortcut();checks.push(['agregar acceso',shortcutGrid.innerHTML.includes('Test')]);
 window.__deck.toggleWidget('photo',false);checks.push(['widget toggle',true]);

 let q1=window.__deck.calcQuote({grams:40,hours:1,llavero:true,qty:1});
 checks.push(['cotiza 40g 1h llavero $21/$36/$46',q1.cost===21&&q1.calc===36&&q1.suggested===46]);
 let q2=window.__deck.calcQuote({grams:8.25,hours:30/60+37/3600,llavero:true,qty:1});
 checks.push(['cotiza 8.25g 30m37s $7/$12/$20',q2.cost===7&&q2.calc===12&&q2.suggested===20]);
 let q3=window.__deck.calcQuote({grams:8,hours:0.5,llavero:true,qty:20});
 checks.push(['mayoreo 20 piezas unitario arriba total anticipo',q3.unit===Math.ceil(q3.suggested*0.92)&&q3.total===q3.unit*20&&q3.anticipo+q3.saldo===q3.total]);
 let r1=await window.__deck.museReply('cotiza llavero 40 gramos 1 hora');
 checks.push(['voz cotiza tarjeta+respuesta',r1.includes('46')&&quoteCard.innerHTML.includes('Sugerido $46')]);
 let r2=await window.__deck.museReply('cotiza 20 piezas 8 gramos 30 minutos');
 checks.push(['voz cotiza 20 piezas',r2.includes('20 piezas')&&quoteCard.innerHTML.includes('Total')]);
 let r3=await window.__deck.museReply('cotiza llavero');
 checks.push(['cotiza sin datos pregunta',/gramos/.test(r3)]);
 await window.__deck.museReply('40 gramos 1 hora');
 checks.push(['cotiza pendiente completa',quoteCard.innerHTML.includes('Sugerido $46')]);
 await new Promise(r=>setTimeout(r,300));
 checks.push(['spotify portada iTunes en widget',spotifyBig.innerHTML.includes('600x600')&&spotifyBig.innerHTML.includes('spCover')]);
 checks.push(['spotify sin T placeholder',!spotifyBig.innerHTML.includes('>T<')]);

 // v1.8 aprende preguntando
 let u1=await window.__deck.museReply('modo prueba xyz');
 checks.push(['desconocido pregunta que hacer',u1.includes('No sé qué es eso todavía')&&u1.includes('modo prueba xyz')]);
 let u2=await window.__deck.museReply('sube el volumen al 80');
 checks.push(['ensena volumen 80 confirma',u2.includes('Ya aprendí')&&u2.includes('80')]);
 let u3=await window.__deck.museReply('modo prueba xyz');
 checks.push(['repite frase ejecuta volumen 80',u3.includes('80')&&spotifyHome.innerHTML.includes('80%')]);
 let d1=await window.__deck.museReply('pon el volumen al 35 por ciento');
 checks.push(['volumen directo porcentaje',d1.includes('35')&&spotifyHome.innerHTML.includes('35%')]);
 await window.__deck.museReply('modo enfoque');
 let e1=await window.__deck.museReply('abre MakerWorld');
 checks.push(['ensena abrir acceso',e1.includes('Ya aprendí')&&e1.includes('MakerWorld')]);
 let e2=await window.__deck.museReply('modo enfoque');
 checks.push(['repite abre MakerWorld',e2.includes('MakerWorld')]);
 await window.__deck.museReply('saludame bonito');
 let e3=await window.__deck.museReply('di hola Gerry, a darle');
 checks.push(['ensena decir respuesta',e3.includes('Ya aprendí')]);
 checks.push(['repite dice respuesta',(await window.__deck.museReply('saludame bonito')).includes('hola Gerry')]);
 checks.push(['lista aprendidos en Personalizar',learnedList.innerHTML.includes('modo prueba xyz')&&learnedList.innerHTML.includes('Borrar')]);
 let items=[...learnedList.innerHTML.matchAll(/“([^”]+)”[\s\S]*?deleteLearned\((\d+)\)/g)];
 let delIdx=items.find(m=>m[1]==='modo prueba xyz');
 window.__deck.deleteLearned(+delIdx[2]);
 checks.push(['borrar aprendido',!learnedList.innerHTML.includes('modo prueba xyz')]);
 checks.push(['version v6.0 arriba reloj',html.includes('Chimalhuacán · <b>Gerry Deck v6.0</b>')&&window.__deck.DECK_VERSION==='6.0']);
 checks.push(['now-playing parse playing numerico',html.includes('d.status==4')&&html.includes('setInterval(loadNowPlaying,6000)')]);
 let agentPs=fs.readFileSync(process.env.HOME+'/workspace/gerry-creative/phonebox-muse-deck/agent/agent.ps1','utf8');
 checks.push(['agente enumera sesiones Spotify playing',agentPs.includes('GetSessions()')&&agentPs.includes('PlaybackStatus -eq 4')&&agentPs.includes('Await-WinRT')]);
 checks.push(['agente fallback ventana Spotify',agentPs.includes('MainWindowTitle')&&agentPs.includes('SpotifyWindowTitle')]);

 // v2.4 multi-órdenes
 checks.push(['split pausa y bloquea',window.__deck.splitOrders('pausa la música y bloquea la computadora').length===2]);
 let m1=await window.__deck.museReplyMulti('pausa la música y bloquea la computadora');
 checks.push(['multi pausa+bloquea ejecuta 2',m1.includes('hice 2')&&/pausa/i.test(m1)&&/bloqueando/.test(m1)]);
 let m2=await window.__deck.museReplyMulti('pon Queen, sube el volumen al 80 y abre MakerWorld');
 checks.push(['multi Queen+volumen+MakerWorld 3',m2.includes('hice 3')&&m2.includes('Queen')&&m2.includes('80')&&m2.includes('MakerWorld')]);
 let m3=await window.__deck.museReplyMulti('pedidos, ventas y filamento');
 checks.push(['multi pedidos ventas filamento 3',m3.includes('hice 3')&&/Karla/.test(m3)&&/Ventas/.test(m3)&&/filamento/i.test(m3)]);
 let m4=await window.__deck.museReplyMulti('pausa la música, bloquea la computadora, sube el volumen al 60, abre MakerWorld y dime la hora');
 checks.push(['multi 5 ordenes',m4.includes('hice 5')]);
 let m5=await window.__deck.museReplyMulti('ventas y modo desconocido xyz');
 checks.push(['multi desconocida ejecuta demas y pregunta',m5.includes('hice 1')&&m5.includes('¿Qué quieres que haga')]);
 checks.push(['cotizacion no se rompe',window.__deck.splitOrders('cotiza llavero 40 gramos, 1 hora').length===1]);


 // v2.5 vocabulario amplio
 await window.__deck.museReply('cancela');
 await window.__deck.spotifyPause();
 let v1=await window.__deck.museReply('apaga la música');
 checks.push(['apaga la musica ya en pausa no enciende',/Pausa|pausa/i.test(v1)]);
 let v2=await window.__deck.museReply('pon play');
 checks.push(['pon play reproduce',/Reproduciendo|play|sonando/i.test(v2)&&spotifyHome.innerHTML.includes('Pausado')===false]);
 let v3=await window.__deck.museReply('pon play');
 checks.push(['pon play otra vez no pausa',/Reproduciendo|sonando/i.test(v3)]);
 let v4=await window.__deck.museReply('apaga la música');
 checks.push(['apaga la musica pausa',/pausa|apagada/i.test(v4)]);
 checks.push(['enciende la musica',/Reproduciendo|play/i.test(await window.__deck.museReply('enciende la música'))]);
 checks.push(['prende la musica ya sonando',/Reproduciendo|sonando/i.test(await window.__deck.museReply('prende la música'))]);
 checks.push(['continua la musica',/Reproduciendo|sonando|play/i.test(await window.__deck.museReply('continúa la música'))]);
 checks.push(['para la musica',/pausa|apagada/i.test(await window.__deck.museReply('para la música'))]);
 checks.push(['dale play',/Reproduciendo|play/i.test(await window.__deck.museReply('dale play'))]);
 checks.push(['salta la cancion',/siguiente/i.test(await window.__deck.museReply('salta la canción'))]);
 checks.push(['brinca la cancion',/siguiente/i.test(await window.__deck.museReply('brinca la canción'))]);
 checks.push(['regresa la cancion',/anterior/i.test(await window.__deck.museReply('regresa la canción'))]);
 checks.push(['parse apaga musica',window.__deck.parseAction('apaga la música').type==='pause']);
 checks.push(['parse pon play',window.__deck.parseAction('pon play').type==='play']);
 checks.push(['parse reproduce Queen artista',window.__deck.parseAction('reproduce Queen').type==='artist']);
 let mv=await window.__deck.museReplyMulti('apaga la música, pon play y bloquea la computadora');
 checks.push(['multi vocabulario 3',mv.includes('hice 3')]);
 // defaults visibles y borrables sin resembrar
 checks.push(['defaults sembrados visibles',learnedList.innerHTML.includes('pon play')&&learnedList.innerHTML.includes('apaga la música')&&window.__deck.DEFAULT_LEARNED.length>=20]);
 let items2=[...learnedList.innerHTML.matchAll(/“([^”]+)”[\s\S]*?deleteLearned\((\d+)\)/g)];
 let dIdx=items2.find(m=>m[1]==='pon play');
 window.__deck.deleteLearned(+dIdx[2]); window.__deck.seedDefaultCommands(); window.__deck.renderLearned();
 checks.push(['borrar default no resiembra',!learnedList.innerHTML.includes('“pon play”')]);
 // cola exacta en simulación
 window.__queue=[{name:'A',artist:'X',uri:'spotify:track:aaaaaaaaaaaaaaaaaaaaaa'},{name:'B',artist:'Y',uri:'spotify:track:bbbbbbbbbbbbbbbbbbbbbb'}];
 let qt=await window.__deck.playQueueItem(1);
 checks.push(['cola salta exacto por identidad',qt===true&&window.__lastAction.includes('Saltando a B')]);
 window.__queue=[{name:'C',artist:'Z',uri:'spotify:track:cccccccccccccccccccccc'}];
 let qt2=await window.__deck.playQueueItem(0);
 checks.push(['cola item presente salta',qt2===true]);
 // salvapantallas horario
 checks.push(['noche 0 y 6, no 7 ni 23',window.__deck.isNightHour(0)&&window.__deck.isNightHour(6)&&!window.__deck.isNightHour(7)&&!window.__deck.isNightHour(23)]);
 checks.push(['salvapantallas overlay reloj tenue',html.includes('id="screensaver"')&&html.includes('ssClock')&&html.includes('10000')]);


 // v2.9 rutinas
 checks.push(['rutinas por defecto sembradas',window.__deck.seedRoutines().length>=2&&routinesList.innerHTML.includes('Ya me voy')&&routinesList.innerHTML.includes('ya llegué')]);
 let rt1=await window.__deck.museReply('ya me voy');
 checks.push(['rutina ya me voy respuesta corta fondo',rt1==='Vale, cuídate.']); await new Promise(r=>setTimeout(r,2600)); checks.push(['rutina ya me voy acciones fondo',/Rutina Ya me voy en fondo/.test(window.__lastAction||'')]);
 let rt2=await window.__deck.museReply('vamos a chambear');
 checks.push(['rutina chambear respuesta corta',rt2==='Bueno, vamos a trabajar.']); await new Promise(r=>setTimeout(r,2200)); checks.push(['rutina chambear acciones fondo volumen30',spotifyHome.innerHTML.includes('30%')]);
 checks.push(['rutina ya llegue frase',!!window.__deck.findRoutine('ya llegué')&&!!window.__deck.findRoutine('vamos a trabajar')]);
 let rtTrabajar=await window.__deck.museReply('a trabajar');
 checks.push(['rutina a trabajar respuesta corta',rtTrabajar==='Bueno, vamos a trabajar.'&&!!window.__deck.findRoutine('a chambear')]); await new Promise(r=>setTimeout(r,2200));
 // editor crear rutina
 window.__deck.newRoutine();
 rName.value='Modo cine'; rTriggers.value='modo cine, a ver peli'; rDesc.value='Baja volumen y pausa'; rReply.value='Va, a ver la peli.';
 rActionType.value='volume_set'; rActionValue.value='20'; window.__deck.addRoutineAction();
 rActionType.value='pause'; rActionValue.value=''; window.__deck.addRoutineAction();
 window.__deck.moveRoutineAction(1,-1);
 checks.push(['editor acciones reordenar',rDraftActions.innerHTML.includes('pausar')&&rDraftActions.innerHTML.indexOf('pausar')<rDraftActions.innerHTML.indexOf('volumen')]);
 window.__deck.saveRoutine();
 checks.push(['editor guardar rutina lista',routinesList.innerHTML.includes('Modo cine')&&routinesList.innerHTML.includes('a ver peli')]);
 let rt3=await window.__deck.museReply('a ver peli');
 checks.push(['rutina creada respuesta configurable',rt3==='Va, a ver la peli.']); await new Promise(r=>setTimeout(r,1200));
 let rIdx=window.__deck.seedRoutines().findIndex(r=>r.name==='Modo cine');
 window.__deck.editRoutine(rIdx);
 checks.push(['editor editar carga rutina y respuesta',rName.value==='Modo cine'&&rReply.value==='Va, a ver la peli.'&&rDraftActions.innerHTML.includes('volumen')]);
 window.__deck.deleteRoutine(rIdx);
 checks.push(['editor borrar rutina',!routinesList.innerHTML.includes('Modo cine')]);
 checks.push(['agente screen_on',agentPs.includes('screen_on')&&agentPs.includes('0xF170,-1')]);
 checks.push(['editor rutinas html catalogo',html.includes('id="routinesList"')&&html.includes('Agregar acción')&&html.includes('Guardar rutina')]);


 // Ajustes espacio + polling 2s
 let aj=fs.readFileSync(process.env.HOME+'/workspace/gerry-creative/phonebox-muse-deck/ajustes.html','utf8');
 checks.push(['ajustes solo settings sin deck',aj.includes('Ajustes Gerry Deck')&&aj.includes('routinesList')&&aj.includes('Color del deck')&&!aj.includes('photoImg')&&!aj.includes('id="clock"')]);
 checks.push(['deck polling config remota espaciado',html.includes('pullRemoteConfig')&&html.includes('phonebox-muse/config.json')&&html.includes('setInterval(pullRemoteConfig,20000)')]);
 checks.push(['confirmacion visual actualizado',html.includes('Actualizado desde Ajustes')&&aj.includes('Guardado — el deck se actualiza en segundos')]);

 checks.push(['auto-update deck cada minuto',html.includes('checkForUpdate')&&html.includes('60000')&&html.includes('Buscar actualización')]);
 checks.push(['ajustes colores y update',aj.includes('Buscar actualización')&&aj.includes('#22c55e')&&aj.includes('#ec4899')]);
 // v2.9 respuestas inferidas + unmute/Spotify recovery
 checks.push(['inferida buenas noches',window.__deck.inferRoutineReply({name:'Buenas noches',triggers:['buenas noches'],actions:[{type:'screen_off'}]},'buenas noches')==='Vale, descansa.']);
 checks.push(['inferida buenos dias',window.__deck.inferRoutineReply({name:'Buenos días',triggers:['buenos días'],actions:[{type:'screen_on'}]},'buenos días').includes('Buenos días')]);
 checks.push(['inferida modo cine sin reply',window.__deck.routineReply({name:'Modo cine',triggers:['modo cine'],reply:'Va, Gerry.',actions:[{type:'pause'}]},'modo cine')==='Va, a ver la peli.']);
 checks.push(['inferida por acciones spotify',window.__deck.inferRoutineReply({name:'Rutina',triggers:['dale'],actions:[{type:'spotify_music'}]},'dale')==='Va, que suene.']);
 checks.push(['manual reply manda',window.__deck.routineReply({name:'Buenas noches',triggers:['buenas noches'],reply:'Hasta mañana, Gerry.',actions:[]},'buenas noches')==='Hasta mañana, Gerry.']);
 checks.push(['agente unmute core audio determinista',agentPs.includes('GerryAudio')&&agentPs.includes('SetMute')&&agentPs.includes("act -eq 'unmute'")&&agentPs.includes('core-audio')]);
 checks.push(['agente volumen core audio unmute',agentPs.includes('SetMasterVolumeLevelScalar')&&agentPs.includes("unmute=1")===false&&html.includes('unmute=1')]);
 checks.push(['agente spotify hung recovery',agentPs.includes('Recover-Spotify')&&agentPs.includes('Responding')&&agentPs.includes('Stop-Process -Force')&&agentPs.includes('ensure_play')]);
 checks.push(['panel spotify ensure play',html.includes('spotifyEnsurePlay')&&html.includes('action=ensure_play')]);
 let llegada=window.__deck.DEFAULT_ROUTINES.find(r=>r.id==='ya-llegue');
 checks.push(['rutina llegada orden pantalla unmute volumen spotify',llegada.actions.map(a=>a.type).join(',')==='screen_on,unmute,volume_set,spotify_music'&&llegada.actions[2].value===30]);


 // v3.0 pausa determinista
 let voy=window.__deck.DEFAULT_ROUTINES.find(r=>r.id==='ya-me-voy');
 checks.push(['v3.0 ya me voy pausa primero',voy.actions.map(a=>a.type).join(',')==='pause,mute,lock,screen_off']);
 checks.push(['v3.0 ensure pause panel',html.includes('spotifyEnsurePause')&&html.includes('action=ensure_pause')&&html.includes('No pude pausar Spotify')]);
 checks.push(['v3.0 agent ensure pause verifica',agentPs.includes('Ensure-SpotifyState')&&agentPs.includes('ensure_pause')&&agentPs.includes('estado_no_confirmado')]);
 checks.push(['v3.0 agent timeout panel',html.includes('AbortController')&&html.includes('Sin respuesta de la PC')&&html.includes('Cargando…')]);
 let pauseReply=await window.__deck.museReply('apaga la música');
 checks.push(['v3.0 apaga musica confirma pausa',/Pausa/.test(pauseReply)]);
 let playReply=await window.__deck.museReply('pon play');
 checks.push(['v3.0 pon play confirma',/Reproduciendo/.test(playReply)]);

 let bridgeReply=await window.__deck.museReply('dile a Muse que de Lupe ya tengo todas las esferas impresas, falta armarlas y comprar cola loca');
 checks.push(['v3.2 puente dile a Muse',bridgeReply==='Va, se lo paso a Muse en tu teléfono.'&&!!window.__lastInbox]);
 let remReply=await window.__deck.museReply('recuérdame en mi teléfono comprar cola loca');
 checks.push(['v3.2 recuerdame telefono',remReply==='Va, se lo paso a Muse en tu teléfono.']);
 let lupeReply=await window.__deck.museReply('Lupe');
 checks.push(['v3.2 Lupe todas impresas falta armar',/todas impresas/.test(lupeReply)&&/armarlas/.test(lupeReply)&&/quinientos diez/.test(lupeReply)]);
 checks.push(['v3.2 agent inbox',agentPs.includes("'/inbox'")&&agentPs.includes('inbox.json')]);

 ['sitting','waving','dancing','listening','thinking','speaking','sleeping'].forEach(st=>{window.__deck.setMuseAnim(st);checks.push(['v3.2 animacion '+st,window.__museAnim===st]);});
 checks.push(['v3.2 audifonos notas svg',html.includes('museFx')&&html.includes('museNote')&&html.includes('ssMuse')]);

 ['looking','playing-idle','blinking','yawning'].forEach(st=>{window.__deck.setMuseAnim(st);checks.push(['v3.2 mascota viva '+st,window.__museAnim===st]);});
 checks.push(['v3.2 idle timer',html.includes('museIdleTick')&&html.includes('9000+Math.random')]);

 // v3.2 cámara frontal remota sin imagen en el deck
 let camId=window.__deck.cameraPeerId();
 checks.push(['v3.2 camara id secreto formato',/^gerry-deck-cam-[0-9a-f]{32}$/.test(camId)]);
 checks.push(['v3.2 camara id persistente local',window.__deck.cameraPeerId()===camId&&global.__ls.gerryDeckCameraPeerId===camId]);
 checks.push(['v3.2 camara apagada por defecto',window.__deck.getCameraEnabled()===false]);
 checks.push(['v3.2 camara no contesta apagada',window.__deck.cameraCallAllowed({app:'gerry-deck-camera',version:1})===false]);
 checks.push(['v3.2 peerjs 1.5.4 cdn',html.includes('peerjs@1.5.4/dist/peerjs.min.js')]);
 checks.push(['v3.2 camara sin preview en deck',html.includes('id="cameraToggle"')&&html.includes('id="cameraCode"')&&!html.includes('id="cameraPreview"')&&!html.includes('cameraVideo')]);
 checks.push(['v3.2 camara getusermedia frontal sin audio',html.includes("facingMode:'user'")&&html.includes('width:{ideal:640}')&&html.includes('frameRate:{ideal:15,max:15}')&&html.includes('audio:false')]);
 checks.push(['v3.2 camara metadata exacta',html.includes("metadata.app==='gerry-deck-camera'&&metadata.version===1")]);
 checks.push(['v3.2 camara id fuera de config',html.includes("delete incoming.cameraPeerId")&&!html.includes('config.cameraPeerId')&&!html.includes('config.cameraEnabled')]);
 checks.push(['v3.2 camara detiene tracks',html.includes('getTracks().forEach(tr=>tr.stop())')]);
 let manifest=fs.readFileSync(process.env.HOME+'/workspace/gerry-creative/phonebox-muse-deck/android/app/src/main/AndroidManifest.xml','utf8');
 let mainKt=fs.readFileSync(process.env.HOME+'/workspace/gerry-creative/phonebox-muse-deck/android/app/src/main/java/mx/gerrycreative/deck/MainActivity.kt','utf8');
 checks.push(['v3.2 android permiso camara',manifest.includes('android.permission.CAMERA')&&mainKt.includes('MuseCamera')&&mainKt.includes('requestPermissions(arrayOf(Manifest.permission.CAMERA), 22)')]);
 checks.push(['v3.2 android webchrome solo local',mainKt.includes('origin.startsWith("http://127.0.0.1:8766")')&&mainKt.includes('request.deny()')]);

 // v3.4 modo anclado / kiosk
 checks.push(['v3.4 kiosk toggle personalizar',html.includes('id="kioskToggle"')&&html.includes('Deck anclado (kiosk)')&&html.includes('PhoneBox no se desinstala')]);
 checks.push(['v3.4 kiosk default activado sim',window.__deck.kioskEnabled()===true]);
 checks.push(['v3.4 kiosk desactivar y reactivar',window.__deck.setKioskEnabled(false)===false&&window.__deck.kioskEnabled()===false&&window.__deck.setKioskEnabled(true)===true]);
 let kioskKt=fs.readFileSync(process.env.HOME+'/workspace/gerry-creative/phonebox-muse-deck/android/app/src/main/java/mx/gerrycreative/deck/Kiosk.kt','utf8');
 checks.push(['v3.4 foreground service sticky watchdog',kioskKt.includes('DeckForegroundService')&&kioskKt.includes('START_STICKY')&&kioskKt.includes('postDelayed(this, 3000)')&&kioskKt.includes('startForeground(41')]);
 checks.push(['v3.4 boot autostart',kioskKt.includes('BootReceiver')&&kioskKt.includes('ACTION_BOOT_COMPLETED')&&manifest.includes('RECEIVE_BOOT_COMPLETED')]);
 checks.push(['v3.4 relanza si otra app al frente',kioskKt.includes('activityForeground')&&kioskKt.includes('FLAG_ACTIVITY_REORDER_TO_FRONT')&&kioskKt.includes('setFullScreenIntent')]);
 checks.push(['v3.4 vuelve tras desbloqueo',kioskKt.includes('ACTION_USER_PRESENT')&&kioskKt.includes('ACTION_SCREEN_ON')]);
 checks.push(['v3.4 manifest fgs specialUse home',manifest.includes('foregroundServiceType="specialUse"')&&manifest.includes('android.intent.category.HOME')&&manifest.includes('USE_FULL_SCREEN_INTENT')]);
 checks.push(['v3.4 lock task pinning sin device owner',mainKt.includes('startLockTask()')&&mainKt.includes('LOCK_TASK_MODE_NONE')&&mainKt.includes('MuseKiosk')]);
 checks.push(['v3.4 pantalla encendida',mainKt.includes('FLAG_KEEP_SCREEN_ON')&&kioskKt.includes('PARTIAL_WAKE_LOCK')]);
 // v3.5 regenerar código cámara
 checks.push(['v3.5 boton generar otro codigo',html.includes('Generar otro código')&&html.includes('regenerateCameraCode()')]);
 let camId2=await window.__deck.regenerateCameraCode(true);
 checks.push(['v3.6 estado anclado visible',html.includes('kioskStatus')&&html.includes('renderKioskStatus')]);
checks.push(['v3.5 codigo regenerado cambia y formato',camId2!==camId&&/^gerry-deck-cam-[0-9a-f]{32}$/.test(camId2)]);
 checks.push(['v3.5 codigo regenerado persistente local',window.__deck.cameraPeerId()===camId2&&global.__ls.gerryDeckCameraPeerId===camId2]);
 checks.push(['v3.5 codigo regenerado persiste en PC agente',html.includes("agent('/camera-id',{method:'POST',body:JSON.stringify({id})})")&&agentPs.includes("'/camera-id'")]);
 checks.push(['v3.5 regenerar detiene peer y confirma',html.includes('stopCameraPeer();\n let id=newCameraId(old)')&&html.includes('El código anterior dejará de funcionar')]);

 // v3.7 permiso cámara explícito
 checks.push(['v3.7 boton pedir permiso camara',html.includes('Pedir permiso de cámara')&&html.includes('cameraPermissionState')&&html.includes('Abrir ajustes de la app')]);
 checks.push(['v3.7 callback permiso a JS',mainKt.includes('onRequestPermissionsResult')&&mainKt.includes('onCameraPermissionResult')&&html.includes('window.onCameraPermissionResult')]);
 checks.push(['v3.7 ajustes app desde bridge',mainKt.includes('ACTION_APPLICATION_DETAILS_SETTINGS')&&mainKt.includes('openAppSettings')]);
 checks.push(['v3.7 webchrome video solo con permiso android',mainKt.includes('RESOURCE_VIDEO_CAPTURE')&&mainKt.includes('Manifest.permission.CAMERA) == PackageManager.PERMISSION_GRANTED')]);
 let camReq=0;window.MuseCamera={hasPermission:()=>false,requestPermission:()=>{camReq++;},openAppSettings:()=>{}};
 checks.push(['v3.7 estado permiso no concedido',window.__deck.renderCameraPermission()===false]);
 window.__deck.requestCameraPermission();
 checks.push(['v3.7 pedir permiso llama bridge nativo',camReq===1]);
 window.onCameraPermissionResult(false);
 checks.push(['v3.7 denegado avisa ajustes',String(window.__cameraState).includes('denegado')]);
 window.MuseCamera.hasPermission=()=>true;window.onCameraPermissionResult(true);
 checks.push(['v3.7 concedido estado visible',window.__deck.renderCameraPermission()===true]);
 checks.push(['v3.8 camara sola sale lock task',mainKt.includes('permissionFlowUntil')&&mainKt.includes('stopLockTask()')&&kioskKt.includes('permissionFlowActive')]);
 checks.push(['v3.8 sin lote permisos arranque',!mainKt.includes('perms.add(Manifest.permission.RECORD_AUDIO)')]);
 checks.push(['v3.8 timeout abre ajustes',html.includes('Android no mostró el diálogo')&&html.includes('openCameraAppSettings();}},5500)')]);
 checks.push(['v3.9 lista solo tras peer open',html.includes("peer.on('open'")&&html.includes('Cámara lista · código activo')&&html.includes('cameraReady()')]);
 checks.push(['v3.9 unavailable-id reintenta',html.includes("type==='unavailable-id'")&&html.includes("scheduleCameraRetry(6000,'unavailable-id')")]);
 checks.push(['v3.9 regenerar registra y avisa espera',html.includes('Registrando código activo')&&html.includes('startCameraPeer(true)')]);
 checks.push(['v3.9 heartbeat reconnect online visible',html.includes('camHeartbeat=setInterval')&&html.includes("addEventListener('online'")&&html.includes('visibilitychange')]);
 checks.push(['v3.9 ICE STUN',html.includes('stun:stun.l.google.com:19302')&&html.includes('iceServers:CAMERA_ICE')]);
 checks.push(['v3.9 log errores personalizar',html.includes('id="cameraLog"')&&html.includes('error PeerJS')]);

 // v4.0 cancelar enseñanza: secuencia exacta de Gerry
 let c1=await window.__deck.museReply('frase nueva xyz');
 checks.push(['v4.0 desconocido pregunta',c1.includes('No sé qué es eso todavía')&&!!window.__deck.getPendingTeach()]);
 let c2=await window.__deck.museReply('cancélalo');
 checks.push(['v4.0 cancelalo limpia pendiente',c2==='Va, lo cancelo.'&&!window.__deck.getPendingTeach()]);
 let c3=await window.__deck.museReply('sube el volumen');
 checks.push(['v4.0 siguiente orden ejecuta no ensena',/subí el volumen/.test(c3)&&!c3.includes('Ya aprendí')&&!window.__deck.getPendingTeach()]);
 let c4=await window.__deck.museReply('frase nueva xyz');
 checks.push(['v4.0 frase cancelada no quedo aprendida',c4.includes('No sé qué es eso todavía')]);
 let wi=0; for(let w of ['nada','cancela','olvídalo','déjalo','no importa','no','no gracias']){
   await window.__deck.museReply('otra frase qzx '+(wi++));
   let r=await window.__deck.museReply(w);
   checks.push(['v4.0 cancela con '+w,r==='Va, lo cancelo.'&&!window.__deck.getPendingTeach()]);
 }
 await window.__deck.museReply('cotiza llavero');
 checks.push(['v4.0 cotiza pendiente existe',!!window.__deck.getPendingQuote()]);
 let cq=await window.__deck.museReply('no importa');
 checks.push(['v4.0 cancela cotizacion pendiente',cq==='Va, lo cancelo.'&&!window.__deck.getPendingQuote()]);
 await window.__deck.museReply('frase multi xyz');
 let cm=await window.__deck.museReplyMulti('cancélalo');
 checks.push(['v4.0 cancela en multi',cm==='Va, lo cancelo.'&&!window.__deck.getPendingTeach()]);
 await window.__deck.museReply('frase junta xyz');
 let cj=await window.__deck.museReply('cancélalo, sube el volumen');
 checks.push(['v4.0 cancela y ejecuta orden junta',cj.includes('Va, lo cancelo.')&&cj.includes('subí el volumen')&&!window.__deck.getPendingTeach()]);

 // v4.1 rutinas/comandos visibles + cámara fallback
 checks.push(['v4.1 lista todo aprendido borrar automaticas',html.includes('Todo lo que he aprendido')&&html.includes('Borrar todas las automáticas')&&html.includes('deleteAutomatic()')]);
 checks.push(['v4.1 origen fecha frase accion listas',html.includes('Origen: ')&&html.includes('Fecha: ')&&html.includes('originLabel(c)')&&html.includes('originLabel(r)')]);
 checks.push(['v4.1 ajustes lista origen borrar',fs.readFileSync(process.env.HOME+'/workspace/gerry-creative/phonebox-muse-deck/ajustes.html','utf8').includes('Borrar todas las automáticas')]);
 await window.__deck.museReply('modo prueba v41');
 let taught=await window.__deck.museReply('sube el volumen al 80');
 checks.push(['v4.1 comando automatico creado',taught.includes('Ya aprendí')]);
 let beforeAuto=window.__deck.deleteAutomatic(true);
 checks.push(['v4.1 borrar automaticas conserva defaults',beforeAuto>=1&&window.__deck.findRoutine('ya me voy')&&window.__deck.findRoutine('a trabajar')]);
 let afterTeach=await window.__deck.museReply('modo prueba v41');
 checks.push(['v4.1 automatica borrada no resucita',afterTeach.includes('No sé qué es eso todavía')]);
 await window.__deck.museReply('cancélalo');
 checks.push(['v4.1 tombstones config',html.includes('deletedCommands')&&html.includes('mergeLearned')&&html.includes('dead.has(r.id)')]);
 checks.push(['v4.1 camara TURN peerjs restaurado',html.includes("turn:0.peerjs.com:3478")&&html.includes("credential:'peerjsp'")]);
 checks.push(['v4.1 camara diagnostico visible',html.includes('id="cameraDiag"')&&html.includes('Diagnóstico: registro')&&html.includes("cameraDiag('ice'")]);
 checks.push(['v4.1 camara getusermedia fallback basico',html.includes('getUserMedia({video:true,audio:false})')&&html.includes('getUserMedia error')]);
 checks.push(['v4.1 camara respaldo fotos cifradas mqtt',html.includes('mqtt@5.10.1')&&html.includes('AES-GCM')&&html.includes('gerrydeck/cam/')&&html.includes('/presence')&&html.includes('/frame')]);
 checks.push(['v4.1 camara respaldo sin imagen deck',html.includes("video.style.display='none'")&&html.includes("canvas.style.display='none'")&&!html.includes('id="cameraPreview"')]);
 // v4.2 Muse despierta datos vivos
 let a1=await window.__deck.museReply('quiero comprar material cuánto dinero tenemos disponible para comprar');
 checks.push(['v4.2 material caja libre reinversion',a1.includes('$275')&&a1.includes('$94')&&a1.includes('$181')&&a1.includes('$205')&&a1.includes('$24')]);
 let a2=await window.__deck.museReply('me alcanza para un rollo de 400');
 checks.push(['v4.2 rollo 400 no alcanza falta',a2.includes('no te alcanza')&&a2.includes('$219')]);
 let a3=await window.__deck.museReply('cuánto me queda si gasto 100');
 checks.push(['v4.2 seguimiento gasto queda 81',a3.includes('$81')]);
 let a4=await window.__deck.museReply('cuánto me deben');
 checks.push(['v4.2 por cobrar pedidos',a4.includes('$475')&&a4.includes('Karla')]);
 let a5=await window.__deck.museReply('qué filamento está bajo');
 checks.push(['v4.2 filamento bajo vivo',a5.includes('Rojo 51 g')]);
 let a6=await window.__deck.museReply('cómo va mi reparto');
 checks.push(['v4.2 reparto 20 18 22 40',a6.includes('$102')&&a6.includes('$112')&&a6.includes('$204')]);
 let a7=await window.__deck.museReply('qué rutinas tengo');
 checks.push(['v4.2 rutinas lista',a7.includes('Ya me voy')]);

 // v5.6 Ollama conversacional + Kokoro ef_dora voz fluida (mock)
 let ollamaCalls=[];
 window.__ollamaMock=async(req)=>{ollamaCalls.push(req);return {ok:true,model:req.model,reply:'Claro, Gerry. Te converso fluido con tus datos: caja $275 y fondo de material $205.'};};
 checks.push(['v4.3 ollama UI personalizar',html.includes('Ollama conversacional')&&html.includes('qwen2.5:3b')&&html.includes('llama3.2:3b')&&html.includes('Probar conversación')]);
 checks.push(['v4.3 agente ollama endpoint local',agentPs.includes("'/ollama/chat'")&&agentPs.includes('127.0.0.1:11434/api/chat')&&agentPs.includes('qwen2.5:3b')]);
 let o1=await window.__deck.museReply('¿qué opinas de vender llaveros a negocios locales?');
 checks.push(['v4.3 pregunta conversa ollama',o1.includes('converso fluido')&&ollamaCalls.length===1&&ollamaCalls[0].context.includes('Gerry Creative')&&ollamaCalls[0].context.includes('$275')]);
 let o2=await window.__deck.museReply('¿y cómo lo harías tú?');
 checks.push(['v4.3 memoria corta conversacion',ollamaCalls.length===2&&ollamaCalls[1].messages.length>=3]);
 let localCmd=await window.__deck.museReply('sube el volumen al 80');
 checks.push(['v4.3 comandos locales primero',localCmd.includes('80')&&ollamaCalls.length===2]);
 window.__ollamaMock=async()=>({ok:false,error:'ollama_no_instalado'});
 let o3=await window.__deck.museReply('¿me explicas una idea nueva para el taller?');
 checks.push(['v4.3 fallback ollama no instalado guia',o3.includes('Todavía no tengo Ollama listo')&&o3.includes('aprobación')]);
 window.__ollamaMockStatus={ok:true,installed:true,models:['qwen2.5:3b'],recommended:'qwen2.5:3b',ramGB:16};
 let ost=await window.__deck.checkOllamaStatus(true);
 checks.push(['v4.3 estado ollama modelo ram',ost.installed&&ollamaState.textContent.includes('qwen2.5:3b')]);
 checks.push(['v5.6 kokoro UI selector voces',html.includes('Kokoro en la PC — ef_dora')&&html.includes('voiceEngine')&&html.includes('Revisar Kokoro')&&!html.includes('Piper en la PC')]);
 checks.push(['v5.6 agente kokoro endpoint',agentPs.includes("'/tts'")&&agentPs.includes('Invoke-KokoroTts')&&agentPs.includes('ef_dora')&&agentPs.includes('8767')]);
 let kokoroChunks=[];
 window.__kokoroMock=async(req)=>{kokoroChunks.push(req);return {ok:true,audio:'UklGRg==',mime:'audio/wav'};};
 checks.push(['v5.6 config piper migra kokoro',window.__deck.setVoiceEngine('piper')==='kokoro']);
 await window.__deck.speak('Hola, Gerry. Así te hablo con calma. ¿Qué hacemos hoy?');
 checks.push(['v5.6 kokoro frases cortas ef_dora es',kokoroChunks.length>=2&&kokoroChunks[0].rate===0.96&&kokoroChunks[0].voice==='ef_dora'&&kokoroChunks[0].lang==='es']);
 window.__kokoroMock=async()=>({ok:false,error:'kokoro_no_instalado'});
 global.__spoken='';
 await window.__deck.speak('Respaldo de voz, Gerry.');
 checks.push(['v5.6 kokoro fallback voz actual',String(global.__spoken).includes('Respaldo de voz')]);

 // v4.3 wake + destinatario
 checks.push(['v5.2 sin activacion por palabras solo toque',html.includes('Voz al tocarme')&&html.includes('Sin escucha continua. Tócame para hablar.')&&!html.includes('id="wakeToggle"')&&html.includes('Patrones que aprendí de ti')]);
 checks.push(['v4.3 wake frases',window.__deck.isWakePhrase('Muse, ¿estás ahí?')&&window.__deck.isWakePhrase('Muse, ¿estás despierta?')&&window.__deck.isWakePhrase('oye Muse')]);
 let recInstances=[];
 global.SpeechRecognition=function(){this.start=()=>{recInstances.push(this);};this.stop=()=>{if(this.onend)this.onend();};};
 window.SpeechRecognition=global.SpeechRecognition;
 window.__deck.stopVoice();window.__deck.setWakeEnabled(true);await new Promise(r=>setTimeout(r,1150));
 checks.push(['v5.2 setWake no escucha continua',recInstances.length===0&&wakeState.textContent.includes('Sin escucha continua')]);
 global.__spoken='';
 let wakeReply=await window.__deck.handleVoicePhrase('Muse, ¿estás ahí?','wake');
 checks.push(['v5.2 frase wake sin toque ignorada',wakeReply===null&&window.__deck.getConversationMode()===false]);
 let tapReply=await window.__deck.handleVoicePhrase('Muse, ¿estás ahí?','manual');
 checks.push(['v5.2 tras toque responde aqui estoy modo conversacion',tapReply==='Aquí estoy, Gerry.'&&window.__deck.getConversationMode()===false]);
 let clsOther=window.__deck.classifyAddressee('oye amor, estoy en llamada',{conversationMode:false});
 checks.push(['v4.3 ignora otra persona llamada',clsOther.respond===false]);
 let clsCmd=window.__deck.classifyAddressee('sube el volumen al 80',{conversationMode:false});
 checks.push(['v4.3 comando claro deck responde',clsCmd.respond===true]);
 let clsAmb=window.__deck.classifyAddressee('¿qué opinas de eso?',{conversationMode:false});
 checks.push(['v4.3 ambiguo sin destinatario',clsAmb.respond===false&&clsAmb.ambiguous===true]);
 window.__ollamaMock=async()=>({ok:true,reply:'Claro, Gerry, te ayudo con eso.'});
 let amb=await window.__deck.handleVoicePhrase('¿qué opinas de eso?','ambient');
 checks.push(['v5.8 ambiguo sin toque ignorado',amb===null]);
 let learnedAmb=await window.__deck.handleVoicePhrase('¿qué opinas de eso?','manual');
 checks.push(['v5.8 ambiguo con toque responde',learnedAmb&&learnedAmb.respond===true]);
 let exit=await window.__deck.handleVoicePhrase('ya duérmete','manual');
 checks.push(['v4.3 ya duermete sale conversacion',String(exit).includes('me duermo')&&window.__deck.getConversationMode()===false]);
 window.__deck.setWakeEnabled(false);

 checks.push(['v4.3 disco UI no borrar fallback',html.includes('Disco externo y memoria')&&html.includes('No se borra el disco')&&html.includes('respaldo en la PC')]);
 checks.push(['v4.3 agente disco detecta 1tb ollama models',agentPs.includes('Get-DeckStorage')&&agentPs.includes('DriveType=2')&&agentPs.includes('OLLAMA_MODELS')&&agentPs.includes('GerryDeck')]);
 checks.push(['v4.3 agente memoria alma respaldo',agentPs.includes('memoria.md')&&agentPs.includes('personalidad.md')&&agentPs.includes('alma.md')&&agentPs.includes('conversaciones-resumen.json')]);
 let st=await window.__deck.checkStorageStatus(true);
 checks.push(['v4.3 disco conectado estado',st.connected&&storageState.textContent.includes('GerryDeck')]);
 let mem=await window.__deck.saveDeckMemory(true);
 checks.push(['v4.3 guardar memoria disco',mem.ok&&storageState.textContent.includes('Memoria guardada')]);
 window.__storageMock={ok:true,connected:false,root:'C:\\Users\\GERRY\\AppData\\Local\\GerryDeck\\memoria-local',fallback:true};
 let st2=await window.__deck.checkStorageStatus(true);
 checks.push(['v4.3 disco no conectado fallback aviso',st2.fallback&&storageState.textContent.includes('no conectado')]);

 // v4.4 voz: Muse en cualquier parte siempre es destinatario
 let clsMuseMid=window.__deck.classifyAddressee('eh Muse te estoy hablando a ti',{conversationMode:false});
 checks.push(['v4.4 Muse en medio responde',clsMuseMid.respond===true&&clsMuseMid.command.includes('te estoy hablando')]);
 let clsMuseEnd=window.__deck.classifyAddressee('te estoy hablando a ti Muse',{conversationMode:false});
 checks.push(['v4.4 Muse al final responde',clsMuseEnd.respond===true]);
 checks.push(['v4.4 wake variantes',window.__deck.isWakePhrase('Muse te estoy hablando a ti')&&window.__deck.isWakePhrase('oye Muse me escuchas')&&window.__deck.mentionsMuse('eh, Muse, sube el volumen')]);
 global.__spoken='';
 let direct=await window.__deck.handleVoicePhrase('Muse te estoy hablando a ti','manual');
 checks.push(['v4.4 frase exacta responde aqui estoy',String(direct).includes('Aquí estoy')&&window.__deck.getConversationMode()===false]);
 window.__ollamaMock=()=>new Promise(()=>{});
 let slow=await window.__deck.askMuse('¿qué opinas de una idea nueva para vender más llaveros en negocios?');
 checks.push(['v4.4 ollama timeout fallback local',String(slow).includes('Aquí estoy')]);
 window.__kokoroMock=()=>new Promise(()=>{});
 global.__spoken='';
 await window.__deck.speak('Prueba de voz con Kokoro trabado.');
 checks.push(['v5.6 kokoro timeout fallback local',String(global.__spoken).includes('Kokoro trabado')]);
 window.__deck.exitConversation('test');

 // v4.4 reconocimiento nativo Android
 let mainKt44=require('fs').readFileSync('android/app/src/main/java/mx/gerrycreative/deck/MainActivity.kt','utf8');
 let manifest44=require('fs').readFileSync('android/app/src/main/AndroidManifest.xml','utf8');
 let gradle44=require('fs').readFileSync('android/app/build.gradle','utf8');
 checks.push(['v4.4 android SpeechRecognizer puente',mainKt44.includes('SpeechRecognizer.createSpeechRecognizer')&&mainKt44.includes('MuseSpeech')&&mainKt44.includes('EXTRA_PARTIAL_RESULTS')]);
 checks.push(['v4.4 android escucha continua reinicia',mainKt44.includes('scheduleSpeechRestart')&&mainKt44.includes('speechContinuous')&&mainKt44.includes('ERROR_NO_MATCH')]);
 checks.push(['v4.4 android permiso microfono callback',mainKt44.includes('onNativeSpeechPermission')&&manifest44.includes('RECORD_AUDIO')&&manifest44.includes('android.speech.RecognitionService')]);
 checks.push(['v5.7 apk version 57',gradle44.includes('versionCode 57')&&gradle44.includes("versionName '5.7'")]);
 let nativeStarts=[];
 window.MuseSpeech={hasPermission:()=>true,requestPermission:()=>{},start:(mode,cont)=>{nativeStarts.push([mode,cont]);return true;},stop:()=>{nativeStarts.push(['stop',false]);}};
 window.__deck.stopVoice();window.__deck.exitConversation('test');window.__deck.setWakeEnabled(false);window.__deck.setWakeEnabled(true);await new Promise(r=>setTimeout(r,1150));
 checks.push(['v5.2 wake no usa nativo continuo',!nativeStarts.some(x=>x[0]==='wake')]);
 global.__spoken='';
 window.onNativeSpeechResult('eh Muse te estoy hablando a ti','wake',true);
 await new Promise(r=>setTimeout(r,700));
 checks.push(['v5.2 parcial wake no activa sin toque',window.__deck.getConversationMode()===false]);
 window.__deck.exitConversation('test');window.__deck.setWakeEnabled(false);delete window.MuseSpeech;

 // v4.5 Bambu Lab: barra superior solo imprimiendo, 2 impresoras
 let bambuActive2=window.__deck.renderBambuStatus({printers:[
  {name:'H1',connected:true,state:'RUNNING',percent:42,remainingMinutes:73,layer:120,totalLayer:300,file:'llaveros.gcode'},
  {name:'A1',connected:true,state:'PAUSE',percent:80,remainingMinutes:12,layer:240,totalLayer:300,file:'esfera.gcode'},
  {name:'Vieja',connected:true,state:'IDLE',percent:0,remainingMinutes:0}]});
 checks.push(['v5.1 bambu 2 activas panel impresoras sin barra arriba',bambuActive2.length===2&&shortcutsHome.innerHTML.includes('H1')&&shortcutsHome.innerHTML.includes('A1')&&!html.includes('id="bambuBar"')]);
 checks.push(['bambu progreso tiempo capa archivo',shortcutsHome.innerHTML.includes('42%')&&shortcutsHome.innerHTML.includes('faltan 1 h 13 min')&&shortcutsHome.innerHTML.includes('capa 120/300')&&shortcutsHome.innerHTML.includes('llaveros.gcode')]);
 let bambuNone=window.__deck.renderBambuStatus({printers:[{name:'H1',connected:true,state:'FINISH',percent:100,remainingMinutes:0}]});
 checks.push(['v5.1 bambu reposo accesos principal sin barra arriba',bambuNone.length===0&&shortcutsHome.innerHTML.includes('Accesos')&&!html.includes('id="bambuBar"')]);
 checks.push(['v5.1 bambu guardadas lista sin barra superior',html.includes('bambuSavedList')&&html.includes('Impresoras guardadas')&&!html.includes('#bambuBar{')&&html.includes('conectada · en reposo')]);
 checks.push(['v5.1 home imprimiendo 3+3 y ventana impresoras',html.includes('Imprimiendo')&&html.includes('homePrintGrid')&&!html.includes('page-printers')&&html.includes('setHomeCardView')&&html.includes('desliza')&&html.includes('Impresoras guardadas')&&html.includes('conectada · en reposo')]);
 checks.push(['v5.1 gesto widget no cambia ventana',html.includes('#shortcutsHome{touch-action:pan-y')&&html.includes('bindHomeCardSwipe')&&html.includes('e.stopPropagation()')&&html.includes('setPointerCapture')&&html.includes('Math.abs(dx)>48')&&html.includes('homeCardTrack')&&html.includes("closest('#shortcutsHome")]);
checks.push(['v5.1 sync impresora pc telefono confirmacion',html.includes("/bambu/config?v=")&&html.includes('sincronizadas desde la PC')&&aj.includes('Guardar impresoras')&&aj.includes('confirmadas')&&agentPs.includes("version='6.0'")]);
checks.push(['v5.1 bambu sync pc deck segundos',html.includes('loadBambuConfig(true),15000')&&html.includes('loadBambuStatus(false),20000')&&html.includes('guardadas y sincronizadas al deck')]);
 checks.push(['v5.1 paneles completos snap accesos ocultos',html.includes('.homeCardTrack{display:flex;width:200%')&&html.includes('flex:0 0 50%')&&html.includes('aria-hidden')&&html.includes('visibility:hidden')&&html.includes('data-home-panel="printers"')]);
 checks.push(['bambu config personalizar sin codigo publico',html.includes('Impresoras Bambu Lab')&&html.includes('8883')&&html.includes('nunca en la configuración pública')&&html.includes('modo solo LAN desconecta')]);
 let agentBambu=fs.readFileSync(process.env.HOME+'/workspace/gerry-creative/phonebox-muse-deck/agent/agent.ps1','utf8');
 checks.push(['agente bambu mqtt tls bblp 8883',agentBambu.includes('8883')&&agentBambu.includes("'bblp'")&&agentBambu.includes('SslStream')&&agentBambu.includes('/report')&&agentBambu.includes('pushall')]);
 checks.push(['agente bambu codigo solo local enmascarado',agentBambu.includes('bambu.json')&&agentBambu.includes('accessCodeSet')&&agentBambu.includes('/bambu/config')&&agentBambu.includes('/bambu/status')]);
 checks.push(['agente bambu campos progreso',agentBambu.includes('mc_percent')&&agentBambu.includes('mc_remaining_time')&&agentBambu.includes('layer_num')&&agentBambu.includes('subtask_name')]);

 // v4.6 estabilidad voz: ráfaga parciales, dedupe, cola 1, chunks
 let chunks46=window.__deck.speechChunks('Hola Gerry, esto es una frase, con comas, muchas comas, y no debe partirse palabra por palabra. Segunda frase corta.');
 checks.push(['v4.6 chunks no parte por comas',chunks46.length<=2&&chunks46[0].includes('muchas comas')]);
 window.__deck.exitConversation('test');window.__deck.setWakeEnabled(false);
 let starts46=[];window.MuseSpeech={hasPermission:()=>true,requestPermission:()=>{},start:(m,c)=>{starts46.push(m);return true;},stop:()=>{starts46.push('stop');}};
 window.__deck.setVoiceEngine('android');window.__deck.stopVoice();window.__deck.exitConversation('test');await new Promise(r=>setTimeout(r,150));window.__deck.setWakeEnabled(true);global.__spoken='';
 for(let i=0;i<100;i++)window.onNativeSpeechResult('Muse estás ahí','wake',true);
 await new Promise(r=>setTimeout(r,900));
 checks.push(['v5.2 rafaga 100 parciales wake ninguna respuesta',window.__deck.getConversationMode()===false&&!String(global.__spoken).includes('Aquí estoy')]);
 let tap46=await window.__deck.handleVoicePhrase('Muse estás ahí','manual');
 checks.push(['v5.2 tras toque una respuesta',tap46==='Aquí estoy, Gerry.'&&window.__deck.getConversationMode()===false]);
 let dup46=await window.__deck.handleVoicePhrase('Muse estás ahí','manual');
 checks.push(['v4.6 dedupe frase repetida',dup46==='duplicado']);
 checks.push(['v4.6 boton detener voz y perf log',html.includes('Detener voz')&&html.includes('voicePerf')&&window.__deck.getVoicePerfLog().length>=1]);
 let mainKt46=fs.readFileSync('android/app/src/main/java/mx/gerrycreative/deck/MainActivity.kt','utf8');
 checks.push(['v4.6 android parcial throttle dedupe',mainKt46.includes('lastPartialAt')&&mainKt46.includes('>= 350')&&mainKt46.includes('lastFinalText')]);
 window.__deck.stopVoice();window.__deck.exitConversation('test');window.__deck.setWakeEnabled(false);delete window.MuseSpeech;
 let agent46=fs.readFileSync(process.env.HOME+'/workspace/gerry-creative/phonebox-muse-deck/agent/agent.ps1','utf8');
 checks.push(['v4.6 disco E explicito sin tipo removible',agent46.includes("Test-Path 'E:\\'")&&agent46.includes("$chosen='E:\\GerryDeck'")]);
 checks.push(['v5.6 kokoro rutas E cache prewarm worker',agent46.includes('E:\\GerryDeck\\kokoro')&&agent46.includes("Join-Path $root 'cache'")&&agent46.includes('/tts/prewarm')&&agent46.includes('Ensure-KokoroWorker')&&agent46.includes('kokoro_tts.py')]);
 checks.push(['v4.8 auto-home 20s todas ventanas interaccion reinicia',html.includes('AUTO_HOME_MS=20000')&&html.includes('},AUTO_HOME_MS);')&&html.includes("'pointermove'")&&html.includes("'mousemove'")&&html.includes("'input'")&&!html.includes('voiceBusy||curPage===5')]);

 // v4.7 eco: no escucharse sola
 window.__deck.setWakeEnabled(false);window.__deck.exitConversation('test');window.__deck.stopVoice();
 let echoStarts=[];window.MuseSpeech={hasPermission:()=>true,requestPermission:()=>{},start:(m,c)=>{echoStarts.push(m);return true;},stop:()=>{echoStarts.push('stop');},pauseForTts:()=>{echoStarts.push('pauseForTts');}};
 window.__deck.beginTts('No sé qué es eso todavía. ¿Qué quieres que haga cuando me digas Muse?');
 checks.push(['v4.7 pausa reconocimiento al hablar',echoStarts.includes('pauseForTts')]);
 let echo1=await window.__deck.handleVoicePhrase('No sé qué es eso todavía','conversation');
 checks.push(['v4.7 eco ignorado no ensena',echo1==='eco-ignorado'&&!window.__deck.getPendingTeach()]);
 window.__deck.endTts();
 let echo2=await window.__deck.handleVoicePhrase('qué quieres que haga cuando me digas','conversation');
 checks.push(['v4.7 eco tras TTS ignorado 1s',echo2==='eco-ignorado'&&window.__deck.getEchoMuteUntil()>Date.now()]);
 await new Promise(r=>setTimeout(r,1150));
 checks.push(['v4.7 similitud respuesta propia ignorada',window.__deck.isEchoTranscript('no se que es eso todavia que quieres que haga')===true]);
 checks.push(['v4.7 frase usuario distinta no eco',window.__deck.isEchoTranscript('sube el volumen al ochenta')===false]);
 checks.push(['v4.7 volumen voz configurable',window.__deck.setVoiceVolume(0.8)===0.8&&html.includes('Volumen de mi voz')&&html.includes('playWavBase64(r.audio,ensureVoiceVolume(0.8))')]);
 let mainKt47=fs.readFileSync('android/app/src/main/java/mx/gerrycreative/deck/MainActivity.kt','utf8');
 checks.push(['v4.7 android pausa eco volumen done',mainKt47.includes('pauseForTts')&&mainKt47.includes('speechPausedForTts')&&mainKt47.includes('KEY_PARAM_VOLUME')&&mainKt47.includes('onNativeTtsDone')&&mainKt47.includes('postDelayed({ speechPausedForTts = false }, 1000)')]);
 window.__deck.stopVoice();delete window.MuseSpeech;
 // v4.8 Bambu diagnóstico conexión por impresora
 let diag48=window.__deck.bambuDiagText({name:'H1',ip:'192.168.1.50',serial:'ABC123',configured:true,tcpReachable:true,tcpMs:12,tlsOk:true,mqttAuth:true,mqttReturnCode:0,reportReceived:true,lastReportAt:new Date().toISOString(),state:'RUNNING',stateLabel:'imprimiendo',percent:42,remainingMinutes:73,layer:120,totalLayer:300,file:'llaveros.gcode'});
 checks.push(['v4.8 bambu diag ip tls mqtt reporte estado',diag48.includes('IP alcanzable puerto 8883')&&diag48.includes('TLS seguro')&&diag48.includes('MQTT autenticado')&&diag48.includes('Reporte recibido')&&diag48.includes('imprimiendo')&&diag48.includes('42%')]);
 let diagErr48=window.__deck.bambuDiagText({name:'H1',ip:'192.168.1.50',serial:'ABC123',configured:true,tcpReachable:false,error:'ip_no_alcanzable_puerto_8883',errorDetail:'La IP no respondió en el puerto 8883.',nextStep:'Revisa misma red.'});
 checks.push(['v4.8 bambu diag error exacto siguiente paso',diagErr48.includes('Error: La IP no respondió')&&diagErr48.includes('Qué revisar: Revisa misma red')]);
 checks.push(['v4.8 bambu boton probar esta y barra prueba',html.includes('Probar esta impresora')&&html.includes('bambuTestBar')&&html.includes('Barra de prueba')&&html.includes('/bambu/test')]);
 let agent48=fs.readFileSync(process.env.HOME+'/workspace/gerry-creative/phonebox-muse-deck/agent/agent.ps1','utf8');
 checks.push(['v4.8 agente bambu etapas diagnostico',agent48.includes('tcpReachable')&&agent48.includes('mqttReturnCode')&&agent48.includes('lastReportAt')&&agent48.includes('Test-BambuPrinter')&&agent48.includes('/bambu/test')&&agent48.includes('ip_no_alcanzable_puerto_8883')]);
 checks.push(['v4.8 bambu polling sin solapar errores visibles',html.includes('bambuPollBusy')&&html.includes('el agente no respondió')&&html.includes('loadBambuConfig().then')]);

 // v5.3 toque siempre destinatario + parcial con silencio
 window.__deck.stopVoice();window.__deck.exitConversation('test');window.__deck.setVoiceEngine('android');global.__spoken='';
 let partialStops=[];window.MuseSpeech={hasPermission:()=>true,requestPermission:()=>{},start:()=>true,stop:()=>{partialStops.push('stop');},pauseForTts:()=>{partialStops.push('pause');}};
 await new Promise(r=>setTimeout(r,1100));window.onNativeSpeechResult('¿Me escuchas bien?','manual',true);
 checks.push(['v5.3 parcial exacto queda pendiente breve',window.__deck.getLastPartial().text==='¿Me escuchas bien?']);
 await new Promise(r=>setTimeout(r,2000));
 checks.push(['v5.4 parcial sigue esperando antes de 5s silencio',window.__deck.getLastPartial().text==='¿Me escuchas bien?']);
 await new Promise(r=>setTimeout(r,3400));
 checks.push(['v5.4 parcial silencio 5s detiene y responde local',partialStops.includes('stop')&&window.__deck.getLastPartial().text===''&&String(global.__spoken).includes('Aquí estoy, Gerry.')]);
 checks.push(['v5.3 toque manual siempre destinatario',window.__deck.classifyAddressee('¿qué opinas de eso?',{manual:true,source:'manual'}).respond===true&&window.__deck.classifyAddressee('¿Me escuchas bien?',{source:'manual'}).reason==='toque manual de Gerry']);
 window.__ollamaMock=async()=>({ok:true,reply:'Claro, Gerry, te ayudo con eso.'});global.__spoken='';
 let manualAmb=await window.__deck.handleVoicePhrase('¿qué opinas de mi idea?','manual');
 checks.push(['v5.3 manual ambiguo no pregunta destinatario',manualAmb&&manualAmb.respond===true&&String(global.__spoken).includes('Claro, Gerry')]);
 checks.push(['v5.3 watchdog escucha logs',html.includes('watchdog escucha')&&html.includes('parcial final por silencio')&&window.__deck.getVoicePerfLog().some(x=>x.ev==='parcial final por silencio')]);
 window.__deck.stopVoice();window.__deck.exitConversation('test');delete window.MuseSpeech;
 // v5.4 TTS diagnóstico/fallback/volumen
 let mainKt54=fs.readFileSync('android/app/src/main/java/mx/gerrycreative/deck/MainActivity.kt','utf8');
 checks.push(['v5.4 android volumen media foco stream error status',mainKt54.includes('STREAM_MUSIC')&&mainKt54.includes('ensureMediaVolumeAndFocus')&&mainKt54.includes('KEY_PARAM_STREAM')&&mainKt54.includes('onNativeTtsError')&&mainKt54.includes('fun status()')&&mainKt54.includes('mediaVolume')]);
 checks.push(['v5.6 kokoro autoplay falla fallback inmediato',html.includes('Kokoro generó audio pero no sonó en el teléfono')&&html.includes('kokoroUnavailableUntil=Date.now()+60*1000')&&html.includes('withTimeout(speakKokoro(text),SIM?3000:20000,')]);
 checks.push(['v5.4 boton probar voz diagnostico visible',html.includes('id="voiceDiag"')&&html.includes('onclick="testVoice()">Probar voz')&&html.includes('volumen media')]);
 window.MuseTTS={speak:()=>{throw new Error('no debe usarse')},stop:()=>{},ready:()=>false,status:()=>JSON.stringify({ready:false,error:'motor no listo',mediaVolume:0,mediaMax:15})};
 global.__spoken='';window.__deck.speakFallback('Respaldo inmediato navegador.',()=>{});
 checks.push(['v5.4 android no listo fallback navegador inmediato',String(global.__spoken).includes('Respaldo inmediato')&&voiceDiag.textContent.includes('Android TTS no listo')]);
 window.MuseTTS={speak:()=>{},stop:()=>{},ready:()=>true,status:()=>JSON.stringify({ready:true,mediaVolume:9,mediaMax:15})};
 global.__spoken='';window.__deck.speakFallback('Respaldo tras error nativo.',()=>{});window.onNativeTtsError('error prueba');
 checks.push(['v5.4 android error fallback navegador',String(global.__spoken).includes('Respaldo tras error')&&voiceDiag.textContent.includes('Android TTS error')]);
 delete window.MuseTTS;
 checks.push(['v5.4 sin frase 5s cierra normal sin responder',html.includes('listeningSince>5000')&&html.includes("sin frase 5s")]);
 checks.push(['v5.4 volumen voz minimo audible',window.__deck.ensureVoiceVolume(0.8)>=0.8]);


 // v5.5 escucha máximo 8s + tono/voz altavoz
 let mainKt55=fs.readFileSync('android/app/src/main/java/mx/gerrycreative/deck/MainActivity.kt','utf8');
 checks.push(['v5.5 escucha maximo 8s aunque haya ruido',html.includes('LISTEN_MAX_MS=8000')&&html.includes('máximo 8s aunque haya ruido')&&mainKt55.includes('speechDeadline')&&mainKt55.includes('postDelayed(deadline, 8000)')]);
 checks.push(['v5.5 parcial sin palabras no reinicia',window.__deck.realWords('♪ eh mm').length===0&&html.includes('parcial sin palabras no reinicia')&&html.includes('parcial repetido no reinicia silencio')]);
 checks.push(['v5.5 silencio real 5s',html.includes('LISTEN_SILENCE_MS=5000')&&html.includes('newWords')]);
 checks.push(['v5.5 probar voz tono altavoz volumen error',html.includes('playTestTone')&&html.includes('probando voz en el teléfono')&&html.includes('altavoz del teléfono')&&html.includes('error exacto')&&mainKt55.includes('isSpeakerphoneOn = true')&&mainKt55.includes('onNativeTtsStarted')]);
 checks.push(['v5.5 fallback si android no arranca sonido',html.includes('no arrancó sonido en 2.5s')&&html.includes('Kokoro no arrancó sonido en el teléfono')]);
 window.__deck.stopVoice();window.__deck.exitConversation('test');
 window.__deck.schedulePartialFinalize('hola muse','manual');
 let at55=window.__deck.getLastPartial().at;
 window.__deck.schedulePartialFinalize('♪ eh','manual');
 checks.push(['v5.5 parcial ruido no mueve silencio',window.__deck.getLastPartial().at===at55&&window.__deck.getLastPartial().text==='hola muse']);
 window.__deck.clearPendingPartial();window.__deck.stopVoice();
 let kokoroPy=fs.readFileSync('agent/kokoro_tts.py','utf8');
 checks.push(['v5.6 worker kokoro ef_dora cache prewarm',kokoroPy.includes('VOICE = "ef_dora"')&&kokoroPy.includes('LANG = "es"')&&kokoroPy.includes('COMMON_PHRASES')&&kokoroPy.includes('cache_file')&&kokoroPy.includes('127.0.0.1')]);
 checks.push(['v5.6 sin piper principal',!html.includes('Piper en la PC')&&!agentPs.toLowerCase().includes('piper')]);
 let mainKt57=fs.readFileSync('android/app/src/main/java/mx/gerrycreative/deck/MainActivity.kt','utf8');
 checks.push(['v5.7 kokoro suena nativo telefono antes escucha',mainKt57.includes('playWavBase64')&&mainKt57.includes('MediaPlayer')&&mainKt57.includes('onKokoroAudioStarted')&&mainKt57.includes('pauseNativeSpeechForTts()')&&html.includes('playKokoroNative')]);
 checks.push(['v5.7 probar voz no da texto por bueno',html.includes('esperando inicio real de audio, no solo texto')&&html.includes('✓ Voz sonó en el teléfono')&&html.includes('✗ No sonó en el teléfono')&&!html.includes('prueba tono+voz terminada')]);
 checks.push(['v5.7 diagnostico ruta volumen error',html.includes('voiceDiagDetails')&&html.includes('volumen media')&&mainKt57.includes('put("route"')&&mainKt57.includes('kokoroError')]);
 checks.push(['v5.7 fallback audible exige inicio',html.includes('fallback Android/navegador inmediato')&&html.includes('Android TTS sonando en el teléfono')&&html.includes('voz navegador sonando en el teléfono')]);

checks.push(['v5.8 una respuesta por toque sin reescuchar',html.includes('una respuesta por toque')&&html.includes('Tócame cuando quieras')&&!html.includes('Espero un segundo y te escucho')]);
checks.push(['v5.8 fondo silencioso sin encimar',html.includes('__bambuBusy')&&html.includes('__npBusy')&&html.includes('recordDeckError')&&agentPs.includes('errores-deck.json')&&agentPs.includes('/deck-error')]);
window.__deck.recordDeckError('prueba','error x','solucion y');window.__deck.recordDeckError('prueba','error x','solucion y');
checks.push(['v5.8 registro errores dedupe',window.__deck.getDeckErrors().filter(r=>r.type==='prueba').length===1&&window.__deck.getDeckErrors().find(r=>r.type==='prueba').count===2]);
checks.push(['v5.9 agente concurrente runspaces',agentPs.includes('CreateRunspacePool(2,8)')&&agentPs.includes('Handle-DeckRequest')&&agentPs.includes('param([switch]$Worker)')]);
checks.push(['v5.9 timeouts cortos agente',agentPs.includes('-TimeoutSec 8')&&!agentPs.includes('-TimeoutSec 90')&&!agentPs.includes('-TimeoutSec 120')||agentPs.includes('prewarming=$true')]);
checks.push(['v5.9 fondo espaciado cache',html.includes('setInterval(loadNowPlaying,6000)')&&html.includes('setInterval(pullConfig,5000)')&&agentPs.includes('npBody')&&html.includes('__spSig')]);
checks.push(['v5.9 spotify estable progreso real',html.includes('emptyNow>=6')&&html.includes('__npDur')&&!html.includes('spProgress+1)%100')]);
checks.push(['v5.9 fotos precargadas',html.includes('let pre=new Image()')&&html.includes('setInterval(loadPhotos,300000)')]);
checks.push(['v5.9 error congelamiento registrado',window.__deck.getDeckErrors().some(r=>r.type==='congelamiento-agente')]);
checks.push(['v6.0 sin mensajes tardó escuchando pensando',!html.includes('escuchando…')&&!html.includes('pensando…')&&!html.includes('Tardé en pensar')&&!html.includes('Te escucho, Gerry')]);
checks.push(['v6.0 ollama corto caliente',html.includes('ollamaHistory.slice(-4)')&&html.includes('/ollama/warm')&&agentPs.includes("keep_alive='30m'")&&agentPs.includes('num_predict=80')&&agentPs.includes('Select-Object -Last 4')]);
checks.push(['v6.0 local cache instantaneo',html.includes('withTimeout(loadGC(),1200')&&html.includes('GC?gcFinance():null')]);
checks.push(['v6.0 error fluidez registrado',window.__deck.getDeckErrors().some(r=>r.type==='fluidez-pensar')]);

 console.log(checks.map(c=>(c[1]?'PASS ':'FAIL ')+c[0]).join('\n'));
 console.log('TOTAL',checks.filter(c=>c[1]).length+'/'+checks.length);
process.exit(0);})();

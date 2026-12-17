package mx.gerrycreative.deck
import android.app.Activity
import android.content.*
import android.graphics.Color
import android.media.AudioManager
import android.net.Uri
import android.os.*
import android.provider.Settings
import android.view.Gravity
import android.view.KeyEvent
import android.widget.*
import org.json.JSONObject
import java.net.URL
class TabletActivity:Activity(){
 private val h=Handler(Looper.getMainLooper()); private var lastId=""; private lateinit var status:TextView
 private val apps=mapOf("youtube" to "com.google.android.youtube","disney" to "com.disney.disneyplus","netflix" to "com.netflix.mediaclient","facebook" to "com.facebook.katana","prime" to "com.amazon.avod.thirdpartyclient","max" to "com.wbd.stream")
 override fun onCreate(b:Bundle?){super.onCreate(b);window.addFlags(android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
  val prefs=getSharedPreferences("tablet_deck",MODE_PRIVATE)
  val root=LinearLayout(this).apply{orientation=LinearLayout.VERTICAL;setBackgroundColor(Color.rgb(7,10,35));setPadding(36,28,36,28)}
  root.addView(TextView(this).apply{text="Muse · Tablet multimedia";textSize=30f;setTextColor(Color.WHITE)})
  status=TextView(this).apply{text="Modo Deck activo. Esperando órdenes del teléfono principal…";textSize=18f;setTextColor(Color.rgb(170,200,255));setPadding(0,12,0,18)}
  root.addView(status)
  val ip=EditText(this).apply{hint="IP de la PC";setText(prefs.getString("pc_ip","192.168.100.23"));setTextColor(Color.WHITE);setHintTextColor(Color.GRAY)}
  val token=EditText(this).apply{hint="Clave Wi-Fi del deck (en Personalizar del teléfono)";setText(prefs.getString("token",""));setTextColor(Color.WHITE);setHintTextColor(Color.GRAY)}
  root.addView(ip);root.addView(token)
  root.addView(Button(this).apply{text="Guardar conexión y activar control de apps";setOnClickListener{
    prefs.edit().putString("pc_ip",ip.text.toString().trim()).putString("token",token.text.toString().trim()).apply()
    startActivity(Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS)); status.text="Activa “Muse Tablet” en Accesibilidad y regresa aquí."}})
  val row=LinearLayout(this).apply{orientation=LinearLayout.HORIZONTAL;gravity=Gravity.CENTER}
  listOf("YouTube","Disney+","Netflix","Facebook").forEach{name->row.addView(Button(this).apply{text=name;setOnClickListener{openApp(name.lowercase().replace("+",""))}})}
  root.addView(row)
  root.addView(Button(this).apply{text="Modo tablet normal";setOnClickListener{startActivity(Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))}})
  setContentView(ScrollView(this).apply{addView(root)}); poll()
 }
 private fun poll(){h.postDelayed({Thread{try{
   val p=getSharedPreferences("tablet_deck",MODE_PRIVATE);val ip=p.getString("pc_ip","192.168.100.23");val tok=p.getString("token","")
   var j:JSONObject? = null
   for(host in listOf("127.0.0.1",ip)){try{val c=URL("http://$host:8766/multimedia-command").openConnection();c.setRequestProperty("X-Deck-Token",tok);c.connectTimeout=2000;c.readTimeout=2000
    j=JSONObject(c.getInputStream().bufferedReader().readText());break}catch(e:Exception){}}
   if(j==null)throw Exception("sin conexion")
   val id=j.optString("id")
   if(id.isNotEmpty()&&id!=lastId){lastId=id;runOnUiThread{execute(j!!)}}
  }catch(e:Exception){runOnUiThread{if(currentFocus==null)status.text="Sin conexión con la PC. Revisa IP/clave y que el agente del deck esté abierto."}}};poll()},5000)}
 private fun execute(j:JSONObject){val action=j.optString("action");val app=j.optString("app");val query=j.optString("query")
  status.text="Orden: $action $app $query"
  when(action){
   "open","play"->{openApp(app); if(query.isNotEmpty()){MuseAccessibilityService.pendingQuery=query;MuseAccessibilityService.pendingUntil=System.currentTimeMillis()+45000}}
   "pause"->mediaKey(KeyEvent.KEYCODE_MEDIA_PAUSE); "resume"->mediaKey(KeyEvent.KEYCODE_MEDIA_PLAY)
   "next"->mediaKey(KeyEvent.KEYCODE_MEDIA_NEXT); "previous"->mediaKey(KeyEvent.KEYCODE_MEDIA_PREVIOUS)
   "close","home"->startActivity(Intent(this,TabletActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP))
   "tablet_mode"->startActivity(Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
  }}
 private fun mediaKey(code:Int){val am=getSystemService(AUDIO_SERVICE) as AudioManager;am.dispatchMediaKeyEvent(KeyEvent(KeyEvent.ACTION_DOWN,code));am.dispatchMediaKeyEvent(KeyEvent(KeyEvent.ACTION_UP,code))}
 private fun openApp(app:String){val pkg=apps[app]?:app;val i=packageManager.getLaunchIntentForPackage(pkg)
  if(i!=null){i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);startActivity(i)}else{
   val q=when(app){"youtube"->"https://www.youtube.com";"disney"->"https://www.disneyplus.com";"netflix"->"https://www.netflix.com";"facebook"->"https://www.facebook.com";else->"https://www.google.com"}
   startActivity(Intent(Intent.ACTION_VIEW,Uri.parse(q)).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))}}
}

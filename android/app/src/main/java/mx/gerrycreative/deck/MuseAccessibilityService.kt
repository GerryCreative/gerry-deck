package mx.gerrycreative.deck
import android.accessibilityservice.AccessibilityService
import android.os.*
import android.view.accessibility.*
class MuseAccessibilityService:AccessibilityService(){
 companion object{var pendingQuery="";var pendingUntil=0L}
 private var stage=0;private var lastAction=0L
 override fun onInterrupt(){}
 override fun onAccessibilityEvent(e:AccessibilityEvent?){
  if(pendingQuery.isEmpty()||System.currentTimeMillis()>pendingUntil)return
  if(System.currentTimeMillis()-lastAction<1200)return
  val root=rootInActiveWindow?:return
  val nodes=mutableListOf<AccessibilityNodeInfo>();collect(root,nodes)
  if(stage==0){
   val search=nodes.firstOrNull{n->val t=((n.text?:"").toString()+" "+(n.contentDescription?:"")).lowercase();n.isClickable&&(t.contains("buscar")||t.contains("search"))}
   if(search!=null){search.performAction(AccessibilityNodeInfo.ACTION_CLICK);stage=1;lastAction=System.currentTimeMillis();return}
   stage=1
  }
  if(stage==1){
   val input=nodes.firstOrNull{it.isEditable}
   if(input!=null){val b=Bundle();b.putCharSequence(AccessibilityNodeInfo.ACTION_ARGUMENT_SET_TEXT_CHARSEQUENCE,pendingQuery)
    input.performAction(AccessibilityNodeInfo.ACTION_SET_TEXT,b);stage=2;lastAction=System.currentTimeMillis();return}
  }
  if(stage==2){
   val q=pendingQuery.lowercase()
   val result=nodes.filter{it.isClickable}.firstOrNull{n->((n.text?:"").toString()+" "+(n.contentDescription?:"")).lowercase().contains(q.split(" ").first())}
   if(result!=null){result.performAction(AccessibilityNodeInfo.ACTION_CLICK);stage=3;lastAction=System.currentTimeMillis();return}
  }
  if(stage==3){
   val play=nodes.firstOrNull{n->val t=((n.text?:"").toString()+" "+(n.contentDescription?:"")).lowercase();n.isClickable&&(t.contains("reproducir")||t.contains("play")||t.contains("ver ahora"))}
   if(play!=null){play.performAction(AccessibilityNodeInfo.ACTION_CLICK);pendingQuery="";stage=0}
  }
 }
 private fun collect(n:AccessibilityNodeInfo,out:MutableList<AccessibilityNodeInfo>){out.add(n);for(i in 0 until n.childCount){n.getChild(i)?.let{collect(it,out)}}}
}

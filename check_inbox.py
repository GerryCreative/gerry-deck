import json, urllib.request, base64, sys, pathlib, datetime
STATE=pathlib.Path.home()/"workspace/gerry-creative/phonebox-muse-deck/.inbox-processed.json"
def fetch(url):
    try:
        with urllib.request.urlopen(url+"?v="+str(int(datetime.datetime.now().timestamp())),timeout=15) as r:
            return json.load(r)
    except Exception:
        return {}
inbox=fetch("https://raw.githubusercontent.com/GerryCreative/phonebox-muse/main/inbox.json")
config=fetch("https://raw.githubusercontent.com/GerryCreative/phonebox-muse/main/config.json")
msgs=[]
for src in [inbox.get("messages",[]), config.get("inbox",[])]:
    if isinstance(src,list): msgs.extend(src)
processed=set(json.loads(STATE.read_text())) if STATE.exists() else set()
new=[]
for m in msgs:
    if not isinstance(m,dict): continue
    mid=m.get("id") or (m.get("createdAt","")+m.get("text",""))
    if mid in processed or m.get("processed"): continue
    new.append(m); processed.add(mid)
STATE.write_text(json.dumps(sorted(processed)[-500:]))
if new:
    # marcar procesados en inbox.json publicado, sin duplicar
    all_msgs=[]
    seen=set()
    for m in msgs:
        mid=m.get("id") if isinstance(m,dict) else None
        if mid and mid not in seen:
            seen.add(mid); mm=dict(m); mm["processed"]=mid in processed; all_msgs.append(mm)
    payload_data={"messages":all_msgs[-50:],"updatedAt":datetime.datetime.now(datetime.timezone.utc).isoformat()}
    sys.path.insert(0,str(pathlib.Path.home()/"workspace/custom-connectors/custom.github/bin"))
    from github import call
    st,cur=call("GET","/repos/GerryCreative/phonebox-muse/contents/inbox.json")
    payload={"message":"Inbox deck procesado","content":base64.b64encode(json.dumps(payload_data,ensure_ascii=False).encode()).decode()}
    if st==200: payload["sha"]=cur.get("sha")
    call("PUT","/repos/GerryCreative/phonebox-muse/contents/inbox.json",payload)
    for m in new:
        print("MENSAJE DEL DECK:",m.get("text") or m.get("raw"))
else:
    print("SIN_MENSAJES_NUEVOS")

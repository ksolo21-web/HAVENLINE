import base64, hashlib, json, os, sys, time
from urllib.request import Request, urlopen
from urllib.error import HTTPError
KEY=os.environ["MESHY_API_KEY"].strip()
H={"Authorization":"Bearer "+KEY}
def api(m,p,body=None):
    d=json.dumps(body).encode() if body is not None else None
    h=dict(H); 
    if d: h["Content-Type"]="application/json"
    try:
        with urlopen(Request("https://api.meshy.ai"+p,data=d,headers=h,method=m),timeout=300) as r: return r.status,json.loads(r.read())
    except HTTPError as e:
        try: b=json.loads(e.read())
        except Exception: b={}
        return e.code,b
st,b=api("GET","/openapi/v1/balance"); bal0=b.get("balance"); print("balance before",bal0)
glb=open("repair/coatA_fingers_separated.glb","rb").read()
uri="data:model/gltf-binary;base64,"+base64.b64encode(glb).decode()
print("data uri MB", round(len(uri)/1e6,1))
body={"model_url":uri,"animation_type":"biped","skeleton_template":"mixamo","include_fingers":True,"height_meters":1.901645004749298}
st,b=api("POST","/openapi/v1/rigging",body)
print("submit http",st, {k:v for k,v in b.items() if k!="result"} if st>=300 else "")
if st>=300: sys.exit(2)
rid=b["result"]; print("rig task", rid); open("meshy2/rig_task_id.txt","w").write(rid)
t0=time.time()
while time.time()-t0<50*60:
    st,t=api("GET","/openapi/v1/rigging/"+rid)
    s=t.get("status"); print(int(time.time()-t0),"s",s,t.get("progress"),flush=True)
    if s in ("SUCCEEDED","FAILED","CANCELED"): break
    time.sleep(20)
fd=os.open("meshy2/rig_task_private.json",os.O_WRONLY|os.O_CREAT|os.O_TRUNC,0o600); os.write(fd,json.dumps(t,indent=1).encode()); os.close(fd)
print("status",t.get("status"),"credits",t.get("consumed_credits"),"error",t.get("task_error"))
res=t.get("result") or {}
urls={"rigged.glb":res.get("rigged_character_glb_url"),"rigged.fbx":res.get("rigged_character_fbx_url")}
for k,u in (res.get("basic_animations") or {}).items():
    if u and k.endswith("_glb_url"): urls[k.replace("_glb_url",".glb")]=u
for fn,u in urls.items():
    if not u: continue
    with urlopen(Request(u,headers={"User-Agent":"Mozilla/5.0"}),timeout=600) as r: d=r.read()
    open("meshy2/"+fn,"wb").write(d); print(fn,len(d),hashlib.sha256(d).hexdigest())
st,b=api("GET","/openapi/v1/balance"); print("balance after",b.get("balance"),"delta",(bal0 or 0)-(b.get("balance") or 0))

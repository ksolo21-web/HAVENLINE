import bpy,bmesh,math,random,sys
import numpy as np
random.seed(5)
OUT=sys.argv[sys.argv.index('--')+1]
bpy.ops.wm.read_factory_settings(use_empty=True)
# (top_z, hem_z, shoulder_r, hem_r, flaps, band, cone)
TIERS=[(5.09,3.60,0.0,0.80,6,0,True),(4.20,2.45,0.42,1.02,7,1,False),(3.15,1.20,0.56,1.20,8,2,False)]
NC=5; NR=6
TH=0.035
bm=bmesh.new(); uvl=bm.loops.layers.uv.new('UVMap')
def tri(vs,uvs,mat=0):
    try: f=bm.faces.new(vs)
    except ValueError: return
    f.material_index=mat
    for l,uv in zip(f.loops,uvs): l[uvl].uv=uv
def prof(s,cone):
    # radius fraction and z fraction along flap
    if cone:
        rf=s**0.85; zf=1-s
    else:
        rf=0.22+0.78*(s**0.75)
        zf=1-s
    return rf,zf
for (zt,zh,rs,rh,N,band,cone) in TIERS:
    h=zt-zh
    for i in range(N):
        thc=2*math.pi*(i+0.5)/N + random.uniform(-0.05,0.05)
        span=(2*math.pi/N)*1.30  # overlap neighbours
        ld=random.uniform(0.9,1.12); rr=random.uniform(0.97,1.03)
        # per-flap: alternate radial offset for overlap
        off=0.035*(1 if i%2==0 else -1)
        P=[[None]*NC for _ in range(NR)]
        nrm=[[None]*NC for _ in range(NR)]
        for k in range(NR):
            s=k/(NR-1)
            rf,zf=prof(s,cone)
            for c in range(NC):
                t=c/(NC-1)*2-1
                w=abs(t)
                # bottom edge: rounded leaf tip, lower at centre, small notch at very tip
                hemshape=(1-w)**0.7   # 1 at centre
                tipnotch=0.05*h*(1-min(w/0.25,1)) if not cone or True else 0
                droop=(0.20 if not cone else 0.14)*h*ld*(s**3.0)
                z=zt-h*s - droop*(1.0-0.40*w**2.2) 
                z+= 0.0
                # shoulder rows less affected
                # notch between flaps: sides of hem rise
                z+= droop*0.0
                # radial
                r=(rs+(rh-rs)*rf)*rr + off*(0.3+0.7*s)
                # flare out at tip
                r+= 0.06*(s**3)*(1-w)
                # curl: tip curls outward and down; sides cup up a little
                if s>0.6:
                    q=(s-0.6)/0.4
                    z-= 0.10*h*q*q*(1-w)
                    r+= 0.05*q*q
                # cup: edges rise near hem
                z+= 0.05*h*(s**2)*(w**1.6)
                # sides of flap pulled in slightly (rounded body)
                ang=thc+t*span/2*(1-0.10*s)
                P[k][c]=(r*math.cos(ang),r*math.sin(ang),z)
        # build surface with thickness: outer + inner
        V=[[bm.verts.new(P[k][c]) for c in range(NC)] for k in range(NR)]
        I=[[bm.verts.new((P[k][c][0]*(1-TH/max(math.hypot(P[k][c][0],P[k][c][1]),0.05)),P[k][c][1]*(1-TH/max(math.hypot(P[k][c][0],P[k][c][1]),0.05)),P[k][c][2]-TH)) for c in range(NC)] for k in range(NR)]
        def uv(k,c):
            u=(i+c/(NC-1))/N
            v=1.0-band*0.25-0.25*k/(NR-1)
            return (u,v)
        for k in range(NR-1):
            for c in range(NC-1):
                tri((V[k][c],V[k+1][c],V[k+1][c+1]),[uv(k,c),uv(k+1,c),uv(k+1,c+1)])
                tri((V[k][c],V[k+1][c+1],V[k][c+1]),[uv(k,c),uv(k+1,c+1),uv(k,c+1)])
                tri((I[k][c],I[k+1][c+1],I[k+1][c]),[uv(k,c),uv(k+1,c+1),uv(k+1,c)])
                tri((I[k][c],I[k][c+1],I[k+1][c+1]),[uv(k,c),uv(k,c+1),uv(k+1,c+1)])
        # rim along bottom and sides
        for c in range(NC-1):
            k=NR-1
            tri((V[k][c],I[k][c],I[k][c+1]),[uv(k,c)]*3); tri((V[k][c],I[k][c+1],V[k][c+1]),[uv(k,c)]*3)
        for k in range(NR-1):
            for c in (0,NC-1):
                tri((V[k][c],V[k+1][c],I[k+1][c]),[uv(k,c)]*3); tri((V[k][c],I[k+1][c],I[k][c]),[uv(k,c)]*3)
        if not cone:
            for c in range(NC-1):
                tri((V[0][c],I[0][c+1],I[0][c]),[uv(0,c)]*3); tri((V[0][c],V[0][c+1],I[0][c+1]),[uv(0,c)]*3)
# trunk
nT=8; zs=[(0.0,0.30),(0.6,0.25),(1.6,0.2)]
ring=[[bm.verts.new((r*math.cos(2*math.pi*j/nT),r*math.sin(2*math.pi*j/nT),z)) for j in range(nT)] for z,r in zs]
for s in range(2):
    for j in range(nT):
        j2=(j+1)%nT; u0=j/nT;u1=(j+1)/nT
        a,b,c,d=ring[s][j],ring[s][j2],ring[s+1][j2],ring[s+1][j]
        tri((a,b,c),[(u0,.08),(u1,.08),(u1,.16)],1); tri((a,c,d),[(u0,.08),(u1,.16),(u0,.16)],1)
bmesh.ops.remove_doubles(bm,verts=bm.verts,dist=0.0005)
bmesh.ops.recalc_face_normals(bm,faces=bm.faces)
me=bpy.data.meshes.new('pale_pine'); bm.to_mesh(me); bm.free()
ob=bpy.data.objects.new('forester_work_pine_pale',me); bpy.context.scene.collection.objects.link(ob)
bpy.context.view_layer.objects.active=ob; ob.select_set(True)
W=512
img=bpy.data.images.new('pine_pale_albedo_512',W,W)
yy,xx=np.mgrid[0:W,0:W]; v=yy/(W-1); u=xx/(W-1)
px=np.zeros((W,W,4),np.float32); px[...,3]=1
tops=[(0.74,0.90,1.0),(0.62,0.83,1.0),(0.52,0.76,1.0)]
rng=np.random.default_rng(3)
Ns=[6,7,8]
for b in range(3):
    v1=1-b*0.25; v0=v1-0.25
    m=(v<=v1)&(v>v0)
    s=((v1-v)/0.25).clip(0,1)[...,None]
    top=np.array(tops[b]); bot=top*np.array([0.88,0.93,1.0])
    col=top*(1-s)+bot*s
    N=Ns[b]
    pid=np.minimum(np.floor(u*N),N-1).astype(int); rr=np.random.default_rng(100+b).uniform(0.96,1.04,N)
    col=col*rr[pid][...,None]
    col=col*(1+0.02*rng.standard_normal((W,W,1)))
    if b>0:
        ao=np.clip(s/0.16,0,1)*0.26+0.74; col=col*ao
    fu=(u*N)%1.0; se=np.clip(np.minimum(fu,1-fu)/0.12,0,1)[...,None]
    hemw=np.clip((s-0.45)/0.4,0,1)
    col=col*(1-(1-se)*0.14*hemw)
    edge=np.clip((s-0.9)/0.1,0,1); col=col*(1-0.10*edge)
    px[m,:3]=col[m]
m=v<=0.2
px[m,:3]=(np.array([0.24,0.13,0.09])*(1+0.08*np.sin(u*60))[...,None])[m]
img.pixels=np.clip(px,0,1).flatten().tolist(); img.pack()
mat=bpy.data.materials.new('pale_pine'); mat.use_nodes=True
nt=mat.node_tree; bs=nt.nodes['Principled BSDF']
tx=nt.nodes.new('ShaderNodeTexImage'); tx.image=img
nt.links.new(tx.outputs['Color'],bs.inputs['Base Color'])
bs.inputs['Roughness'].default_value=0.92; bs.inputs['Metallic'].default_value=0.0
try: bs.inputs['Specular IOR Level'].default_value=0.15
except: pass
mat.use_backface_culling=False
ob.data.materials.append(mat); ob.data.materials.append(mat)
bpy.ops.object.shade_smooth()
me.calc_loop_triangles()
print('TRIS',len(me.loop_triangles),'DIMS',tuple(round(x,2) for x in ob.dimensions))
bpy.ops.export_scene.gltf(filepath=OUT,export_format='GLB',export_image_format='JPEG',export_jpeg_quality=92,export_yup=True,export_apply=True)

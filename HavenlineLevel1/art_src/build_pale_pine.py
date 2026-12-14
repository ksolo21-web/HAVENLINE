import bpy,bmesh,math,random,sys
import numpy as np
from mathutils import Vector
random.seed(7)
OUT=sys.argv[sys.argv.index('--')+1]
bpy.ops.wm.read_factory_settings(use_empty=True)
# (top_z, hem_base_z, R, lobes, band, is_cone)
TIERS=[(5.09,3.60,0.72,6,0,True),(3.80,2.45,0.96,7,1,False),(2.70,1.25,1.08,8,2,False)]
NCL=5; NR=5
TS=[0.0,0.25,0.40,0.60,0.75]
CONE=[(0,1),(0.18,0.80),(0.40,0.58),(0.66,0.36),(0.90,0.16),(1.06,0.0)]
DOME=[(0.38,1.0),(0.58,0.84),(0.78,0.60),(0.92,0.38),(1.02,0.18),(1.16,0.0)]
WT=[0,0,0.04,0.20,0.55,1.0]
bm=bmesh.new(); uvl=bm.loops.layers.uv.new('UVMap')
def tri(vs,uvs,mat=0):
    try: f=bm.faces.new(vs)
    except ValueError: return
    f.material_index=mat
    for l,uv in zip(f.loops,uvs): l[uvl].uv=uv
for (zt,zh,R,N,band,cone) in TIERS:
    h=zt-zh; M=N*NCL; prof=CONE if cone else DOME
    rot=random.uniform(0,6.28)
    lobe_d=[random.uniform(0.85,1.2) for _ in range(N)]
    lobe_r=[random.uniform(0.96,1.05) for _ in range(N)]
    grid=[]
    for k in range(NR+1):
        rf,zf=prof[k]; row=[]
        for j in range(M):
            L=j//NCL; t=TS[j%NCL]
            # pointed flap: tip at t=0.5 (down), sharp V notch at the lobe boundary t=0
            d=abs(t-0.5)*2.0
            lob=(1.0-d)**1.5
            if d<0.21: lob=0.90  # rounded tip
            notch=(0.46 if not cone else 0.32)*h*lobe_d[L]*(1-lob)
            jag=random.uniform(-0.035,0.035)*h if k==NR else 0
            z=zh+zf*h+WT[k]*(notch+jag)
            r=R*rf*(1+WT[k]*(0.06*(lob-0.4)+0.05*(lobe_r[L]-1)))
            if d<0.21 and k==NR: r*=1.03; z-=0.035*h
            if cone and k==0: r=0
            a=rot+2*math.pi*j/M
            row.append(bm.verts.new((r*math.cos(a),r*math.sin(a),z)))
        grid.append(row)
    for k in range(NR):
        for j in range(M):
            j2=(j+1)%M
            u0=j/M; u1=(j+1)/M
            v0=1.0-band*0.25-0.25*k/NR; v1=1.0-band*0.25-0.25*(k+1)/NR
            a,b,d,e=grid[k][j],grid[k][j2],grid[k+1][j],grid[k+1][j2]
            if cone and k==0:
                tri((a,d,e),[(u0,v0),(u0,v1),(u1,v1)])
            else:
                tri((a,d,e),[(u0,v0),(u0,v1),(u1,v1)]); tri((a,e,b),[(u0,v0),(u1,v1),(u1,v0)])
nT=8; zs=[(0.0,0.30),(0.6,0.25),(1.6,0.2)]
ring=[[bm.verts.new((r*math.cos(2*math.pi*j/nT),r*math.sin(2*math.pi*j/nT),z)) for j in range(nT)] for z,r in zs]
for s in range(2):
    for j in range(nT):
        j2=(j+1)%nT; u0=j/nT;u1=(j+1)/nT
        a,b,c,d=ring[s][j],ring[s][j2],ring[s+1][j2],ring[s+1][j]
        tri((a,b,c),[(u0,.08),(u1,.08),(u1,.16)],1); tri((a,c,d),[(u0,.08),(u1,.16),(u0,.16)],1)
bmesh.ops.recalc_face_normals(bm,faces=bm.faces)
me=bpy.data.meshes.new('pale_pine'); bm.to_mesh(me); bm.free()
ob=bpy.data.objects.new('forester_work_pine_pale',me); bpy.context.scene.collection.objects.link(ob)
bpy.context.view_layer.objects.active=ob; ob.select_set(True)
sol=ob.modifiers.new('sol','SOLIDIFY'); sol.thickness=0.05; sol.offset=-1
bpy.ops.object.modifier_apply(modifier='sol')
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
    top=np.array(tops[b]); bot=top*np.array([0.88,0.93,1.0])*1.0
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
tr=np.array([0.24,0.13,0.09])*(1+0.08*np.sin(u*60))[...,None]
px[m,:3]=tr[m]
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
dep=bpy.context.evaluated_depsgraph_get(); ev=ob.evaluated_get(dep); m2=ev.to_mesh(); m2.calc_loop_triangles()
print('TRIS',len(m2.loop_triangles),'DIMS',tuple(round(x,2) for x in ob.dimensions))
bpy.ops.export_scene.gltf(filepath=OUT,export_format='GLB',export_image_format='JPEG',export_jpeg_quality=92,export_yup=True,export_apply=True)

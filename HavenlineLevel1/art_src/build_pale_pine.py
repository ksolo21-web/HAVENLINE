import bpy,bmesh,math,random,sys
import numpy as np
from mathutils import Vector
random.seed(11)
OUT=sys.argv[sys.argv.index('--')+1]
bpy.ops.wm.read_factory_settings(use_empty=True)
H=5.09
# tiers: (base_z, apex_z, R, petals, band)  band 0 top ... 2 bottom
TIERS=[(2.80,5.09,0.88,10,0),(1.65,3.65,1.34,13,1),(0.55,2.40,1.78,15,2)]
bm=bmesh.new()
uvl=bm.loops.layers.uv.new('UVMap')
def addv(p): return bm.verts.new(p)
def tri(a,b,c,uvs,mat=0):
    try: f=bm.faces.new((a,b,c))
    except ValueError: return
    f.material_index=mat
    for l,uv in zip(f.loops,uvs): l[uvl].uv=uv
    return f
NR=4; NC=3
def uvc(band,i,c,k,N):
    u=(i+c/NC)/N
    v0=1.0-band*0.25; v=v0-0.25*(k/NR)
    return (u,v)
def P(a,r,z): return Vector((r*math.cos(a),r*math.sin(a),z))
rows=[(0.0,1.0),(0.30,0.66),(0.58,0.38),(0.82,0.17),(1.0,0.0)]
GAP=[0,0,0.012,0.05,0.10]
for (zb,za,R,N,band) in TIERS:
    h=za-zb
    dth=2*math.pi/N
    rot=random.uniform(0,dth)
    petal=[]
    for i in range(N):
        th0=rot+i*dth
        jr=random.uniform(0.92,1.06)
        zc=random.uniform(-0.10,0.10); slope=random.uniform(-0.14,0.14)
        grid={}
        for k in range(1,NR+1):
            rf,hf=rows[k]
            for c in range(NC+1):
                gap=GAP[k]*dth
                ang=th0+gap+c*(dth-2*gap)/NC if k>1 else th0+c*dth/NC
                r=R*rf*(jr if k>1 else 1)
                z=zb+h*hf
                if k==NR:
                    t=(c/NC-0.5)
                    z+=zc+slope*t*2 + 0.04*math.sin(c*2.1+i)
                    r*=1.0+0.03*math.cos(math.pi*t)
                elif k==NR-1:
                    z+=0.5*(zc+slope*(c/NC-0.5)*2)
                grid[(k,c)]=(ang,r,z)
        petal.append(grid)
    row1=[[addv(P(*petal[i][(1,c)])) for c in range(NC)] for i in range(N)]
    av=addv(Vector((0,0,za)))
    for i in range(N):
        g=petal[i]; ni=(i+1)%N
        r1=row1[i]+[row1[ni][0]]
        for c in range(NC):
            tri(av,r1[c],r1[c+1],[uvc(band,i,(c+c+1)/2,0,N),uvc(band,i,c,1,N),uvc(band,i,c+1,1,N)])
        rowv={1:r1}
        for k in range(2,NR+1):
            rowv[k]=[addv(P(*g[(k,c)])) for c in range(NC+1)]
        for k in range(1,NR):
            for c in range(NC):
                a=rowv[k][c];b=rowv[k][c+1];d=rowv[k+1][c];e=rowv[k+1][c+1]
                ua=uvc(band,i,c,k,N);ub=uvc(band,i,c+1,k,N);ud=uvc(band,i,c,k+1,N);ue=uvc(band,i,c+1,k+1,N)
                tri(a,d,e,[ua,ud,ue]); tri(a,e,b,[ua,ue,ub])
# trunk: tapered 8-gon
nT=8; zs=[(0.0,0.30),(0.5,0.26),(1.6,0.2)]
ring=[]
for z,r in zs:
    ring.append([addv((r*math.cos(2*math.pi*j/nT),r*math.sin(2*math.pi*j/nT),z)) for j in range(nT)])
for s in range(len(zs)-1):
    for j in range(nT):
        j2=(j+1)%nT
        u0=j/nT;u1=(j+1)/nT; va=0.08;vb=0.16
        a,b,c,d=ring[s][j],ring[s][j2],ring[s+1][j2],ring[s+1][j]
        tri(a,b,c,[(u0,va),(u1,va),(u1,vb)],1); tri(a,c,d,[(u0,va),(u1,vb),(u0,vb)],1)
bmesh.ops.recalc_face_normals(bm,faces=bm.faces)
me=bpy.data.meshes.new('pale_pine'); bm.to_mesh(me); bm.free()
ob=bpy.data.objects.new('forester_work_pine_pale',me); bpy.context.scene.collection.objects.link(ob)
bpy.context.view_layer.objects.active=ob; ob.select_set(True)
# outward-facing check: crown normals should point out/up
sol=ob.modifiers.new('sol','SOLIDIFY'); sol.thickness=0.05; sol.offset=-1
bpy.ops.object.modifier_apply(modifier='sol')
for p in me.polygons: p.use_smooth=True
# textures
W=512
img=bpy.data.images.new('pine_pale_albedo_512',W,W)
yy,xx=np.mgrid[0:W,0:W]; v=yy/(W-1); u=xx/(W-1)
px=np.zeros((W,W,4),np.float32); px[...,3]=1
tops=[(0.60,0.80,0.99),(0.48,0.70,0.96),(0.36,0.58,0.92)]  # band top colors
rng=np.random.default_rng(3)
for b in range(3):
    v1=1-b*0.25; v0=v1-0.25
    m=(v<=v1)&(v>v0)
    t=((v1-v)/0.25).clip(0,1)[...,None]
    top=np.array(tops[b]); bot=top*np.array([0.78,0.84,0.96])
    col=top*(1-t)+bot*t
    # petal variation
    N=[10,13,15][b]
    pid=np.minimum(np.floor(u*N),N-1); rr=np.random.default_rng(100+b).uniform(0.94,1.05,N)
    col=col*rr[pid.astype(int)][...,None]
    # slight painterly noise
    col=col*(1+0.03*rng.standard_normal((W,W,1)))
    # darker edge near bottom + slit edges
    edge=np.clip((t[...,0]-0.88)/0.12,0,1)[...,None]
    col=col*(1-0.18*edge)
    fu=(u*N)%1.0; se=np.clip(np.minimum(fu,1-fu)/0.06,0,1)[...,None]
    col=col*(0.88+0.12*se)
    px[m,:3]=col[m]
m=v<=0.2
tr=np.array([0.24,0.13,0.09])*(1+0.08*np.sin(u*60))[...,None]
px[m,:3]=tr[m]
px=np.clip(px,0,1)
img.pixels=px.flatten().tolist(); img.pack()
mat=bpy.data.materials.new('pale_pine'); mat.use_nodes=True
nt=mat.node_tree; bs=nt.nodes['Principled BSDF']
tx=nt.nodes.new('ShaderNodeTexImage'); tx.image=img
nt.links.new(tx.outputs['Color'],bs.inputs['Base Color'])
bs.inputs['Roughness'].default_value=0.9; bs.inputs['Metallic'].default_value=0.0
try: bs.inputs['Specular IOR Level'].default_value=0.2
except: pass
mat.use_backface_culling=False
ob.data.materials.append(mat)
ob.data.materials.append(mat)
me.update()
bpy.ops.object.shade_smooth()
dep=bpy.context.evaluated_depsgraph_get(); ev=ob.evaluated_get(dep); m2=ev.to_mesh(); m2.calc_loop_triangles()
print('TRIS',len(m2.loop_triangles),'DIMS',tuple(ob.dimensions),'verts',len(me.vertices))
bpy.ops.export_scene.gltf(filepath=OUT,export_format='GLB',export_image_format='JPEG',export_jpeg_quality=92,export_yup=True,export_apply=True)

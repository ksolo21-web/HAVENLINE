# Run: blender -b -P build_pad_pieces.py -- <src_dir> <out_dir> <render_dir> [piece ...]
# Builds L2-L5 pad pieces from existing Level1 kit unit meshes (game scale), decimates to the tri target,
# exports one GLB per piece and renders one game-camera frame (ortho 13, offset 7,11,11) with a 1.90 m scale figure.
import bpy, sys, math, json, hashlib, random, os
from mathutils import Vector, Euler
argv=sys.argv[sys.argv.index('--')+1:]
SRC,OUT,REN=argv[:3]; ONLY=argv[3:]
random.seed(1202)
SPECS={
 'log_stack_storehouse':dict(unit='field/wood.glb',target_w=0.53,grid=(3,2,3),pitch=(0.53,0.417,0.35),tris=1900),
 'stone_pile_quarry_path':dict(unit='field/stone.glb',target_w=0.40,grid=(3,3,3),pitch=(0.40,0.313,0.259),tris=1400,pyramid=True),
}
def clear():
    bpy.ops.wm.read_factory_settings(use_empty=True)
def import_unit(path):
    before=set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    new=[o for o in bpy.data.objects if o not in before]
    return new
def meshes(objs): return [o for o in objs if o.type=='MESH']
def tris(o):
    o.data.calc_loop_triangles(); return len(o.data.loop_triangles)
def bbox(o):
    cs=[o.matrix_world@Vector(c) for c in o.bound_box]
    return Vector((min(c.x for c in cs),min(c.y for c in cs),min(c.z for c in cs))),Vector((max(c.x for c in cs),max(c.y for c in cs),max(c.z for c in cs)))
def build(name,spec):
    clear()
    objs=import_unit(os.path.join(SRC,spec['unit']))
    ms=meshes(objs)
    # flatten to one mesh object in world space
    for o in ms: o.select_set(True)
    bpy.context.view_layer.objects.active=ms[0]
    if len(ms)>1: bpy.ops.object.join()
    u=bpy.context.view_layer.objects.active
    bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
    lo,hi=bbox(u); s=spec['target_w']/(hi.x-lo.x)       # uniform scale only
    u.scale=(s,s,s); bpy.ops.object.transform_apply(scale=True)
    lo,hi=bbox(u)
    # recentre xy on origin, base on z=0
    u.location=(-(lo.x+hi.x)/2,-(lo.y+hi.y)/2,-lo.z); bpy.ops.object.transform_apply(location=True)
    nx,ny_,nz=spec['grid']; px,py,pz=spec['pitch']   # blender: x=W, y=-Godot z (depth), z=up
    raw=tris(u)
    print('UNITDIM',name,[round(x,3) for x in (hi-lo)],'scale',round(s,4),'raw_tris',raw)
    n_units=0; cells=[]
    if spec.get('pyramid'):
        cells=[(i,j,0) for i in range(3) for j in range(3)]+[(i+0.5,j+0.5,1) for i in range(2) for j in range(2)]+[(1,1,2)]
    else:
        for k in range(nz):
            for j in range(ny_):
                for i in range(nx): cells.append((i,j,k))
    per=max(24,int(spec['tris']/len(cells)))
    # decimate the single unit variants once per cell-rotation (4 variants for variety)
    variants=[]
    for v in range(3):
        d=u.copy(); d.data=u.data.copy(); bpy.context.collection.objects.link(d)
        bpy.context.view_layer.objects.active=d
        m=d.modifiers.new('dec','DECIMATE'); m.ratio=min(1.0,per/raw)
        bpy.ops.object.modifier_apply(modifier='dec')
        # decimation can overshoot the unit bbox: refit uniformly so no unit exceeds its catalog extent
        vlo,vhi=bbox(d); fit=min(px/(vhi.x-vlo.x),py/(vhi.y-vlo.y),pz/(vhi.z-vlo.z),1.0)
        d.location=(-(vlo.x+vhi.x)/2,-(vlo.y+vhi.y)/2,-vlo.z); bpy.ops.object.transform_apply(location=True)
        d.scale=(fit,fit,fit); bpy.ops.object.transform_apply(scale=True)
        variants.append(d)
    placed=[]
    for (i,j,k) in cells:
        v=random.choice(variants); c=v.copy(); c.data=v.data; bpy.context.collection.objects.link(c)
        ox=(i-(nx-1)/2)*px+random.uniform(-0.004,0.004)
        oy=(j-(ny_-1)/2)*py+random.uniform(-0.004,0.004)
        c.location=(ox,oy,k*pz*(1.0 if not spec.get('pyramid') else 0.85))
        c.rotation_euler=Euler((0,0,0 if not spec.get('pyramid') else random.choice([0,0.9,1.9,2.6,4.1])))
        placed.append(c)
    for o in [u]+variants: bpy.data.objects.remove(o,do_unlink=True)
    bpy.ops.object.select_all(action='DESELECT')
    for o in placed: o.select_set(True)
    bpy.context.view_layer.objects.active=placed[0]
    bpy.ops.object.join(); p=bpy.context.view_layer.objects.active; p.name=name
    bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
    # re-centre on footprint centre, base at 0
    lo,hi=bbox(p); p.location=(-(lo.x+hi.x)/2,-(lo.y+hi.y)/2,-lo.z); bpy.ops.object.transform_apply(location=True)
    lo,hi=bbox(p)
    path=os.path.join(OUT,name+'.glb')
    bpy.ops.object.select_all(action='DESELECT'); p.select_set(True)
    bpy.ops.export_scene.gltf(filepath=path,export_format='GLB',use_selection=True,export_yup=True,export_image_format='AUTO')
    info=dict(piece=name,glb=path,sha256=hashlib.sha256(open(path,'rb').read()).hexdigest(),bytes=os.path.getsize(path),
      tris=tris(p),units=len(cells),W=round(hi.x-lo.x,3),D=round(hi.y-lo.y,3),H=round(hi.z-lo.z,3),materials=[m.name for m in p.data.materials])
    return p,info
def render(p,name):
    sc=bpy.context.scene
    # ground
    bpy.ops.mesh.primitive_plane_add(size=60,location=(0,0,0)); g=bpy.context.object
    gm=bpy.data.materials.new('snow'); gm.use_nodes=True; gm.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value=(0.68,0.78,0.85,1); gm.node_tree.nodes['Principled BSDF'].inputs['Roughness'].default_value=0.9
    g.data.materials.append(gm)
    # 1.90 m scale figure: capsule 0.62 dia x 1.90, beside the piece
    bpy.ops.mesh.primitive_cylinder_add(radius=0.31,depth=1.90-0.62,location=(spec_w(p)/2+0.9,0,0.31+(1.90-0.62)/2)); f=bpy.context.object
    bpy.ops.mesh.primitive_uv_sphere_add(radius=0.31,location=(f.location.x,0,0.31)); s1=bpy.context.object
    bpy.ops.mesh.primitive_uv_sphere_add(radius=0.31,location=(f.location.x,0,1.90-0.31)); s2=bpy.context.object
    fm=bpy.data.materials.new('fig'); fm.use_nodes=True; fm.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value=(0.9,0.35,0.1,1)
    for o in (f,s1,s2): o.data.materials.append(fm)
    # sun = Godot DirectionalLight rotation (-48,-28,0)
    from mathutils import Matrix
    rx=Matrix.Rotation(math.radians(-48),3,'X'); ry=Matrix.Rotation(math.radians(-28),3,'Y')
    d=ry@rx@Vector((0,0,-1))                        # godot dir (x,y,z), y up
    dbl=Vector((d.x,-d.z,d.y))
    bpy.ops.object.light_add(type='SUN'); sun=bpy.context.object; sun.data.energy=3.5
    sun.rotation_euler=dbl.to_track_quat('-Z','Y').to_euler()
    sc.world=bpy.data.worlds.new('w'); sc.world.use_nodes=True; sc.world.node_tree.nodes['Background'].inputs['Color'].default_value=(0.75,0.85,0.95,1); sc.world.node_tree.nodes['Background'].inputs['Strength'].default_value=0.9
    # game camera: ortho 13 vertical, offset (7,11,11) godot -> blender (7,-11,11)
    tgt=Vector((0.4,0,0.6))
    bpy.ops.object.camera_add(location=tgt+Vector((7,-11,11))); cam=bpy.context.object
    cam.data.type='ORTHO'; cam.data.ortho_scale=13.0; cam.data.sensor_fit='VERTICAL'
    cam.rotation_euler=(tgt-cam.location).to_track_quat('-Z','Y').to_euler()
    sc.camera=cam; sc.render.engine='CYCLES'; sc.cycles.samples=48; sc.cycles.device='CPU'; sc.cycles.use_denoising=False
    sc.render.resolution_x=2520; sc.render.resolution_y=1080; sc.render.resolution_percentage=100
    sc.render.filepath=os.path.join(REN,name+'_gamecam_cover.png'); bpy.ops.render.render(write_still=True)
    return sc.render.filepath
def spec_w(p): lo,hi=bbox(p); return hi.x-lo.x
res=[]
for name,spec in SPECS.items():
    if ONLY and name not in ONLY: continue
    p,info=build(name,spec)
    if not os.environ.get('NORENDER'):
        info['render']=render(p,name)
        info['render_sha256']=hashlib.sha256(open(info['render'],'rb').read()).hexdigest()
    res.append(info); print('INFO',json.dumps(info))
json.dump(res,open(os.path.join(OUT,'build_report.json'),'w'),indent=1)

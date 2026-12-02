# Run: blender -b -P build_pad_pieces.py -- <src_dir> <out_dir> <render_dir> [piece ...]
# Builds L2-L5 pad pieces from existing Level1 kit meshes (game scale).
# Per-piece RNG seeds keep each piece reproducible even when only a subset is built.
import bpy, sys, math, json, hashlib, random, os, colorsys
from mathutils import Vector, Euler
import numpy as np
argv=sys.argv[sys.argv.index('--')+1:]
SRC,OUT,REN=argv[:3]; ONLY=argv[3:]
os.makedirs(OUT, exist_ok=True); os.makedirs(REN, exist_ok=True)

# Per-piece seeds. log/stone keep 1202-era values only if those builders are unchanged and run alone;
# this run does not rebuild them.
SEEDS={
 'log_stack_storehouse':1202,
 'stone_pile_quarry_path':2202,
 'plank_stack_saw':3302,
 'block_stack_drill':3303,
 'meat_drying_rack':3304,
 'hearth_firewood_ring':3305,
}
SPECS={
 'log_stack_storehouse':dict(kind='logs',unit='field/wood.glb',target_w=0.53,grid=(3,2,3),pitch=(0.53,0.417,0.35),tris=2000,py_override=0.34),
 'stone_pile_quarry_path':dict(kind='decimate',unit='field/stone.glb',target_w=0.40,grid=(3,3,3),pitch=(0.40,0.313,0.259),tris=1400,pyramid=True),
 'plank_stack_saw':dict(kind='plankbox',unit='shore_workshops/finished_planks.glb',target_w=0.48,grid=(3,6,4),pitch=(0.48,0.164,0.177),tris=1200,cross=True,jitter=True),
 'block_stack_drill':dict(kind='blockbond',unit='shore_workshops/dressed_block.glb',target_w=0.39,grid=(3,3,4),pitch=(0.408,0.286,0.207),tris=2000),
 'meat_drying_rack':dict(kind='drying',unit='station_kit/fishing_rack.glb',meat='field/meat.glb',target_w=2.45,tris=2000),
 'hearth_firewood_ring':dict(kind='arc',unit='field/wood.glb',target_w=0.53,tris=2400),
}

def clear():
    bpy.ops.wm.read_factory_settings(use_empty=True)
def import_unit(path):
    before=set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    return [o for o in bpy.data.objects if o not in before]
def meshes(objs): return [o for o in objs if o.type=='MESH']
def tris(o):
    o.data.calc_loop_triangles(); return len(o.data.loop_triangles)
def bbox(o):
    cs=[o.matrix_world@Vector(c) for c in o.bound_box]
    return Vector((min(c.x for c in cs),min(c.y for c in cs),min(c.z for c in cs))),Vector((max(c.x for c in cs),max(c.y for c in cs),max(c.z for c in cs)))
def join_named(objs, name):
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        if o and o.name in bpy.data.objects: o.select_set(True)
    bpy.context.view_layer.objects.active=objs[0]
    if len(objs)>1: bpy.ops.object.join()
    p=bpy.context.view_layer.objects.active; p.name=name
    bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
    lo,hi=bbox(p); p.location=(-(lo.x+hi.x)/2,-(lo.y+hi.y)/2,-lo.z); bpy.ops.object.transform_apply(location=True)
    return p
def flatten_import(path):
    objs=import_unit(path); ms=meshes(objs)
    for o in ms: o.select_set(True)
    bpy.context.view_layer.objects.active=ms[0]
    if len(ms)>1: bpy.ops.object.join()
    u=bpy.context.view_layer.objects.active
    bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
    return u
def ground_scale(u, target_w):
    lo,hi=bbox(u); s=target_w/(hi.x-lo.x)
    u.scale=(s,s,s); bpy.ops.object.transform_apply(scale=True)
    lo,hi=bbox(u); u.location=(-(lo.x+hi.x)/2,-(lo.y+hi.y)/2,-lo.z); bpy.ops.object.transform_apply(location=True)
    return s

# --- log bundle (clean 9-sided caps, kit atlas) ---
LOGS=[((0.28,0.29),0.305,-0.94,0.97),((0.80,-0.01),0.305,-0.91,0.84),((0.31,-0.29),0.305,-0.88,0.93)]
BARK=[(0.03,0.40,0.27,0.36),(0.05,0.42,0.40,0.47),(0.07,0.42,0.72,0.79)]
CAPS=[(0.855,0.855),(0.905,0.495),(0.865,0.07),(0.865,0.375),(0.855,0.255),(0.855,0.745)]
def make_log_bundle(sc, mat, sides=9):
    import bmesh
    me=bpy.data.meshes.new('bundle'); bm=bmesh.new(); uvl=bm.loops.layers.uv.new('UVMap')
    for n,((gy,gz),r,x0,x1) in enumerate(LOGS):
        cy,cz=gz*-1*sc,gy*sc
        r=r*sc; xa,xb=x0*sc,x1*sc
        rot=random.uniform(0,6.28/sides); ru=BARK[n]
        ring=lambda x:[ (x,cy+r*random.uniform(0.97,1.0)*math.cos(rot+2*math.pi*k/sides),cz+r*random.uniform(0.97,1.0)*math.sin(rot+2*math.pi*k/sides)) for k in range(sides)]
        ra,rb=ring(xa),ring(xb)
        va=[bm.verts.new(p) for p in ra]; vb=[bm.verts.new(p) for p in rb]
        for k in range(sides):
            k2=(k+1)%sides
            f=bm.faces.new((va[k],va[k2],vb[k2],vb[k]))
            u0,u1,v0,v1=ru
            for l,(uu,vv) in zip(f.loops,[(u0,v0),(u0,v1),(u1,v1),(u1,v0)]): l[uvl].uv=(uu,1-vv)
        for cap,vs,cc in ((0,va,CAPS[n*2]),(1,vb,CAPS[n*2+1])):
            f=bm.faces.new(vs if cap==0 else vs[::-1])
            for l,k in zip(f.loops,range(sides)):
                ang=2*math.pi*k/sides*(1 if cap==0 else -1)
                l[uvl].uv=(cc[0]+0.036*math.cos(ang),1-(cc[1]+0.036*math.sin(ang)))
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:]); bmesh.ops.triangulate(bm,faces=bm.faces[:])
    bm.to_mesh(me); bm.free(); me.materials.append(mat)
    o=bpy.data.objects.new('bundle',me); bpy.context.collection.objects.link(o)
    return o

def make_plank_box(mat,tile,L=0.48,Wd=0.164,Hh=0.177):
    import bmesh
    me=bpy.data.meshes.new('plank'); bm=bmesh.new(); uvl=bm.loops.layers.uv.new('UVMap')
    x,y,z=L/2,Wd/2,Hh/2
    V=[bm.verts.new((sx*x,sy*y,sz*z+z)) for sx in(-1,1) for sy in(-1,1) for sz in(-1,1)]
    g=lambda sx,sy,sz:V[((sx>0)*4)+((sy>0)*2)+(sz>0)]
    u0=0.1*tile+0.012; u1=0.1*tile+0.088
    faces=[ ((1,-1,-1),(1,1,-1),(1,1,1),(1,-1,1),'end'), ((-1,1,-1),(-1,-1,-1),(-1,-1,1),(-1,1,1),'end'),
            ((-1,-1,1),(1,-1,1),(1,1,1),(-1,1,1),'long'), ((-1,1,-1),(1,1,-1),(1,-1,-1),(-1,-1,-1),'long'),
            ((-1,-1,-1),(1,-1,-1),(1,-1,1),(-1,-1,1),'long'), ((1,1,-1),(-1,1,-1),(-1,1,1),(1,1,1),'long')]
    for a,b,c,d,kind in faces:
        f=bm.faces.new([g(*a),g(*b),g(*c),g(*d)])
        if kind=='end': uv=[(0.205,0.95),(0.295,0.95),(0.295,0.05),(0.205,0.05)]
        else: uv=[(u0,0.08),(u0,0.92),(u1,0.92),(u1,0.08)]
        for l,(uu,vv) in zip(f.loops,uv): l[uvl].uv=(uu,1-vv)
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:]); bmesh.ops.triangulate(bm,faces=bm.faces[:])
    bm.to_mesh(me); bm.free(); me.materials.append(mat)
    o=bpy.data.objects.new('plank',me); bpy.context.collection.objects.link(o); return o

def make_mortar_box(mat, sx, sy, sz):
    """Thin dark-grey slab from WeatheredWorkshop tile 3 (u 0.31-0.39)."""
    import bmesh
    me=bpy.data.meshes.new('mortar'); bm=bmesh.new(); uvl=bm.loops.layers.uv.new('UVMap')
    x,y,z=sx/2,sy/2,sz/2
    V=[bm.verts.new((sx_*x,sy_*y,sz_*z+z)) for sx_ in(-1,1) for sy_ in(-1,1) for sz_ in(-1,1)]
    g=lambda a,b,c:V[((a>0)*4)+((b>0)*2)+(c>0)]
    u0,u1=0.31,0.39
    faces=[ ((1,-1,-1),(1,1,-1),(1,1,1),(1,-1,1)), ((-1,1,-1),(-1,-1,-1),(-1,-1,1),(-1,1,1)),
            ((-1,-1,1),(1,-1,1),(1,1,1),(-1,1,1)), ((-1,1,-1),(1,1,-1),(1,-1,-1),(-1,-1,-1)),
            ((-1,-1,-1),(1,-1,-1),(1,-1,1),(-1,-1,1)), ((1,1,-1),(-1,1,-1),(-1,1,1),(1,1,1))]
    for a,b,c,d in faces:
        f=bm.faces.new([g(*a),g(*b),g(*c),g(*d)])
        for l,(uu,vv) in zip(f.loops,[(u0,0.1),(u0,0.9),(u1,0.9),(u1,0.1)]): l[uvl].uv=(uu,1-vv)
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:]); bmesh.ops.triangulate(bm,faces=bm.faces[:])
    bm.to_mesh(me); bm.free(); me.materials.append(mat)
    o=bpy.data.objects.new('mortar',me); bpy.context.collection.objects.link(o); return o

def decimate_to(obj, target):
    raw=tris(obj)
    if raw<=target: return obj
    bpy.context.view_layer.objects.active=obj
    bpy.ops.object.select_all(action='DESELECT'); obj.select_set(True)
    m=obj.modifiers.new('dec','DECIMATE'); m.decimate_type='COLLAPSE'; m.ratio=min(1.0,target/raw); m.use_collapse_triangulate=True
    bpy.ops.object.modifier_apply(modifier='dec')
    return obj

# --- drying rack: keep timber frame of fishing_rack, hang meat ---
def build_drying_rack(spec):
    u=flatten_import(os.path.join(SRC,spec['unit']))
    s=ground_scale(u, spec['target_w'])
    print('UNITDIM meat_drying_rack rack_scaled', [round(x,3) for x in (bbox(u)[1]-bbox(u)[0])], 'scale', round(s,4), 'raw', tris(u))
    tex_path=os.path.join(SRC,'station_kit/fishing_rack_tex.npy')
    if not os.path.exists(tex_path): tex_path='/tmp/fishing_rack_tex.npy'
    tex=np.load(tex_path); H,W=tex.shape[:2]
    import bmesh
    bm=bmesh.new(); bm.from_mesh(u.data); bm.faces.ensure_lookup_table()
    uv_lay=bm.loops.layers.uv.active
    drop=[]
    for f in bm.faces:
        uvs=[l[uv_lay].uv for l in f.loops]
        cu=sum(v.x for v in uvs)/len(uvs); cv=sum(v.y for v in uvs)/len(uvs)
        x=int(np.clip(cu,0,1)*(W-1)); y=int(np.clip(1-cv,0,1)*(H-1))
        r,g,b=[int(v) for v in tex[y,x]]
        h,sv,v=colorsys.rgb_to_hsv(r/255.0,g/255.0,b/255.0)
        is_wood=(10/360)<=h<=(38/360) and sv>=0.25 and 0.15<=v<=0.62
        if not is_wood: drop.append(f)
    bmesh.ops.delete(bm, geom=drop, context='FACES')
    loose=[v for v in bm.verts if not v.link_faces]
    bmesh.ops.delete(bm, geom=loose, context='VERTS')
    # keep largest connected face component (drop rod debris)
    bm.faces.ensure_lookup_table(); bm.verts.ensure_lookup_table()
    seen=set(); comps=[]
    for f in bm.faces:
        if f in seen: continue
        stack=[f]; comp=[]
        while stack:
            cur=stack.pop()
            if cur in seen: continue
            seen.add(cur); comp.append(cur)
            for e in cur.edges:
                for f2 in e.link_faces:
                    if f2 not in seen: stack.append(f2)
        comps.append(comp)
    comps.sort(key=len, reverse=True)
    keep=set()
    for c in comps[:5]:
        keep.update(c)
    drop=[f for f in bm.faces if f not in keep]
    print('FRAME comps', [len(c) for c in comps[:12]], 'keep_faces', len(keep), 'drop', len(drop))
    if drop: bmesh.ops.delete(bm, geom=drop, context='FACES')
    loose=[v for v in bm.verts if not v.link_faces]
    if loose: bmesh.ops.delete(bm, geom=loose, context='VERTS')
    bm.to_mesh(u.data); bm.free(); u.data.update()
    # drop leftover high flakes (rod-tip scraps)
    import bmesh as _bm
    bm2=_bm.new(); bm2.from_mesh(u.data); bm2.faces.ensure_lookup_table()
    high=[f for f in bm2.faces if (f.calc_center_median().z>1.05)]
    if high:
        _bm.ops.delete(bm2, geom=high, context='FACES')
        loose=[v for v in bm2.verts if not v.link_faces]
        if loose: _bm.ops.delete(bm2, geom=loose, context='VERTS')
        bm2.to_mesh(u.data); u.data.update()
        print('FRAME dropped high faces', len(high))
    bm2.free()
    lo,hi=bbox(u)
    print('FRAME bbox', [round(x,3) for x in (hi-lo)], 'z', round(lo.z,3), round(hi.z,3), 'y', round(lo.y,3), round(hi.y,3), 'tris', tris(u))
    # beam: verts in the upper third of the frame height but not the very top debris
    vs=np.array([u.matrix_world @ v.co for v in u.data.vertices])
    zmin,zmax=vs[:,2].min(), vs[:,2].max()
    band=vs[(vs[:,2] > zmin+0.55*(zmax-zmin)) & (vs[:,2] < zmin+0.92*(zmax-zmin))]
    if len(band)<8: band=vs[vs[:,2] > np.percentile(vs[:,2], 60)]
    beam_z=float(np.median(band[:,2])); beam_y=float(np.median(band[:,1]))
    beam_x0,beam_x1=float(np.percentile(band[:,0],8)), float(np.percentile(band[:,0],92))
    print('BEAM z', round(beam_z,3), 'y', round(beam_y,3), 'x', round(beam_x0,3), round(beam_x1,3))

    meat=flatten_import(os.path.join(SRC,spec['meat']))
    ground_scale(meat, 0.39)
    print('MEAT unit', [round(x,3) for x in (bbox(meat)[1]-bbox(meat)[0])], 'tris', tris(meat))
    decimate_to(meat, 120)
    print('MEAT lod', tris(meat))
    # hang long axis down: rotate +Y 90 so +X -> -Z, apply once on a unique mesh
    meat.rotation_euler=Euler((0, math.pi/2, 0))
    bpy.context.view_layer.objects.active=meat; bpy.ops.object.select_all(action='DESELECT'); meat.select_set(True)
    bpy.ops.object.transform_apply(rotation=True)
    meats=[]
    n_row=5
    for row, dy in enumerate((-0.07, 0.07)):
        for i in range(n_row):
            c=meat.copy(); c.data=meat.data.copy(); bpy.context.collection.objects.link(c)
            t=i/(n_row-1)
            x=beam_x0 + t*(beam_x1-beam_x0)
            if row==1: x += 0.04 if i%2==0 else -0.04
            c.rotation_euler=Euler((0, 0, random.uniform(-0.12,0.12)))
            bpy.context.view_layer.objects.active=c; bpy.ops.object.select_all(action='DESELECT'); c.select_set(True)
            bpy.ops.object.transform_apply(rotation=True)
            lo,hi=bbox(c)
            c.location=(x-(lo.x+hi.x)/2, beam_y+dy-(lo.y+hi.y)/2, (beam_z-0.06)-hi.z)
            meats.append(c)
    bpy.data.objects.remove(meat, do_unlink=True)
    placed=[u]+meats
    p=join_named(placed, 'meat_drying_rack')
    # do not recentre away from the frame footprint more than grounding
    return p, len(meats)

# --- firewood 270° arc, open to Godot +Z (= Blender -Y), NW cut back for storehouse ---
def build_firewood_arc(spec):
    # Import wood only for its material.
    u=flatten_import(os.path.join(SRC,spec['unit']))
    s=ground_scale(u, spec['target_w'])
    mat=u.data.materials[0]
    # Godot keep-out: remeshed storehouse centre (-3.05, -3.25), 5.0 x 4.5, yaw 180
    # world AABB x [-5.55,-0.55], z [-5.50,-1.00]; +0.15 m margin
    # Blender: X=Godot X, Y=-Godot Z  => keep-out x<=-0.40 and y>=+0.85
    KO_X_MAX=-0.40; KO_Y_MIN=0.85
    mid_r=1.32; inner_r=1.15
    # 12 lower + 8 upper in the 270° arc (phi 45..315, phi=0 along Godot +Z = Blender -Y)
    def phi_of(i,n): return math.radians(45 + 270*((i+0.5)/n))
    def pos(phi, r, z):
        return (r*math.sin(phi), -r*math.cos(phi), z)
    def hits_keepout(ox,oy,oz, rz, ext):
        # bundle approx 0.53 x 0.33 x 0.35; test 8 corners in blender xz/y
        hw,hd=0.27,0.18
        for dx,dy in ((-hw,-hd),(-hw,hd),(hw,-hd),(hw,hd)):
            ca,sa=math.cos(rz),math.sin(rz)
            x=ox+dx*ca-dy*sa; y=oy+dx*sa+dy*ca
            if x<=KO_X_MAX and y>=KO_Y_MIN: return True
        return False
    placed=[]
    def add_ring(n, r, z, skip_if_blocked=True):
        got=0
        for i in range(n):
            phi=phi_of(i,n)
            ox,oy,oz=pos(phi,r,z)
            rz=phi  # log long axis along tangent
            if skip_if_blocked and hits_keepout(ox,oy,oz,rz,None):
                # try pulling inward up to inner_r
                clear=False
                for r2 in (r-0.12, r-0.24, inner_r+0.10):
                    ox2,oy2,oz2=pos(phi,r2,z)
                    if not hits_keepout(ox2,oy2,oz2,rz,None):
                        ox,oy,oz=ox2,oy2,oz2; clear=True; break
                if not clear:
                    print('ARC skip phi', round(math.degrees(phi),1)); continue
            b=make_log_bundle(s, mat)
            vlo,vhi=bbox(b)
            b.location=(-(vlo.x+vhi.x)/2, -(vlo.y+vhi.y)/2, -vlo.z)
            bpy.context.view_layer.objects.active=b; bpy.ops.object.select_all(action='DESELECT'); b.select_set(True)
            bpy.ops.object.transform_apply(location=True)
            b.rotation_euler=Euler((0,0,rz))
            b.location=(ox+random.uniform(-0.02,0.02), oy+random.uniform(-0.02,0.02), oz)
            placed.append(b); got+=1
        return got
    n0=add_ring(12, mid_r, 0.0)
    n1=add_ring(8, mid_r-0.06, 0.33)
    print('ARC placed', n0, '+', n1, 'keepout x<=', KO_X_MAX, 'y>=', KO_Y_MIN)
    bpy.data.objects.remove(u, do_unlink=True)
    bpy.ops.object.select_all(action='DESELECT')
    for o in placed: o.select_set(True)
    bpy.context.view_layer.objects.active=placed[0]
    if len(placed)>1: bpy.ops.object.join()
    p=bpy.context.view_layer.objects.active; p.name='hearth_firewood_ring'
    bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
    # Ground only (z), keep X/Y so the hole stays on the hearth at the origin.
    lo,hi=bbox(p); p.location=(0,0,-lo.z); bpy.ops.object.transform_apply(location=True)
    lo,hi=bbox(p)
    print('ARC origin bbox min', [round(x,3) for x in lo], 'max', [round(x,3) for x in hi])
    return p, n0+n1

def build(name, spec):
    clear()
    random.seed(SEEDS[name])
    kind=spec['kind']
    if kind=='drying':
        p, n=build_drying_rack(spec)
        lo,hi=bbox(p)
        return p, dict(units=n, W=round(hi.x-lo.x,3), D=round(hi.y-lo.y,3), H=round(hi.z-lo.z,3), materials=[m.name for m in p.data.materials], tris=tris(p))
    if kind=='arc':
        p, n=build_firewood_arc(spec)
        lo,hi=bbox(p)
        return p, dict(units=n, W=round(hi.x-lo.x,3), D=round(hi.y-lo.y,3), H=round(hi.z-lo.z,3), materials=[m.name for m in p.data.materials], tris=tris(p))

    u=flatten_import(os.path.join(SRC,spec['unit']))
    s=ground_scale(u, spec['target_w'])
    lo,hi=bbox(u)
    nx,ny_,nz=spec['grid']; px,py,pz=spec['pitch']; py=spec.get('py_override',py)
    raw=tris(u)
    print('UNITDIM', name, [round(x,3) for x in (hi-lo)], 'scale', round(s,4), 'raw_tris', raw)
    kind=spec['kind']; place=[]
    if spec.get('pyramid'):
        for (i,j,k) in [(i,j,0) for i in range(3) for j in range(3)]+[(i+0.5,j+0.5,1) for i in range(2) for j in range(2)]+[(1,1,2)]:
            place.append(((i-(nx-1)/2)*px,(j-(ny_-1)/2)*py,k*pz*0.85,random.choice([0,0.9,1.9,2.6,4.1])))
    elif spec.get('cross'):
        for k in range(nz):
            if k%2==0:
                for i in range(3):
                    for j in range(6): place.append(((i-1)*px,(j-2.5)*py,k*pz,0.0,'along'))
            else:
                for i in range(9):
                    for j in range(2): place.append(((i-4)*0.16,(j-0.5)*px,k*pz,math.pi/2,'across'))
    elif kind=='blockbond':
        # running bond, 2 cm gaps already in pitch, odd courses shifted half a block
        for k in range(nz):
            off=(0.5*px) if (k%2) else 0.0
            for j in range(ny_):
                for i in range(nx):
                    place.append(((i-(nx-1)/2)*px+off, (j-(ny_-1)/2)*py, k*pz, random.uniform(-0.09,0.09)))
    else:
        for k in range(nz):
            for j in range(ny_):
                for i in range(nx): place.append(((i-(nx-1)/2)*px,(j-(ny_-1)/2)*py,k*pz,0.0))
    variants=[]
    if kind=='logs':
        mat=u.data.materials[0]
        for v in range(3):
            d=make_log_bundle(s,mat); vlo,vhi=bbox(d)
            d.location=(-(vlo.x+vhi.x)/2,-(vlo.y+vhi.y)/2,-vlo.z); bpy.context.view_layer.objects.active=d; d.select_set(True); bpy.ops.object.transform_apply(location=True); variants.append(d)
    elif kind=='decimate':
        per=max(24,int(spec['tris']/max(1,len(place))))
        for v in range(3):
            d=u.copy(); d.data=u.data.copy(); bpy.context.collection.objects.link(d)
            bpy.context.view_layer.objects.active=d
            m=d.modifiers.new('dec','DECIMATE'); m.ratio=min(1.0,per/raw)
            bpy.ops.object.modifier_apply(modifier='dec')
            vlo,vhi=bbox(d); fit=min(px/(vhi.x-vlo.x),py/(vhi.y-vlo.y),pz/(vhi.z-vlo.z),1.0)
            d.location=(-(vlo.x+vhi.x)/2,-(vlo.y+vhi.y)/2,-vlo.z); bpy.ops.object.transform_apply(location=True)
            d.scale=(fit,fit,fit); bpy.ops.object.transform_apply(scale=True); variants.append(d)
    elif kind=='plankbox':
        mat=u.data.materials[0]
        variants=[make_plank_box(mat,0),make_plank_box(mat,1)]
    else:
        d=u.copy(); d.data=u.data.copy(); bpy.context.collection.objects.link(d); variants.append(d)
    placed=[]
    for item in place:
        ox,oy,oz,rz=item[:4]
        v=random.choice(variants); c=v.copy(); c.data=v.data; bpy.context.collection.objects.link(c)
        jx,jy,jz=random.uniform(-0.003,0.003),random.uniform(-0.003,0.003),0.0
        if spec.get('jitter'):
            along=item[4] if len(item)>4 else 'along'
            if along=='along':
                jx=random.uniform(-0.014,0.016); jy=random.uniform(-0.005,0.005); jz=random.uniform(0,0.006)
                if random.random()<0.14: jx+=random.choice([-0.028,0.028])
            else:
                jx=random.uniform(-0.005,0.005); jy=random.uniform(-0.014,0.016); jz=random.uniform(0,0.006)
                if random.random()<0.14: jy+=random.choice([-0.028,0.028])
        c.location=(ox+jx,oy+jy,oz+jz); c.rotation_euler=Euler((0,0,rz))
        placed.append(c)
    # darker bed joints for the block stack (same WeatheredWorkshop material, tile 3)
    if kind=='blockbond':
        mat=u.data.materials[0]
        # one thin slab per course, sized to that course's footprint
        xs=[it[0] for it in place]; ys=[it[1] for it in place]
        for k in range(nz-1):
            mz= (k+1)*pz - 0.008
            mb=make_mortar_box(mat, (max(xs)-min(xs))+0.36, (max(ys)-min(ys))+0.24, 0.012)
            mb.location=( (max(xs)+min(xs))/2, (max(ys)+min(ys))/2, mz )
            placed.append(mb)
        # short head-joint slivers on even courses (visible vertical dark lines)
        for k in range(nz):
            off=(0.5*px) if (k%2) else 0.0
            for j in range(ny_):
                for i in range(nx-1):
                    hx=(i+0.5-(nx-1)/2)*px+off
                    hy=(j-(ny_-1)/2)*py
                    hz=k*pz+0.02
                    mb=make_mortar_box(mat, 0.014, 0.24, 0.175)
                    mb.location=(hx,hy,hz)
                    placed.append(mb)
    cells=place
    for o in [u]+variants:
        if o.name in bpy.data.objects: bpy.data.objects.remove(o,do_unlink=True)
    p=join_named(placed, name)
    lo,hi=bbox(p)
    return p, dict(units=len(cells), W=round(hi.x-lo.x,3), D=round(hi.y-lo.y,3), H=round(hi.z-lo.z,3), materials=[m.name for m in p.data.materials], tris=tris(p))

def export_glb(p, name):
    path=os.path.join(OUT,name+'.glb')
    bpy.ops.object.select_all(action='DESELECT'); p.select_set(True)
    bpy.ops.export_scene.gltf(filepath=path,export_format='GLB',use_selection=True,export_yup=True,export_image_format='AUTO')
    return path

def render(p,name):
    sc=bpy.context.scene
    bpy.ops.mesh.primitive_plane_add(size=60,location=(0,0,0)); g=bpy.context.object
    gm=bpy.data.materials.new('snow'); gm.use_nodes=True
    gm.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value=(0.68,0.78,0.85,1)
    gm.node_tree.nodes['Principled BSDF'].inputs['Roughness'].default_value=0.9
    g.data.materials.append(gm)
    lo,hi=bbox(p); halfw=(hi.x-lo.x)/2
    bpy.ops.mesh.primitive_cylinder_add(radius=0.31,depth=1.90-0.62,location=(halfw+0.9,0,0.31+(1.90-0.62)/2)); f=bpy.context.object
    bpy.ops.mesh.primitive_uv_sphere_add(radius=0.31,location=(f.location.x,0,0.31)); s1=bpy.context.object
    bpy.ops.mesh.primitive_uv_sphere_add(radius=0.31,location=(f.location.x,0,1.90-0.31)); s2=bpy.context.object
    fm=bpy.data.materials.new('fig'); fm.use_nodes=True
    fm.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value=(0.9,0.35,0.1,1)
    for o in (f,s1,s2): o.data.materials.append(fm)
    from mathutils import Matrix
    rx=Matrix.Rotation(math.radians(-48),3,'X'); ry=Matrix.Rotation(math.radians(-28),3,'Y')
    d=ry@rx@Vector((0,0,-1)); dbl=Vector((d.x,-d.z,d.y))
    bpy.ops.object.light_add(type='SUN'); sun=bpy.context.object; sun.data.energy=3.5
    sun.rotation_euler=dbl.to_track_quat('-Z','Y').to_euler()
    sc.world=bpy.data.worlds.new('w'); sc.world.use_nodes=True
    sc.world.node_tree.nodes['Background'].inputs['Color'].default_value=(0.75,0.85,0.95,1)
    sc.world.node_tree.nodes['Background'].inputs['Strength'].default_value=0.9
    tgt=Vector((0.4,0,0.6))
    bpy.ops.object.camera_add(location=tgt+Vector((7,-11,11))); cam=bpy.context.object
    cam.data.type='ORTHO'; cam.data.ortho_scale=13.0; cam.data.sensor_fit='VERTICAL'
    cam.rotation_euler=(tgt-cam.location).to_track_quat('-Z','Y').to_euler()
    sc.camera=cam; sc.render.engine='CYCLES'; sc.cycles.samples=48; sc.cycles.device='CPU'; sc.cycles.use_denoising=False
    sc.render.resolution_x=2520; sc.render.resolution_y=1080; sc.render.resolution_percentage=100
    sc.render.filepath=os.path.join(REN,name+'_gamecam_cover.png'); bpy.ops.render.render(write_still=True)
    return sc.render.filepath

res=[]
for name,spec in SPECS.items():
    if ONLY and name not in ONLY: continue
    p,meta=build(name,spec)
    path=export_glb(p,name)
    info=dict(piece=name,glb=path,sha256=hashlib.sha256(open(path,'rb').read()).hexdigest(),bytes=os.path.getsize(path),**meta)
    info['tris']=tris(p)
    if not os.environ.get('NORENDER'):
        info['render']=render(p,name)
        info['render_sha256']=hashlib.sha256(open(info['render'],'rb').read()).hexdigest()
    res.append(info); print('INFO',json.dumps(info))
# merge with any previous report entries not rebuilt this run
prev=os.path.join(OUT,'build_report.json')
if os.path.exists(prev):
    old=json.load(open(prev))
    have={r['piece'] for r in res}
    res= [r for r in old if r['piece'] not in have] + res
json.dump(res,open(os.path.join(OUT,'build_report.json'),'w'),indent=1)

"""Build offline derivative, retaining the imported textured body untouched.
Invocation: blender -b -t 1 --python generate.py -- ORIGINAL.glb OUTPUT_DIR [views]
"""
import bpy, math, sys, json, hashlib, random
from pathlib import Path
from mathutils import Vector
src, output, *flags = sys.argv[sys.argv.index('--')+1:]
out=Path(output); out.mkdir(exist_ok=True, parents=True)
digest=hashlib.sha256(Path(src).read_bytes()).hexdigest()
assert digest=='78e8483453aabff0a2321a85bf27c00106268133cbc82642f993fb0259c17151'
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
body=next(o for o in bpy.context.scene.objects if o.type=='MESH')
zadd=.14
body.location.z+=zadd
body.name='Starter body • geometry retained; masked window and lantern glow'
for m in body.data.materials:
    pbr=m.node_tree.nodes.get('Principled BSDF')
    assert pbr is not None
    tex=m.node_tree.nodes.new('ShaderNodeTexImage')
    tex.name='UV masked amber glass';tex.image=bpy.data.images.load(str(Path(__file__).resolve().with_name('glow.png')));tex.image.pack()
    m.node_tree.links.new(tex.outputs['Color'],pbr.inputs['Emission Color'])
    pbr.inputs['Emission Strength'].default_value=1.7
rng=random.Random(67285)
def image(name, fn):
    s=128
    im=bpy.data.images.new(name,width=s,height=s,alpha=False)
    vals=[]
    for y in range(s):
        for x in range(s): vals.extend((*fn(x/s,y/s),1.))
    im.pixels.foreach_set(vals)
    im.pack()
    return im
def material(name,c,r,m=0,grain=.12,style=0):
    mat=bpy.data.materials.new(name);mat.diffuse_color=(*c,1);mat.use_nodes=True
    tree=mat.node_tree;p=tree.nodes.get('Principled BSDF');p.inputs['Roughness'].default_value=r;p.inputs['Metallic'].default_value=m
    def wave(x,y):
        if style==1: f=math.sin(120*x+2*math.sin(y*18)+1.8*math.sin(y*6+x*10))*.25+math.sin(x*323+3*math.cos(y*15))*.15+math.sin(x*51+y*4)*.25
        else: f=(math.sin(x*43+y*41)*math.cos(y*27-x*18))*.4+math.cos(x*114-y*105)*.17+math.sin(x*297+y*277)*.12
        return f
    def tex(x,y):
        return tuple(min(1.,max(0., v*(1.+grain*wave(x,y)))) for v in c)
    def norm(x,y):
        e=.002
        n=Vector(((wave(x-e,y)-wave(x+e,y))*.7,(wave(x,y-e)-wave(x,y+e))*.7,1.)).normalized()
        return tuple(v*.5+.5 for v in n)
    node=tree.nodes.new('ShaderNodeTexImage');node.image=image(name+' • color',tex);tree.links.new(node.outputs['Color'],p.inputs['Base Color'])
    if style==1 or name.startswith('Basalt'):
        normal_tex=tree.nodes.new('ShaderNodeTexImage');normal_tex.image=image(name+' • normal',norm)
        normal_tex.image.colorspace_settings.name='Non-Color'; normal_tex.image.pack()
        n=tree.nodes.new('ShaderNodeNormalMap');n.inputs['Strength'].default_value=.35
        tree.links.new(normal_tex.outputs['Color'],n.inputs['Color']);tree.links.new(n.outputs[0],p.inputs['Normal'])
    return mat
stone=[material('Basalt course %d'%i, c,.88,grain=.22) for i,c in enumerate([(.443,.402,.367),(.482,.435,.395),(.492,.446,.407),(.463,.421,.385)])]
wood=material('Adzed larch',(.63,.292,.1),.7,grain=.45,style=1)
lightwood=material('Fresh exposed larch ends',(.574,.251,.084),.69,grain=.42,style=1)
blue=material('Cobalt enamel over larch',(.165,.397,.683),.47,grain=.44,style=1)
shingle=material('Blue eave shingles',(.105,.25,.419),.52,grain=.34,style=1)
iron=material('Blue-black forged iron',(.166,.179,.204),.45,.54,grain=.22)
brass=material('Dark aged rivet bronze',(.274,.153,.063),.4,.64,grain=.12)
snow=material('Powder caught on braces and eaves',(.77,.84,.91),.86,grain=.09)
def bevel(o,width,segments=2):
    mod=o.modifiers.new('Crafted rounded corners','BEVEL');mod.width=width;mod.segments=segments
    mod=o.modifiers.new('Face-weighted shading','WEIGHTED_NORMAL');mod.keep_sharp=True
    for p in o.data.polygons:p.use_smooth=True
def block(name,p,d,mat,round=.026,rot=None,irregular=0):
    bpy.ops.mesh.primitive_cube_add(size=1,location=p)
    o=bpy.context.object;o.name=name
    o.dimensions=d
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    if irregular:
        for v in o.data.vertices:
            v.co.x+=rng.uniform(-irregular,irregular)
            v.co.y+=rng.uniform(-irregular,irregular)
            v.co.z+=rng.uniform(-irregular,irregular)
    if rot is not None: o.rotation_euler=rot
    o.data.materials.append(mat);bevel(o,round)
    return o
def beam(name,a,b,w,t,mat):
    a,b=Vector(a),Vector(b); v=b-a
    o=block(name,(a+b)/2,(w,t,v.length),mat,min(w,t)*.17,irregular=.004)
    o.rotation_mode='QUATERNION';o.rotation_quaternion=v.to_track_quat('Z','Y')
    return o
def rivet(p,axis,mat=brass,size=.022):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=12,ring_count=6,radius=size,location=p)
    o=bpy.context.object;o.name='Hammered oval rivet';o.scale[axis]=.47
    o.data.materials.append(mat)
    for f in o.data.polygons:f.use_smooth=True
def drift(x,y,z,sx,sy,sz):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=20,ring_count=10,radius=1,location=(x,y,z))
    o=bpy.context.object;o.name='Soft asymmetrical snow pocket'
    for v in o.data.vertices:
        q=v.co; f=1.+.12*math.sin(q.x*6+q.y*3)+.052*math.cos(q.y*12)
        q.x*=sx*f;q.y*=sy*f;q.z*=sz*(1.+.13*q.x)
    o.data.materials.append(snow)
    for f in o.data.polygons:f.use_smooth=True
# Lower staggered masonry course carries the original stone course above it.
for side in (-1,1):
    for i in range(6):
        t=-.525+.21*i
        block('Mortared foundation side / coursed ashlar',(side*.647,t,-.784),(.196,.215+rng.uniform(-.01,.006),.164),rng.choice(stone),.026,irregular=.009)
    for i in range(5):
        t=-.46+.23*i
        if side==-1 and abs(t)<.42: continue  # continuous clear entrance
        block('Gable return / coursed ashlar',(t,side*.644,-.784),(.232,.201,.164),rng.choice(stone),.025,irregular=.009)
    for end in (-1,1):
        block('Squared dressed corner footing',(side*.662,end*.655,-.782),(.240,.246,.168),rng.choice(stone),.036,irregular=.009)
# Solid interlocked riser below the existing porch. The treads are cast stone:
# a continuous landed upper course, and two offset continuous lower pieces.
block('Solid doorway riser / bonded to foundation',(0,-.778,-.795),(.64,.30,.148),stone[1],.022,irregular=.005)
for i in (-1,1):
    block('Graded lower doorstep / dressed tread seam',(i*.164,-.958,-.829),(.334,.205,.083),stone[2],.021,irregular=.005)
    block('Grade bridge to raised original threshold',(i*.161,-.873,-.765),(.322,.104,.074),stone[0],.014,irregular=.003)
# A rear load-bearing tie is capped by the two original posts under the
# gable; inset its top into the inherited horizontal member, rather than
# posing bracket ends against individual wall planks.
block('Rear gable bearing tie / housed in existing posts',(0,.688,.309),(1.115,.136,.115),wood,.024,irregular=.004)
for x in (-1,1):
    for y in (-1,1):
        # Upright corner jacket joins existing wall post and the new second course.
        block('Corner jacket / face timber',(x*.609,y*.653,-.236),(.17,.125,.93),wood,.035,irregular=.006)
        block('Forged corner band',(x*.609,y*.724,-.368),(.184,.07,.112),iron,.014)
        for dx in (-.056,.054): rivet((x*.609+dx,y*.759,-.369),1)
        # Gable knee reaches inward toward beam, but stays outside the traversable doorway.
        if y>0:
            beam('Rear deep bearing knee / end seated in tie',(x*.617,.728,-.232),(x*.353,.715,.299),.118,.106,wood)
            for X,Z in ((.587,-.185),(.373,.249)):rivet((x*X,.779,Z),1)
        else:
            beam('Front gable knee / outside threshold',(x*.625,y*.728,-.28),(x*.392,y*.728,.115),.118,.104,wood)
            for X,Z in ((.606,-.245),(.428,.065)):rivet((x*X,y*.78,Z),1)
        # Side knee joins new eave support to the existing pillar.
        beam('Side knee / eave support',(x*.708,y*.623,-.27),(x*.769,y*.401,.114),.122,.102,wood)
        rivet((x*.743,y*.594,-.15),0);rivet((x*.765,y*.470,.049),0)

def lapped_tile(side,y,w):
    # 3-ring roll at the nose and rounded sides, thin hidden toe beneath
    # the old course. Six stagger-matched columns, not eight face-on bricks.
    l=.241
    outline=[(-.5,-.37),(-.44,-.48),(.30,-.5),(.43,-.445),(.485,-.335),(.5,-.18),(.5,.18),(.485,.335),(.43,.445),(.30,.5),(-.44,.48),(-.5,.37)]
    verts=[]
    for ring,deform in [(0,.90),(1,1.0),(2,.95)]:
        for u,v in outline:
            vert_z=[-.025,.009,.025][ring]
            # eased top cap rolls down at the exposed nose, toe at inner end
            vert_z-= .017*max(0,(u-.20)/.30)**2 if ring>0 else .002
            if ring==2:vert_z-=.011*max(0,(-u-.19)/.31)**2
            verts.append((u*l*deform,v*w*deform,vert_z))
    # Positive x slopes away on the right; use homogeneous world transforms
    # with a z rotation on left so both noses face downhill.
    ring=len(outline);faces=[tuple(reversed(range(ring))),tuple(range(2*ring,3*ring))]
    for lev in (0,1):
        for i in range(ring):
            j=(i+1)%ring
            faces.append((lev*ring+i,lev*ring+j,(lev+1)*ring+j,(lev+1)*ring+i))
    mesh=bpy.data.meshes.new('Rounded asphalt larch shingle');mesh.from_pydata(verts,[],faces);mesh.update()
    uv=mesh.uv_layers.new()
    for face in mesh.polygons:
        face.use_smooth=face.index>=2
        for li in face.loop_indices:
            x,yv,z=mesh.vertices[mesh.loops[li].vertex_index].co
            uv.data[li].uv=(x/l+.5,yv/w+.5)
    obj=bpy.data.objects.new('Lapped low-profile bullnose shingle',mesh);bpy.context.collection.objects.link(obj)
    obj.location=(side*.854,y,.187)
    obj.rotation_euler=(0,math.radians(32),0 if side>0 else math.pi)
    obj.data.materials.append(shingle)

# Shutters are deliberately outside the side window frame, leaving light and mullions.
for side in (-1,1):
    for y in (-.347,.347):
        for j in (-1,0,1):
            block('Enamel shutter plank',(side*.681,y+j*.051,-.209),(.071,.050,.304),blue,.011,irregular=.002)
        for z in (-.289,-.125):
            block('Shutter strap iron',(side*.724,y,z),(.033,.162,.042),iron,.009)
            for n in (-.055,.056): rivet((side*.743,y+n,z),0,size=.012)
    # New extended eave course. Shingles overlap the old edge, not the faces above it.
    block('Continuous underside / rounded lapped fascia',(side*.849,0,.124),(.087,1.478,.091),lightwood,.029,irregular=.004)
    for j in range(6):
        y=-.603+j*.239 + (.004 if side<0 else 0.)
        lapped_tile(side,y,.233+rng.uniform(-.008,.01))
    for y,s in [(-.588,.104),(-.46,.076),(.301,.071),(.401,.122),(.507,.067)]:
        drift(side*(.84+rng.uniform(.01,.063)),y,.223,.084,s,.050)
# Consolidate the authored additions into one multi-material renderable so the
# hundred-plus individually built objects do not become individual draw calls.
bpy.ops.object.select_all(action='DESELECT')
attachments=[o for o in bpy.context.scene.objects if o.type=='MESH' and o!=body]
for o in attachments:o.select_set(True)
bpy.context.view_layer.objects.active=attachments[0]
bpy.ops.object.convert(target='MESH')
bpy.ops.object.join()
kit=bpy.context.object;kit.name='Reinforcement kit • masonry, timber, shutters, eaves and snow'
# Capture technical measurements from evaluated meshes before building the studio.
scene=bpy.context.scene
objects=[o for o in scene.objects if o.type=='MESH']
dep=bpy.context.evaluated_depsgraph_get()
pts=[];counts={}
for o in objects:
    mesh=o.evaluated_get(dep).data; mesh.calc_loop_triangles()
    counts[o.name]=len(mesh.loop_triangles)
    pts.extend(o.matrix_world@Vector(p) for p in o.evaluated_get(dep).bound_box)
lo=Vector([min(p[i] for p in pts) for i in range(3)]);hi=Vector([max(p[i] for p in pts) for i in range(3)])
bpy.ops.object.select_all(action='DESELECT')
for obj in objects: obj.select_set(True)
model=out/'Havenline-T11-Reinforced-Shelter-Review.glb'
bpy.ops.export_scene.gltf(filepath=str(model),export_format='GLB',use_selection=True,export_apply=True,export_animations=False,export_cameras=False,export_lights=False)
meta={'source_sha256':digest,'model_sha256':hashlib.sha256(model.read_bytes()).hexdigest(),'geometry_body_triangles':counts[body.name],'evaluated_triangles':sum(counts.values()),'nodes':len(objects),'bounds_blender':[list(lo),list(hi)],'added_materials':len(bpy.data.materials)-1,'images':[(i.name,list(i.size)) for i in bpy.data.images if i.type=='IMAGE'],'scope':'Review only. No in-game placement or critic pass.'}
(out/'technical.json').write_text(json.dumps(meta,indent=2)+'\n')
if not flags: sys.exit(0)
# Save exact assembled bounds, then render a clean re-import of the
# exported GLB. Its starter comparator is also a clean source import.
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(model))
kit,body = None,None
for candidate in bpy.context.scene.objects:
    if candidate.type!='MESH': continue
    if len(candidate.data.materials)>1: kit=candidate
    else: body=candidate
assert kit is not None and body is not None
model_objects=[kit,body]
before={o.name for o in bpy.context.scene.objects}
bpy.ops.import_scene.gltf(filepath=src)
starter=next(o for o in bpy.context.scene.objects if o.type=='MESH' and o.name not in before)
starter.hide_render=True
scene=bpy.context.scene
# Studio, matched camera poses with repeatable framing.
center=(lo+hi)*.5; span=hi-lo; d=max(span)
scene.render.engine='CYCLES';scene.cycles.samples=22;scene.cycles.use_denoising=False; bpy.context.view_layer.cycles.use_denoising=False
scene.render.threads_mode='FIXED';scene.render.threads=1
scene.render.resolution_x=520;scene.render.resolution_y=520;scene.render.resolution_percentage=100
scene.render.image_settings.file_format='PNG';scene.view_settings.view_transform='AgX'
scene.world=bpy.data.worlds.new('Midnight winter studio');scene.world.use_nodes=True
env=scene.world.node_tree.nodes.get('Background');env.inputs[0].default_value=(.09,.136,.24,1);env.inputs[1].default_value=.55
def lamp(offset,power,s):
    bpy.ops.object.light_add(type='AREA',location=center+Vector(offset)*d)
    o=bpy.context.object;o.data.energy=power*d*d;o.data.shape='DISK';o.data.size=d*s;o.rotation_euler=(center-o.location).to_track_quat('-Z','Y').to_euler()
lamp((-2,-3,5),155,4);lamp((3,2,3),145,3.5);lamp((-3,2,2),75,4);lamp((.4,-3,1.3),28,4)
bpy.ops.object.camera_add()
cam=bpy.context.object;cam.data.type='ORTHO';cam.data.ortho_scale=d*1.48;scene.camera=cam
for a in map(int,flags[0].split(',')):
    rad=math.radians(a);cam.location=center+Vector((math.sin(rad)*3,-math.cos(rad)*3,2.0))*d
    cam.rotation_euler=(center-cam.location).to_track_quat('-Z','Y').to_euler()
    scene.render.filepath=str(out/f'view-{a:03}.png')
    bpy.ops.render.render(write_still=True)
    if a in (45,225):
        for o in model_objects:o.hide_render=True
        starter.hide_render=False
        scene.render.filepath=str(out/f'starter-{a:03}.png')
        bpy.ops.render.render(write_still=True)
        for o in model_objects:o.hide_render=False
        starter.hide_render=True

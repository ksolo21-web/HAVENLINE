"""Two grounded visual-only component layers; not final GLB replacements."""
import bpy,math,json,sys,random,hashlib
from pathlib import Path
from mathutils import Vector
out=Path(sys.argv[sys.argv.index('--')+1]);out.mkdir(parents=True,exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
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

# The upper coursed ashlar is intentionally an authored, complete stage
# layer rather than slicing across a fused roof-wall material island.
for face in (-1,1):
    for i in range(7):
        q=-.558+i*.184
        block('Basal ring upper stretcher',(face*.632,q,-.639),(.194,.185+rng.uniform(-.004,.004),.135),stone[i%len(stone)],.023,irregular=.004)
    for i in range(6):
        q=-.488+i*.196
        if face<0 and abs(q)<.385:continue
        block('Masonry return upper stretcher',(q,face*.629,-.638),(.194,.187,.133),stone[(i+1)%len(stone)],.024,irregular=.004)
    for y in (-1,1):
        block('Whole load-bearing corner cap',(face*.656,y*.652,-.635),(.227,.237,.142),stone[2],.029,irregular=.004)
# Character entry remains a complete grounded threshold with no floating slab.
block('Whole upper threshold',(0,-.788,-.697),(.653,.335,.087),stone[1],.025,irregular=.004)
foundation=[o for o in bpy.context.scene.objects if o.type=='MESH']
def combine(label,objects):
    bpy.ops.object.select_all(action='DESELECT')
    for o in objects:o.select_set(True)
    bpy.context.view_layer.objects.active=objects[0]
    bpy.ops.object.convert(target='MESH');bpy.ops.object.join()
    o=bpy.context.object;o.name=label
    return o
base=combine('01 | Complete bonded stone ring and threshold',foundation)
for x in (-1,1):
    for y in (-1,1):
        block('Uncovered whole post',(x*.610,y*.630,-.162),(.173,.160,.821),wood,.028,irregular=.004)
        # Upper ends overlap a complete cross tie, using the established
        # reinforcing visual language rather than detached bolt/brace bits.
        beam('Uncovered housed knee',(x*.599,y*.674,-.238),(x*.355,y*.658,.242),.115,.102,wood)
        block('Forged foot band',(x*.610,y*.638,-.37),(.174,.165,.088),iron,.014)
        rivet((x*.610,y*.725,-.37),1,size=.019)
    block('Longitudinal eave bearing',(x*.62,0,.225),(.171,1.46,.141),wood,.031,irregular=.006)
    block('Sill bearing in bonded stone',(x*.61,0,-.530),(.154,1.31,.075),wood,.019,irregular=.004)
for y in (-.664,0.,.664):
    block('Through tie seated directly on post and side bearing',(0,y,.24),(1.342,.127,.105),wood,.024,irregular=.003)
    for side in (-1,1):
        beam('Complete pitched roof rafter',(side*.715,y,.220),(0.,y,.732),.126,.131,wood)
    # Join posts to ridge and tie at every frame rather than allowing a
    # detached truss to hover above the warm wood joinery.
    block('Housed king post',(0,y,.477),(.105,.112,.475),wood,.021,irregular=.003)
for x in (-.393,0.,.393):
    z=.737-.69*abs(x)
    block('Uncovered longitudinal purlin',(x,0,z),(.112,1.514,.114),wood,.028,irregular=.004)
# Front header jambs retain the ordinary walk-up threshold. The actual
# closed final door is intentionally not locked into this skeletal preview.
for x in (-.331,.331):
    block('Open entry jamb',(x,-.635,-.285),(.079,.104,.525),lightwood,.018,irregular=.003)
block('Supported open entry header',(0,-.637,-.010),(.735,.114,.083),lightwood,.018,irregular=.003)
frame=combine('02 | Complete uncovered timber truss and wall-support frame',[o for o in bpy.context.scene.objects if o.type=='MESH' and o!=base])
bpy.ops.object.select_all(action='DESELECT');base.select_set(True);frame.select_set(True)
path=out/'T11-reinforcement-construction-stages.glb'
bpy.ops.export_scene.gltf(filepath=str(path),export_format='GLB',use_selection=True,export_apply=True,export_animations=False,export_lights=False,export_cameras=False)
meta={}
for o in (base,frame):
    o.data.calc_loop_triangles()
    p=[o.matrix_world@Vector(v) for v in o.bound_box]
    meta[o.name]={'triangles':len(o.data.loop_triangles),'bounds':[[fun(v[i] for v in p) for i in range(3)] for fun in (min,max)]}
(out/'model.json').write_text(json.dumps({'sha256':hashlib.sha256(path.read_bytes()).hexdigest(),'byte_size':path.stat().st_size,'stages':meta,'scope':'review-only authored full pieces, no final asset or runtime read/write changes'},indent=2)+'\n')

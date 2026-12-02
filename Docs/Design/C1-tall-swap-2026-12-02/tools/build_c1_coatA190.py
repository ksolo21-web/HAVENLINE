"""Blender 4.2 headless: convert the Coat A 1.90 m Mixamo-rigged hero into a drop-in for Character1Fresh.glb.
- Skeleton: Character1Fresh's exact 64 bone names + hierarchy; each bone's rest ROTATION = Fresh's rest rotation
  (armature space), rest POSITION = the matching Coat A joint. Boot helper bones are zero-weight.
- Skin: Coat A vertex groups renamed/merged onto the new names (mesh unchanged).
- Clips: idle/walk/run legs clips retargeted (world-space rotation offset per bone) and retimed so the game's
  orbit_locomotion constants (WALK 1.12, RUN 2.84, FIELD 3.5651 m/s) equal the clips' true stride speeds.
usage: blender -b -P build_c1_coatA190.py -- FRESH HERO IDLE WALK RUN OUT [--noanim]
"""
import bpy, sys, json, math
from mathutils import Matrix, Vector
a = sys.argv[sys.argv.index('--')+1:]
FRESH, HERO, IDLE, WALK, RUN, OUT = a[:6]; NOANIM = '--noanim' in a
WALK_NATIVE, RUN_NATIVE = 1.3822, 4.8478
DROP = float(__import__('os').environ.get('C190_DROP', '0.0'))  # m, knee slack for the game's leg IK (gait_motor._adjust_leg / support_action)
# Walk clip: the right outsole never reaches the floor in the source (min 11.9 mm vs left 0.5 mm).
# Lower the whole body 11.4 mm in Walk and keep the LEFT boot where it was (IK), so both outsoles plant.
CLIP_DROP = {'Walk': 0.0114}
KEEP_FOOT = {'Walk': ('.L',)}
GAME = {'Walk': 1.12, 'Run': 2.84, 'FieldRun': 3.5651}
bpy.ops.wm.read_factory_settings(use_empty=True)
def imp(p):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=p, bone_heuristic='BLENDER', guess_original_bind_pose=False)
    new = [o for o in bpy.data.objects if o not in before]
    arm = [o for o in new if o.type == 'ARMATURE'][0]; mesh = [o for o in new if o.type == 'MESH']
    return arm, mesh, new
fa, _, _ = imp(FRESH)
FW = fa.matrix_world.copy()
fresh = {}; order = []
for b in fa.data.bones:
    fresh[b.name] = (b.parent.name if b.parent else None, (FW @ b.matrix_local).copy(), b.length); order.append(b.name)
print('fresh bones', len(order), 'armature world identity', FW == Matrix.Identity(4))
for o in list(bpy.data.objects): bpy.data.objects.remove(o, do_unlink=True)
for ac in list(bpy.data.actions): bpy.data.actions.remove(ac)
for d in (bpy.data.meshes, bpy.data.materials, bpy.data.images, bpy.data.armatures):
    for x in list(d): d.remove(x)
ha, hm, hnew = imp(HERO)
hm = [o for o in hm if len(o.vertex_groups) > 0]
assert len(hm) == 1, hm
hero_mesh = hm[0]; HW = ha.matrix_world.copy()
def src(n): return 'mixamorig:' + n
MAP = {'Pelvis': src('Hips'), 'Spine': src('Spine'), 'Chest': src('Spine2'), 'Neck': src('Neck'), 'Head': src('Head')}
for s, S in (('.L', 'Left'), ('.R', 'Right')):
    MAP.update({'Clavicle'+s: src(S+'Shoulder'), 'UpperArm'+s: src(S+'Arm'), 'Forearm'+s: src(S+'ForeArm'), 'Hand'+s: src(S+'Hand'),
                'Thigh'+s: src(S+'UpLeg'), 'Shin'+s: src(S+'Leg'), 'Foot'+s: src(S+'Foot'), 'Toe'+s: src(S+'ToeBase'),
                'Thumb1'+s: src(S+'HandThumb1'), 'Thumb2'+s: src(S+'HandThumb2')})
    for F, M in (('Index', 'Index'), ('Middle', 'Middle'), ('Ring', 'Ring'), ('Little', 'Pinky')):
        for k in (1, 2, 3): MAP[F+str(k)+s] = src(S+'Hand'+M+str(k))
VG = {v: k for k, v in MAP.items()}
VG[src('Spine1')] = 'Spine'; VG[src('HeadTop_End')] = 'Head'; VG['headfront'] = 'Head'
for s, S in (('.L', 'Left'), ('.R', 'Right')):
    VG[src(S+'HandThumb3')] = 'Thumb2'+s; VG[src(S+'HandThumb4')] = 'Thumb2'+s; VG[src(S+'Toe_End')] = 'Toe'+s
    for M, F in (('Index', 'Index'), ('Middle', 'Middle'), ('Ring', 'Ring'), ('Pinky', 'Little')):
        VG[src(S+'Hand'+M+'4')] = F+'3'+s
hrest = {b.name: (HW @ b.matrix_local).copy() for b in ha.data.bones}
print('hero bones without a group target:', [b.name for b in ha.data.bones if b.name not in VG])
arm_data = bpy.data.armatures.new('Character1_Armature')
na = bpy.data.objects.new('Character1_Armature', arm_data)
bpy.context.scene.collection.objects.link(na)
bpy.context.view_layer.objects.active = na
bpy.ops.object.mode_set(mode='EDIT')
def head_for(n):
    if n in MAP: return hrest[MAP[n]].translation.copy()
    if n == 'Root': return Vector((0, 0, 0))
    par, M, _ = fresh[n]
    stem, side = n.split('.')[0], '.' + n.split('.')[1]
    anchor = {'BootFitPelvis': 'Pelvis', 'BootFitThigh': 'Thigh'+side, 'BootFitShin': 'Shin'+side}.get(stem, par)
    return hrest[MAP[anchor]].translation + (M.translation - fresh[anchor][1].translation)
for n in order:
    par, M, L = fresh[n]
    eb = arm_data.edit_bones.new(n)
    R = M.to_3x3().normalized(); h = head_for(n)
    eb.head = h; eb.tail = h + R.col[1] * max(L, 0.02); eb.align_roll(R.col[2])
    if par: eb.parent = arm_data.edit_bones[par]
    eb.use_connect = False; eb.use_deform = True
bpy.ops.object.mode_set(mode='OBJECT')
nrest = {b.name: b.matrix_local.copy() for b in arm_data.bones}
err = max(max(abs(x) for row in (nrest[n].to_3x3().normalized() - fresh[n][1].to_3x3().normalized()) for x in row) for n in order)
print('max rest-rotation deviation vs Fresh', err)
hero_mesh.data.name = 'Mesh_0'
mw = hero_mesh.matrix_world.copy(); hero_mesh.parent = None; hero_mesh.matrix_world = mw
for m in list(hero_mesh.modifiers): hero_mesh.modifiers.remove(m)
newg = {n: hero_mesh.vertex_groups.new(name='__'+n) for n in order}
idx2new = {g.index: VG.get(g.name) for g in hero_mesh.vertex_groups if g.name in VG}
unmapped_w = 0.0
for v in hero_mesh.data.vertices:
    acc = {}
    for ge in v.groups:
        t = idx2new.get(ge.group)
        if t is None:
            if not hero_mesh.vertex_groups[ge.group].name.startswith('__'): unmapped_w += ge.weight
            continue
        acc[t] = acc.get(t, 0) + ge.weight
    for t, w in acc.items():
        if w > 0: newg[t].add([v.index], w, 'REPLACE')
for g in list(hero_mesh.vertex_groups):
    if not g.name.startswith('__'): hero_mesh.vertex_groups.remove(g)
for g in hero_mesh.vertex_groups: g.name = g.name[2:]
print('unmapped weight sum', unmapped_w)
# sole cleanup: the game samples outsole contacts from vertices below 2.7 cm and expects them on Foot/Toe only
SOLE_Z = float(__import__('os').environ.get('C190_SOLE_Z', '0.06'))
moved = 0
for v in hero_mesh.data.vertices:
    z = (mw @ v.co).z
    if z >= SOLE_Z: continue
    side = '.L' if (mw @ v.co).x > 0 else '.R'
    sh = hero_mesh.vertex_groups['Shin'+side]; th = hero_mesh.vertex_groups['Thigh'+side]; ft = hero_mesh.vertex_groups['Foot'+side]
    extra = 0.0
    ids = {ge.group: ge.weight for ge in v.groups}
    for g in (sh, th):
        w = ids.get(g.index, 0.0)
        if w > 0: extra += w; g.remove([v.index]); moved += 1
    if extra > 0:
        ft.add([v.index], ids.get(ft.index, 0.0) + extra, 'REPLACE')
print('sole weights moved to Foot', moved, 'below z', SOLE_Z)
hero_mesh.name = 'Character1_Meshy'; hero_mesh.parent = na
mod = hero_mesh.modifiers.new('Armature', 'ARMATURE'); mod.object = na
sock = {}
for s, S in (('.L', 'Left'), ('.R', 'Right')):
    sock['Hand'+s] = {'old_rest': [list(r) for r in hrest[src(S+'Hand')]], 'new_rest': [list(r) for r in nrest['Hand'+s]]}
json.dump(sock, open(OUT + '.handrest.json', 'w'), indent=1)
def retarget(clip_path, name, k):
    drop = DROP + CLIP_DROP.get(name, 0.0); keep = KEEP_FOOT.get(name, ('.L', '.R'))
    ca, cm, cnew = imp(clip_path)
    act = ca.animation_data.action
    f0, f1 = [int(round(x)) for x in act.frame_range]
    CW = ca.matrix_world.copy()
    crest = {b.name: (CW @ b.matrix_local) for b in ca.data.bones}
    newact = bpy.data.actions.new(name)
    na.animation_data_create(); na.animation_data.action = newact
    hips = []; kb = []; ka = []
    for f in range(f0, f1 + 1):
        bpy.context.scene.frame_set(f)
        Mabs = {}
        for n in order:
            if n in MAP:
                Msrc = CW @ ca.pose.bones[MAP[n]].matrix
                Mabs[n] = Msrc @ (crest[MAP[n]].inverted() @ nrest[n])
                if n == 'Pelvis': hips.append(tuple(Msrc.translation))
        # knee slack: drop everything above the ankles by DROP and re-solve thigh/shin (2-bone IK, original bend plane)
        for n in Mabs:
            if not (n.startswith(('Foot', 'Toe')) and n[-2:] in keep): Mabs[n].translation.z -= drop
        for s_ in ('.L', '.R'):
            T, S, Fo = Mabs['Thigh'+s_], Mabs['Shin'+s_], Mabs['Foot'+s_]
            hip = T.translation.copy(); ank = Fo.translation.copy()
            knee_old = S.translation + Vector((0, 0, drop)); hip_old = hip + Vector((0, 0, drop)); ank_old = ank + (Vector((0, 0, 0)) if s_ in keep else Vector((0, 0, drop)))
            a_ = (knee_old - hip_old).length; b_ = (ank_old - knee_old).length
            d = min((ank - hip).length, a_ + b_ - 1e-4); ax = (ank - hip).normalized()
            ax_old = (ank_old - hip_old).normalized(); bend = (knee_old - hip_old) - ax_old * (knee_old - hip_old).dot(ax_old)
            if bend.length < 1e-3: bend = Vector((0, -1, 0)) - ax * Vector((0, -1, 0)).dot(ax)
            bend.normalize()
            along = (d*d + a_*a_ - b_*b_) / (2*d); rad = max(0.0, a_*a_ - along*along) ** 0.5
            knee = hip + ax * along + bend * rad
            q1 = (knee_old - hip_old).normalized().rotation_difference((knee - hip).normalized())
            T3 = q1.to_matrix() @ T.to_3x3(); Mabs['Thigh'+s_] = Matrix.Translation(hip) @ T3.to_4x4()
            q2 = (ank_old - knee_old).normalized().rotation_difference((ank - knee).normalized())
            S3 = q2.to_matrix() @ S.to_3x3(); Mabs['Shin'+s_] = Matrix.Translation(knee) @ S3.to_4x4()
            kb.append((knee_old - hip_old).normalized().angle((ank_old - knee_old).normalized()))
            ka.append((knee - hip).normalized().angle((ank - knee).normalized()))
        pose_arm = {}
        for n in order:
            pb = na.pose.bones[n]; par = fresh[n][0]
            if n in Mabs: M = Mabs[n]
            else: M = (pose_arm[par] @ nrest[par].inverted() @ nrest[n]) if par else nrest[n].copy()
            pose_arm[n] = M
            basis = ((nrest[par].inverted() @ nrest[n]).inverted() @ pose_arm[par].inverted() @ M) if par else nrest[n].inverted() @ M
            pb.matrix_basis = basis
            if n in MAP or n == 'Root':
                fr = (f - f0) * k + 1
                pb.keyframe_insert('location', frame=fr, group=n); pb.keyframe_insert('rotation_quaternion', frame=fr, group=n)
    xs = [h[0] for h in hips]; ys = [h[1] for h in hips]; zs = [h[2] for h in hips]
    info = {'clip': name, 'source': clip_path, 'src_frames': [f0, f1], 'src_fps': bpy.context.scene.render.fps, 'retime': round(k, 5),
            'knee_flex_deg_min_before_after': [round(math.degrees(min(kb)),1), round(math.degrees(min(ka)),1)], 'drop_m': drop, 'ik_feet_kept': list(keep), 'pelvis_range_xyz_blender_m': [round(max(c)-min(c), 3) for c in (xs, ys, zs)]}
    print(info)
    na.animation_data.action = None
    tr = na.animation_data.nla_tracks.new(); tr.name = name
    tr.strips.new(name, 1, newact); newact.use_fake_user = True
    for o in cnew: bpy.data.objects.remove(o, do_unlink=True)
    return info
for p in [o for o in bpy.data.objects if o not in (na, hero_mesh)]: bpy.data.objects.remove(p, do_unlink=True)
for ac in list(bpy.data.actions): bpy.data.actions.remove(ac)
clips = []
if not NOANIM:
    clips.append(retarget(IDLE, 'Idle', 1.0))
    clips.append(retarget(WALK, 'Walk', WALK_NATIVE / GAME['Walk']))
    clips.append(retarget(RUN, 'Run', RUN_NATIVE / GAME['Run']))
    clips.append(retarget(RUN, 'FieldRun', RUN_NATIVE / GAME['FieldRun']))
for p in [o for o in bpy.data.objects if o not in (na, hero_mesh)]: bpy.data.objects.remove(p, do_unlink=True)
for pb in na.pose.bones: pb.matrix_basis = Matrix.Identity(4)
for m in hero_mesh.data.materials:
    if m.name.startswith('Material_0'): m.name = 'Material_0'
print('materials', [m.name for m in hero_mesh.data.materials], 'objects', [o.name for o in bpy.data.objects])
bpy.ops.object.select_all(action='DESELECT'); na.select_set(True); hero_mesh.select_set(True)
bpy.context.view_layer.objects.active = na
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', use_selection=True, export_yup=True,
    export_animations=not NOANIM, export_animation_mode='NLA_TRACKS', export_force_sampling=True, export_frame_step=1,
    export_skins=True, export_def_bones=False, export_rest_position_armature=True, export_image_format='AUTO',
    export_apply=False, export_extras=False, export_cameras=False, export_lights=False)
json.dump({'clips': clips}, open(OUT + '.clips.json', 'w'), indent=1)
print('WROTE', OUT)

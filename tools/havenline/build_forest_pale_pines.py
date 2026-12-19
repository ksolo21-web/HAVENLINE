
import bpy, bmesh, math, random, sys, os
SRC='/workspace/forest-pale-pine-wt/HavenlineLevel1/assets/reference_forest/forester_work_pine_meshy_p2_final.glb'
OUT=sys.argv[sys.argv.index('--')+1]
RATIO=0.80
# max horizontal radius / height of the pines being replaced, so crowns (and their culling bounds) never exceed the old footprint
OLD_RATIO={'pine_1':0.399,'pine_2':0.402,'pine_3':0.383,'bank_pine_1':0.408,'bank_pine_2':0.388,'bank_pine_3':0.365}
LIP_Z=1.3   # faces whose centre is below this form the bottom skirt tier
# name: (width_x, width_y, yaw_deg, lobe_amp, lobe_k, lobe_phase, tint rgb)
VARIANTS={
 'pine_1':      (1.00,1.00,  0, 0.00,0,0.0, (1.00,1.00,1.00)),
 'pine_2':      (0.93,0.97, 40, 0.045,3,0.7, (0.97,0.985,1.00)),
 'pine_3':      (1.07,1.03, 95, 0.040,2,2.1, (1.00,0.99,0.97)),
 'bank_pine_1': (0.96,0.94,150, 0.050,4,1.3, (0.93,0.96,1.00)),
 'bank_pine_2': (1.04,1.06,205, 0.040,3,4.0, (0.95,0.97,0.99)),
 'bank_pine_3': (0.90,0.95,260, 0.055,2,5.2, (0.92,0.95,0.98)),
}
def build(name):
    wx,wy,yaw,amp,k,ph,tint=VARIANTS[name]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=SRC)
    ob=[o for o in bpy.data.objects if o.type=='MESH'][0]
    me=ob.data
    crown_idx=[i for i,m in enumerate(me.materials) if m.name.startswith('crown')][0]
    trunk_idx=[i for i,m in enumerate(me.materials) if m.name.startswith('trunk')][0]
    # geometry variation (blender z = up). Height is preserved so the game's height normalisation is unchanged.
    c,s=math.cos(math.radians(yaw)),math.sin(math.radians(yaw))
    for v in me.vertices:
        x,y,z=v.co
        if z>0.36:
            t=min(1.0,(z-0.36)/1.2)   # keep the stub trunk exactly as authored
            a=math.atan2(y,x)
            r=1.0+amp*math.sin(k*a+ph+z*0.9)*t
            x*=wx*r+(1-t)*(1-wx*r); y*=wy*r+(1-t)*(1-wy*r)
        xr=x*c-y*s; yr=x*s+y*c
        v.co.x,v.co.y=xr,yr
    hmax=max(v.co.z for v in me.vertices); rmax=max(math.hypot(v.co.x,v.co.y) for v in me.vertices)
    k_fit=min(1.0,OLD_RATIO[name]*hmax/rmax)
    for v in me.vertices:
        v.co.x*=k_fit; v.co.y*=k_fit
    print('FIT',name,round(rmax/hmax,3),'->',round(k_fit*rmax/hmax,3))
    # materials: slot order must be trunk, crown, lip
    crown=me.materials[crown_idx]; trunk=me.materials[trunk_idx]
    lip=crown.copy(); lip.name='lip'
    for m in (crown,lip): m.name=m.name if m.name in('crown','lip') else ('crown' if m is crown else 'lip')
    slots=[0 if p.material_index==trunk_idx else (2 if p.center.z<LIP_Z else 1) for p in me.polygons]
    me.materials.clear()
    me.materials.append(trunk); me.materials.append(crown); me.materials.append(lip)
    # re-map polygon material indices: old crown_idx/trunk_idx -> new slots
    # (polygons keep their old index values, so translate)
    for p,sl in zip(me.polygons,slots): p.material_index=sl
    # flat normal map shared by crown and lip (matches the constant normal atlases of the old pines)
    flat=bpy.data.images.new('flat_normal',4,4,is_data=True); flat.colorspace_settings.name='Non-Color'; flat.pixels=[0.5,0.5,1.0,1.0]*16; flat.pack()
    for m in (crown,lip):
        m.use_backface_culling=True
        nt=m.node_tree; bsdf=nt.nodes['Principled BSDF']
        bsdf.inputs['Base Color'].default_value=(tint[0],tint[1],tint[2],1)
        # multiply texture by tint through a mix node so the exporter writes baseColorFactor
        tex=[n for n in nt.nodes if n.type=='TEX_IMAGE'][0]
        for l in list(nt.links):
            if l.to_socket==bsdf.inputs['Base Color']: nt.links.remove(l)
        mix=nt.nodes.new('ShaderNodeMix'); mix.data_type='RGBA'; mix.blend_type='MULTIPLY'
        mix.inputs['Factor'].default_value=1.0
        mix.inputs['B'].default_value=(tint[0],tint[1],tint[2],1)
        nt.links.new(tex.outputs['Color'],mix.inputs['A'])
        nt.links.new(mix.outputs['Result'],bsdf.inputs['Base Color'])
        nm=nt.nodes.new('ShaderNodeNormalMap'); ni=nt.nodes.new('ShaderNodeTexImage'); ni.image=flat
        nt.links.new(ni.outputs['Color'],nm.inputs['Color']); nt.links.new(nm.outputs['Normal'],bsdf.inputs['Normal'])
        bsdf.inputs['Metallic'].default_value=0.0; bsdf.inputs['Roughness'].default_value=0.9
    trunk.use_backface_culling=True
    # The trunk material carried no normal map (the base trunks used pine_normal_1k), and
    # tools/havenline/perf/diagnostics/pine_audit.gd calls get_image() on it. Reuse the flat
    # normal already embedded for crown/lip: 4x4, constant, no new texture file.
    trunk_bsdf=trunk.node_tree.nodes['Principled BSDF']
    tnm=trunk.node_tree.nodes.new('ShaderNodeNormalMap'); tni=trunk.node_tree.nodes.new('ShaderNodeTexImage'); tni.image=flat
    trunk.node_tree.links.new(tni.outputs['Color'],tnm.inputs['Color']); trunk.node_tree.links.new(tnm.outputs['Normal'],trunk_bsdf.inputs['Normal'])
    ob.name=name; me.name=name
    dm=ob.modifiers.new('decimate','DECIMATE'); dm.decimate_type='COLLAPSE'; dm.ratio=RATIO; dm.use_collapse_triangulate=True
    # Buried root skirt: the old pines reached 0.18 native units below y=0, which kept the
    # trunk buried on the river-bank slope. The p2 mesh ends at y=0, so extend the trunk
    # bottom straight down by 0.18 scaled by new/old native height (the game scales each
    # pine by old/new native height, so the buried depth in world units matches the old pine).
    bpy.ops.object.modifier_apply(modifier='decimate')
    old_top={'pine_1':3.06,'pine_2':2.856,'pine_3':3.264,'bank_pine_1':3.06,'bank_pine_2':2.856,'bank_pine_3':3.264}[name]
    bm=bmesh.new(); bm.from_mesh(me)
    zmin=min(v.co.z for v in bm.verts)
    bottom=[v for v in bm.verts if v.co.z<zmin+0.005]
    depth=0.18*max(v.co.z for v in bm.verts)/old_top
    for v in bottom: v.co.z-=depth
    bm.to_mesh(me); bm.free()
    print('SKIRT',name,len(bottom),round(depth,4))
    bpy.ops.export_scene.gltf(filepath=OUT+'/'+name+'.glb',export_format='GLB',export_yup=True,export_apply=True,
        export_image_format='AUTO',export_tangents=True,export_cameras=False,export_lights=False,export_extras=False,export_animations=False)
    dg=bpy.context.evaluated_depsgraph_get(); me=ob.evaluated_get(dg).to_mesh()
    ntri=sum(len(p.vertices)-2 for p in me.polygons)
    print('BUILT',name,ntri,[ (i,sum(1 for p in me.polygons if p.material_index==i)) for i in range(3)])
for n in VARIANTS: build(n)

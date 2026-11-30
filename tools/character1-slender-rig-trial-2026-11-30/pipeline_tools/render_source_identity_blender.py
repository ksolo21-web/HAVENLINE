#!/usr/bin/env python3
"""Render a GLB read-only: six rest views and optional measured anatomy crops.

Blender --background --factory-startup --python this_file.py -- model.glb out
Optional --crops JSON: list of {name, center_gltf:[x,y,z], angle, span}; span is
the vertical orthographic extent in source units. Crops follow actual reviewed
landmarks; this script never infers five fingers from skeleton names.
"""
import argparse
import hashlib
import json
import math
from pathlib import Path
import sys

import bpy
from mathutils import Vector


def digest(path):return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def main():
    argv=sys.argv[sys.argv.index('--')+1:]
    ap=argparse.ArgumentParser();ap.add_argument('model',type=Path);ap.add_argument('out',type=Path)
    ap.add_argument('--expected-sha256');ap.add_argument('--crops',type=Path);ap.add_argument('--crops-only',action='store_true')
    args=ap.parse_args(argv);args.out.mkdir(parents=True,exist_ok=True)
    before=digest(args.model)
    if args.expected_sha256:assert before==args.expected_sha256
    bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
    bpy.ops.import_scene.gltf(filepath=str(args.model.resolve()))
    imported=list(bpy.context.scene.objects)
    for obj in imported:
        if obj.animation_data:obj.animation_data_clear()
        if obj.type=='ARMATURE':obj.data.pose_position='REST'
    bpy.context.view_layer.update()
    meshes=[o for o in imported if o.type=='MESH']
    assert meshes,'No imported mesh to inspect'
    points=[o.matrix_world@Vector(corner) for o in meshes for corner in o.bound_box]
    lo=Vector([min(p[d] for p in points) for d in range(3)])
    hi=Vector([max(p[d] for p in points) for d in range(3)])
    center=(lo+hi)/2;height=hi.z-lo.z
    assert height>0
    scene=bpy.context.scene
    scene.render.engine='BLENDER_EEVEE_NEXT'
    scene.render.resolution_percentage=100
    scene.render.image_settings.file_format='PNG'
    scene.render.film_transparent=False
    scene.world.use_nodes=True
    background=scene.world.node_tree.nodes.get('Background')
    background.inputs['Color'].default_value=(.07,.09,.13,1)
    background.inputs['Strength'].default_value=.6
    scene.view_settings.view_transform='Standard'
    scene.view_settings.exposure=0;scene.view_settings.gamma=1
    def area(name,offset,energy,size):
        data=bpy.data.lights.new(name,'AREA');data.energy=energy*height*height/4;data.shape='DISK';data.size=size*height
        obj=bpy.data.objects.new(name,data);scene.collection.objects.link(obj);obj.location=center+Vector(offset)*height
        obj.rotation_euler=(center-obj.location).to_track_quat('-Z','Y').to_euler()
    area('Key',(-2,-3,3),1200,2.5);area('Fill',(3,-1,1.5),700,2.5);area('Rim',(0,3,2.5),1100,2)
    camera_data=bpy.data.cameras.new('ReviewCamera');camera=bpy.data.objects.new('ReviewCamera',camera_data);scene.collection.objects.link(camera)
    camera_data.type='ORTHO';camera_data.clip_start=max(height/10000,.00001);camera_data.clip_end=height*100
    scene.camera=camera
    manifest={'source':str(args.model.resolve()),'sha256':before,'renderer':'Blender4.3 Eevee, actual imported materials/geometry, rest pose, no source write','anatomy_status':'Identification evidence only; fingers/knees need actual rendered inspection.','blender_world_bounds':[list(lo),list(hi)],'coordinate_mapping':'center_gltf [x,y,z] maps to Blender [x,-z,y]','views':[]}
    prior_path=args.out/'render-manifest.json'
    if args.crops_only and prior_path.exists():
        manifest=json.loads(prior_path.read_text());assert manifest['sha256']==before
    def capture(name,angle,target,span=None,res=(900,1100),elevation=4):
        angle=math.radians(angle);elevation=math.radians(elevation)
        direction=Vector((math.sin(angle)*math.cos(elevation),-math.cos(angle)*math.cos(elevation),math.sin(elevation)))
        camera.location=target+direction*height*5
        camera.rotation_euler=(target-camera.location).to_track_quat('-Z','Y').to_euler()
        scene.render.resolution_x,scene.render.resolution_y=res
        if span is None:
            rotation=camera.rotation_euler.to_matrix();right=rotation@Vector((1,0,0));up=rotation@Vector((0,1,0))
            xs=[(p-target).dot(right) for p in points];ys=[(p-target).dot(up) for p in points]
            span=max(max(ys)-min(ys),(max(xs)-min(xs))/(res[0]/res[1]))*1.12
        camera_data.ortho_scale=span
        path=args.out/(name+'.png');scene.render.filepath=str(path.resolve());bpy.ops.render.render(write_still=True)
        manifest['views'].append({'name':name,'angle_degrees':math.degrees(angle),'target_blender':list(target),'vertical_span':span,'path':str(path.resolve()),'sha256':digest(path)})
        (args.out/'render-manifest.json').write_text(json.dumps(manifest,indent=2)+'\n')
        print(json.dumps({'rendered':name,'path':str(path)}),flush=True)
    if not args.crops_only:
        for name,angle in [('front',0),('back',180),('right',90),('left',-90),('front_three_quarter',35),('rear_three_quarter',145)]:capture(name,angle,center)
    if args.crops:
        for item in json.loads(args.crops.read_text()):
            x,y,z=item['center_gltf'];capture(item['name'],item['angle'],Vector((x,-z,y)),span=item['span'],res=(1000,1000),elevation=item.get('elevation',0))
    assert digest(args.model)==before
    manifest['source_unchanged']=True
    (args.out/'render-manifest.json').write_text(json.dumps(manifest,indent=2)+'\n')
    print(json.dumps({'status':'RENDERED_FOR_SOURCE_IDENTIFICATION','source_sha256':before,'view_count':len(manifest['views']),'output':str(args.out)}),flush=True)


if __name__=='__main__':main()

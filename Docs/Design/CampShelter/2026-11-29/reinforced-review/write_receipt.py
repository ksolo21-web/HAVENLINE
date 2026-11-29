import hashlib, json, sys
from pathlib import Path
f=Path(sys.argv[1]); read=lambda n:json.loads((f/n).read_text())
glb=read('glb-readback.json'); clearance=read('doorway-clearance-readback.json'); tech=read('technical.json')
assert clearance['sha256']==glb['sha256']==tech['model_sha256']
assert len([m for m in glb['pbr_materials'] if m['embedded_emissive']])==1
assert glb['triangles']==tech['evaluated_triangles']
result={**glb,'source_sha256':tech['source_sha256'],'bounds_blender':tech['bounds_blender'],'entry_geometry_clearance':clearance,'renders':{p.name:hashlib.sha256(p.read_bytes()).hexdigest() for p in [*f.glob('view-*.png'),*f.glob('starter-*.png'),*f.glob('T11-*.jpg')]},'scope':'Isolated review candidate. Exact re-imported GLB software silhouettes/materials, no production integration, animation, device, or quality verdict.'}
(f/'candidate-receipt.json').write_text(json.dumps(result,indent=2)+'\n')
print(glb['sha256'],glb['triangles'],glb['primitive_count'],len(glb['images']),len(result['renders']),clearance['passed'])

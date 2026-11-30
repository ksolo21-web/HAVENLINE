#!/usr/bin/env python3
"""Read-only, source-specific lower-coat control membership on exact bind rows.

This writes a rigging mask and actual-geometry diagnostic overlays, never a GLB.
The RGB tests provide semantic seeds only; continuous on-surface distance fields
fill neutral texture detail and spread attachments without per-face label seams.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import sys
from types import SimpleNamespace
import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import dijkstra
from PIL import Image, ImageDraw, ImageFont

ROOT=Path(__file__).resolve().parent.parent
SKILL=Path('/home/agent/.codex/skills/remote-skills/skill-6a9d730d8f088191adfd4c13f733409d/scripts')
sys.path.insert(0,str(SKILL))
import render_glb as renderer

REPAIRED_HASH='fb5ad2c0146b768908c5829c7520c8eba19f11bdf00afe0f31b463f0fef85929'
SOURCE_HASH='a856ed67ed2244cce93b683efd9096f5d6323d45718c6a0df68b5c166ec83634'


def digest(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def smooth(x):
    x=np.clip(x,0,1)
    return x*x*(3-2*x)


def sample_texture(model):
    texture=model.tex.astype(float)/255
    uv=model.uv.astype(float)%1
    x=np.clip(uv[:,0]*texture.shape[1]-.5,0,texture.shape[1]-1)
    y=np.clip(uv[:,1]*texture.shape[0]-.5,0,texture.shape[0]-1)
    ix=x.astype(int);iy=y.astype(int);fx=x-ix;fy=y-iy
    jx=np.minimum(ix+1,texture.shape[1]-1);jy=np.minimum(iy+1,texture.shape[0]-1)
    return ((1-fy)[:,None]*((1-fx)[:,None]*texture[iy,ix]+fx[:,None]*texture[iy,jx])
            +fy[:,None]*((1-fx)[:,None]*texture[jy,ix]+fx[:,None]*texture[jy,jx]))


def render_overlays(model,original_to_unique,control,out):
    os.environ['RIG_CRITIC_RASTER_LIBRARY']=str(ROOT/'pipeline_tools/source_identity_raster.so')
    original=np.zeros(len(model.pos));valid=original_to_unique>=0
    original[valid]=control[original_to_unique[valid]]
    gradient=(np.array([.16,.19,.22])[None,:]*(1-np.linspace(0,1,256)[:,None])
              +np.array([.10,1.0,.35])[None,:]*np.linspace(0,1,256)[:,None])
    proxy=SimpleNamespace(path=model.path,faces=model.faces,norm=model.norm,
                          uv=np.column_stack(((original*255+.5)/256,np.full(len(original),.5))),
                          tex=np.round(gradient[None,:,:]*255).astype(np.uint8),pose=model.pose)
    files=[]
    for name,angle in [('front',0),('left',90),('back',180),('right',-90)]:
        kw=dict(angle=angle,elevation=0,size=(1100,1050),center=np.array([0,.015,0]),span=.63)
        src=renderer.render(model,out/f'coat_{name}_source.png',caption=f'Actual A lower coat | {name} | frozen geometry',**kw)
        mask=renderer.render(proxy,out/f'coat_{name}_field.png',caption=f'Coat control field | {name} | green = full support',**kw)
        overlay=Image.blend(src,mask,.60);draw=ImageDraw.Draw(overlay)
        draw.rectangle((0,0,1100,48),fill='#121a25')
        font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',20)
        draw.text((16,12),f'Actual A | {name} | green = hem control; belt/trousers excluded',font=font,fill='#eef3fa')
        path=out/f'coat_{name}_overlay.png';overlay.save(path);files.append(path)
    kw=dict(angle=0,elevation=0,size=(1000,1100),center=np.array([0,0,0]),span=2.2)
    src=renderer.render(model,out/'full_front_source.png',caption='Actual source geometry | full front',**kw)
    mask=renderer.render(proxy,out/'full_front_field.png',caption='Hem control field | full front',**kw)
    full=Image.blend(src,mask,.60);draw=ImageDraw.Draw(full)
    draw.rectangle((0,0,1000,48),fill='#121a25')
    font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',20)
    draw.text((16,12),'Actual A | full front | green = lower-coat support',font=font,fill='#eef3fa')
    full.save(out/'full_front_overlay.png');files.append(out/'full_front_overlay.png')
    renderer.sheet(files[:4],out/'coat_mask_four_views.jpg',columns=2,thumb=(660,630))
    return [str(p.relative_to(ROOT)) for p in files]


def main():
    ap=argparse.ArgumentParser()
    ap.add_argument('--glb',type=Path,default=ROOT/'local_rig/hand_repair_candidate_v02.glb')
    ap.add_argument('--bind',type=Path,default=ROOT/'local_rig/repaired_rig_v02/bind_mesh.npz')
    ap.add_argument('--out',type=Path,default=ROOT/'evidence/garment_fit')
    ap.add_argument('--render',action='store_true')
    args=ap.parse_args();out=args.out.resolve();out.mkdir(parents=True,exist_ok=True)
    assert digest(args.glb)==REPAIRED_HASH
    model=renderer.GLB(args.glb);bind=np.load(args.bind)
    p=bind['positions'];tri=bind['triangles'];mapping=bind['original_to_unique'];ref=bind['referenced_original'];n=len(p)
    assert np.array_equal(p[mapping[model.faces]],model.pos[model.faces])
    assert np.array_equal(tri,mapping[model.faces])
    corner_color=sample_texture(model)
    rgb=np.zeros((n,3));counts=np.zeros(n)
    np.add.at(rgb,mapping[ref],corner_color[ref]);np.add.at(counts,mapping[ref],1)
    rgb/=counts[:,None]
    edges=np.unique(np.sort(np.concatenate([tri[:,[0,1]],tri[:,[1,2]],tri[:,[2,0]]]),axis=1),axis=0)
    domain=(np.abs(p[:,0])<.30)&(p[:,1]>-.16)&(p[:,1]<.135)&(np.abs(p[:,2])<.25)
    ids=np.flatnonzero(domain);inverse=np.full(n,-1);inverse[ids]=np.arange(len(ids));e=edges[domain[edges].all(1)]
    a=inverse[e[:,0]];b=inverse[e[:,1]]
    lengths=np.linalg.norm(p[e[:,0]].astype(float)-p[e[:,1]],axis=1)
    adjacency=coo_matrix((np.ones(len(a)*2),(np.r_[a,b],np.r_[b,a])),shape=(len(ids),len(ids))).tocsr()
    degree=np.asarray(adjacency.sum(1)).ravel()
    r,g,blue=rgb.T
    radial=np.sqrt((p[:,0]/.25)**2+(p[:,2]/.18)**2)
    # These thresholds describe this source atlas, not a universal cloth rule.
    blue_coat=(blue>.12)&(r<.18*blue)&(g>.27*blue)&(g<.82*blue)
    orange_coat=(r>.28)&(g<.59*r)&(blue<.24*r)&(p[:,1]<.035)
    raw_coat=(blue_coat|orange_coat)&(radial>.74)
    navy_pants=(blue>.025)&(r>.25*blue)&(blue>1.4*r)&(g>.30*blue)&(g<.85*blue)&(blue<.43)
    belt_brown=(p[:,1]>.020)&(r>.12)&(r>1.15*g)&(g>1.3*blue)&(g>.40*r)
    belt_metal=(np.abs(p[:,0])<.070)&(p[:,1]>.045)&(p[:,2]>.170)&(rgb.max(1)-rgb.min(1)<.16)&(rgb.max(1)>.18)
    inner_pants=(radial<.70)&(p[:,1]<.025)
    coat_score=(4*raw_coat[ids].astype(float)+adjacency@raw_coat[ids].astype(float))/(4+degree)
    pants_score=(4*navy_pants[ids].astype(float)+adjacency@navy_pants[ids].astype(float))/(4+degree)
    coat_seed=raw_coat[ids]&(coat_score>=.80)
    pants_seed=(navy_pants[ids]&(pants_score>=.80))|inner_pants[ids]
    protected=(p[ids,1]>=.13)|(p[ids,1]<=-.145)|belt_brown[ids]|belt_metal[ids]
    coat_seed&=~(pants_seed|protected)
    fixed=coat_seed|pants_seed|protected;free=~fixed
    # This closed source fuses the inner hem return into trouser surfaces.
    # Spread the attachment across source-surface distance on the coat side,
    # while keeping every observed trouser/belt protection seed exactly zero.
    # A direct binary color mask caused 1.0 jumps across 6.5 mm return edges.
    metric=coo_matrix((np.r_[lengths,lengths],(np.r_[a,b],np.r_[b,a])),shape=adjacency.shape).tocsr()
    distance_coat=dijkstra(metric,directed=False,indices=np.flatnonzero(coat_seed),min_only=True)
    distance_fixed=dijkstra(metric,directed=False,indices=np.flatnonzero(pants_seed|protected),min_only=True)
    assert np.isfinite(distance_coat).all() and np.isfinite(distance_fixed).all()
    membership=np.zeros(n);membership[ids]=smooth((distance_fixed-distance_coat)/.030)
    vertical=1-smooth((p[:,1]-.035)/.095)
    control=(membership*vertical).astype(np.float32)
    control[~domain]=0
    zero_ids=ids[pants_seed|protected]
    assert np.all(control[zero_ids]==0)
    assert np.isfinite(control).all() and control.min()>=0 and control.max()<=1
    assert np.max(control[p[:,1]>=.13])==0 and np.max(control[p[:,1]<-.16])==0
    npz=out/'coat_hem_control_mask.npz'
    np.savez_compressed(npz,positions=p,control_weight=control,coat_membership=membership.astype(np.float32),
                        vertical_fade=vertical.astype(np.float32),original_to_unique=mapping,
                        coat_seed_welded_ids=ids[coat_seed],pants_seed_welded_ids=ids[pants_seed],
                        protected_welded_ids=ids[protected],sampled_rgb=rgb.astype(np.float32),
                        domain_welded_ids=ids,distance_to_coat_seeds=distance_coat.astype(np.float32),
                        distance_to_fixed_seeds=distance_fixed.astype(np.float32))
    active=control>0;delta=np.abs(control[edges[:,0]]-control[edges[:,1]])
    worst=np.argsort(delta)[-12:][::-1]
    witnesses=[]
    for fi in [83107,94267,67981,67759,98485,99177]:
        vertex_ids=model.faces[fi];wids=mapping[vertex_ids]
        witnesses.append({'candidate_face_id':fi,'original_vertex_rows':vertex_ids.tolist(),'welded_rows':wids.tolist(),
                          'rest_positions':p[wids].tolist(),'control_weight':control[wids].tolist(),
                          'sampled_rgb':rgb[wids].tolist()})
    report={'status':'BUILDER_MASK_READY_PENDING_OVERLAY_REVIEW_AND_POSED_RETEST','role':'builder support, not rig approval',
            'repaired_geometry_sha256':REPAIRED_HASH,'source_sha256':SOURCE_HASH,'bind_path':str(args.bind),
            'mask_sha256':digest(npz),'contract':'positions[N,3] exact binder order; control_weight[N] total hem fraction in[0,1]. Root splits into local Hips-parented translation controls.',
            'welded_rows':n,'nonzero_rows':int(active.sum()),'full_support_rows':int((control==1).sum()),
            'nonzero_bounds':[p[active].min(0).tolist(),p[active].max(0).tolist()],
            'semantic_seed_counts':{'coat':int(coat_seed.sum()),'pants':int(pants_seed.sum()),'protected':int(protected.sum()),'interpolated':int(free.sum())},
            'method':'Actual original atlas bilinear RGB samples averaged across exact welded UV seams; local graph consensus gives blue/orange coat and navy trouser seeds. Brown belt, metal buckle and upper/lower regions are fixed0. Two multi-source shortest surface-edge distances define coat-side membership: smoothstep((distance_to_fixed-distance_to_coat)/0.030). A common vertical envelope then fades toward fixed upper coat. No per-face discontinuity or geometry edit.',
            'inner_return_transition':{'width_source_units':.030,'side':'within the coat side of the semantic surface-distance boundary; trouser/belt seeds remain exactly zero','limitation':'A large corrective offset can still stretch the connected return surface. Actual posed strain/collision checks remain mandatory.'},
            'vertical_envelope':{'full_below_y':.035,'zero_at_or_above_y':.13,'interpolation':'C1 smoothstep'},
            'zero_region_checks':{'belt_and_protected_seed_max':float(control[ids[protected]].max()),'pants_seed_max':float(control[ids[pants_seed]].max()),'y_at_or_above_013_max':float(control[p[:,1]>=.13].max()),'knees_boots_below_minus016_max':float(control[p[:,1]<-.16].max())},
            'failing_coat_face_controls':witnesses,
            'max_adjacent_weight_jump':float(delta.max()),
            'max_edge_weight_change_per_source_unit':float(np.max(delta/np.maximum(np.linalg.norm(p[edges[:,0]].astype(float)-p[edges[:,1]],axis=1),1e-12))),
            'largest_edge_weight_differences':[{'welded_edge':edges[i].tolist(),'rest_positions':p[edges[i]].tolist(),'edge_length':float(np.linalg.norm(p[edges[i,0]]-p[edges[i,1]])),'weight_difference':float(delta[i])} for i in worst],
            'limits':['This source has one connected coat/trouser surface in the lower torso; connectivity alone cannot assign garment semantics.','Color tests are source-specific semantic seeds, not a material-ID proof. Overlay inspection must confirm uncertain inner-hem transitions.','No geometry, UV, material, image, skin or motion is changed. The mask is not proof of clearance in motion.'],
            'renders':[]}
    if args.render:report['renders']=render_overlays(model,mapping,control,out)
    assert digest(args.glb)==REPAIRED_HASH
    (out/'coat_hem_mask_report.json').write_text(json.dumps(report,indent=2)+'\n')
    print(json.dumps({k:report[k] for k in ['mask_sha256','welded_rows','nonzero_rows','full_support_rows','semantic_seed_counts','zero_region_checks','failing_coat_face_controls']}),flush=True)


if __name__=='__main__':
    main()

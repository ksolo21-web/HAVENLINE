#!/usr/bin/env python3
"""Source-traceable thumb sections, branch boundary and pronation sign analysis.

This reads the exact source and frozen rig. It creates evidence and proposed
branch coordinates only; no geometry, weights, joint pivots or motion changes.
"""
from pathlib import Path
import copy,json,sys
import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from scipy.spatial.transform import Rotation as R
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt

ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'pipeline_tools'))
from fit_source_anatomy import Surface
from fit_thumb_motion import GLB,sha


def inside(point,segments):
    point=np.asarray(point);seg=np.asarray(segments)[:,:,1:]
    a,b=seg[:,0],seg[:,1]
    vertical=(a[:,1]>point[1])!=(b[:,1]>point[1])
    xx=a[:,0]+(point[1]-a[:,1])*(b[:,0]-a[:,0])/np.where(np.abs(b[:,1]-a[:,1])>1e-30,b[:,1]-a[:,1],1.)
    return bool(np.count_nonzero(vertical&(xx>point[0]))%2)


def section_geometry(row,basis,origin,surface):
    seg=np.asarray(row['segments']);length=np.linalg.norm(seg[:,1]-seg[:,0],axis=1)
    c=np.asarray(row['center']);a,b=seg[:,0,1:]-c[1:],seg[:,1,1:]-c[1:]
    second=(np.einsum('ni,nj->nij',a,a)+np.einsum('ni,nj->nij',b,b))/3
    second+=(np.einsum('ni,nj->nij',a,b)+np.einsum('ni,nj->nij',b,a))/6
    cov=np.average(second,axis=0,weights=length);values,vectors=np.linalg.eigh(cov)
    pts=seg.reshape(-1,3);projected=(pts[:,1:]-c[1:])@vectors
    diam=np.ptp(projected,axis=0)
    extrema={}
    for label,which in [('palmar',int(np.argmin(pts[:,2]))),('dorsal',int(np.argmax(pts[:,2])))]:
        # basis v is opposite the fitted palmar direction by construction.
        segment_index,endpoint=divmod(which,2)
        face_id=int(row['face_ids'][segment_index]);bary=np.asarray(row['barycentric_endpoints'][segment_index][endpoint])
        point=pts[which]@basis.T+origin
        tri=surface.vertices[surface.faces[face_id]]
        normal=np.cross(tri[1]-tri[0],tri[2]-tri[0]);normal/=np.linalg.norm(normal)
        radial=point-(c@basis.T+origin)
        if normal@radial<0:normal=-normal
        extrema[label]={'positionM':point.tolist(),'faceId':face_id,'vertexIds':surface.faces[face_id].tolist(),
                        'barycentric':bary.tolist(),'outwardGeometricNormal':normal.tolist()}
    segment_mid=seg.mean(1)
    sector=segment_mid[:,2]<=np.quantile(segment_mid[:,2],.25)
    triangles=surface.vertices[surface.faces[np.asarray(row['face_ids'])[sector]]]
    nn=np.cross(triangles[:,1]-triangles[:,0],triangles[:,2]-triangles[:,0]);nn/=np.linalg.norm(nn,axis=1,keepdims=True)
    radial=(segment_mid[sector]-c)@basis.T
    nn=np.where((np.einsum('ij,ij->i',nn,radial)<0)[:,None],-nn,nn)
    mean_normal=np.average(nn,axis=0,weights=length[sector]);mean_normal/=np.linalg.norm(mean_normal)
    return {'centerWorldM':(c@basis.T+origin).tolist(),'centerOffsetFromFittedAxisM':float(np.linalg.norm(c[1:])),
            'principalDiametersM':diam.tolist(),'principalDiameterRatio':float(diam.max()/diam.min()),
            'boundaryPcaEigenvaluesM2':values.tolist(),'extrema':extrema,
            'palmarSectorPerimeterWeightedGeometricNormal':mean_normal.tolist(),
            'palmarSectorFaceIds':np.asarray(row['face_ids'])[sector].tolist()}


def main():
    out=ROOT/'evidence/rig_v05/thumb_anatomy_diagnosis';out.mkdir(parents=True,exist_ok=True)
    source=ROOT/'source/01a011c7-d13a-74a3-aff4-45e8890012d9.glb'
    candidate=ROOT/'local_rig/character1-slender-rig-v05.glb'
    landmarks_path=ROOT/'evidence/anatomy_fit/hand-landmarks-and-webs.json'
    surface=Surface(source);m=GLB(candidate);landmarks=json.loads(landmarks_path.read_text())
    names={n.get('name'):i for i,n in enumerate(m.j['nodes'])if n.get('name')}
    clips={a['name']:i for i,a in enumerate(m.j['animations'])}
    joint_names=[m.j['nodes'][n]['name']for n in m.skin['joints']]
    unique,inv=np.unique(m.pos,axis=0,return_inverse=True)
    triangles=inv[m.faces]
    edges=np.unique(np.sort(np.concatenate([triangles[:,[0,1]],triangles[:,[1,2]],triangles[:,[2,0]]]),axis=1),axis=0)
    all_side=[];arrays={};plot_rows=[]
    for side,sg in [('L',1),('R',-1)]:
        joints=landmarks['hands'][side]['digits']['thumb']['joints'];origin=np.array(joints['CMC']['position'])
        axis=np.array(joints['tip']['position'])-origin;axis/=np.linalg.norm(axis)
        mc_axis=np.array(joints['MCP']['position'])-origin;mc_axis/=np.linalg.norm(mc_axis)
        u=np.array(joints['CMC']['rest_frame']['positive_flexion_axis_world']);u-=axis*(axis@u);u/=np.linalg.norm(u)
        v=np.cross(axis,u);basis=np.stack([axis,u,v],axis=1)
        transformed=copy.copy(surface);transformed.vertices=(surface.vertices-origin)@basis
        transformed.triangles=transformed.vertices[transformed.faces]
        middle=landmarks['hands'][side]['digits']['middle']['joints']
        pm=np.array(middle['MCP']['position']);direction=np.array(middle['tip']['position'])-pm;direction/=np.linalg.norm(direction)
        def at(station,retain=False):
            rows=transformed.section(0,station)
            palm_ref=pm+direction*((station-(pm-origin)@axis)/(direction@axis))
            reference=(palm_ref-origin)@basis
            thumb_ids=[i for i,r in enumerate(rows)if inside([0,0],r['segments'])]
            palm_ids=[i for i,r in enumerate(rows)if inside(reference[1:],r['segments'])]
            valid=len(thumb_ids)==1 and len(palm_ids)==1
            separated=valid and thumb_ids[0]!=palm_ids[0]
            result={'stationM':float(station),'thumbAxisContainingContours':thumb_ids,'middleCenterlineContainingContours':palm_ids,
                    'classificationValid':valid,'separateThumbContour':bool(separated),'middleReferenceWorldM':palm_ref.tolist()}
            if retain:
                result['contours']=rows
                if len(thumb_ids)==1:result['thumbContourGeometry']=section_geometry(rows[thumb_ids[0]],basis,origin,surface)
            return result
        samples=[at(float(t))for t in np.arange(.015,.086,.001)]
        last_shared=max(i for i,r in enumerate(samples)if r['classificationValid']and not r['separateThumbContour'])
        assert last_shared+1<len(samples)and samples[last_shared+1]['separateThumbContour']
        lo,hi=samples[last_shared]['stationM'],samples[last_shared+1]['stationM']
        for _ in range(14):
            mid=(lo+hi)/2;r=at(mid)
            if not r['classificationValid']:raise ValueError(('Ambiguous boundary',side,mid,r))
            if r['separateThumbContour']:hi=mid
            else:lo=mid
        cut=hi+.0005
        station=(unique-origin)@axis
        eligible=station>=cut
        e=edges[eligible[edges].all(1)]
        graph=coo_matrix((np.ones(len(e)*2),(np.r_[e[:,0],e[:,1]],np.r_[e[:,1],e[:,0]])),shape=(len(unique),len(unique)))
        _,labels=connected_components(graph,directed=False)
        tip=int(joints['tip']['vertex_id']);tipw=inv[tip]
        branch=eligible&(labels==labels[tipw])
        branch_rows=branch[inv]
        mc=float((np.array(joints['MCP']['position'])-origin)@axis)
        ip=float((np.array(joints['IP']['position'])-origin)@axis)
        # A proposed scalar only: zero off the connected thumb branch, linear
        # from its measured neck to the existing IP station on the shaft.
        proposed=np.where(branch,np.clip((station-cut)/(ip-cut),0,1),0.)
        arrays[f'{side}_shaft_component_rows']=branch_rows
        arrays[f'{side}_longitudinal_station_m']=station[inv]
        arrays[f'{side}_proposed_mcp_fraction']=proposed[inv]
        witness_faces=[79021,84341,85125,177352] if side=='L' else [105238,107752,105628,106887]
        witness_records=[]
        for fi in witness_faces:
            rows=m.faces[fi];points=m.pos[rows];q=(points-origin)@basis
            old_b=np.clip((q[:,0]-mc+.014)/.028,0,1);old_b=old_b*old_b*(3-2*old_b)
            witness_records.append({'faceId':fi,'vertexIds':rows.tolist(),'restPositionsM':points.tolist(),
                'longitudinalStationM':q[:,0].tolist(),'distanceFromFittedAxisM':np.linalg.norm(q[:,1:],axis=1).tolist(),
                'inConnectedDistalThumbBranch':branch_rows[rows].tolist(),'currentProjectionMcpFraction':old_b.tolist(),
                'proposedBranchMcpFraction':proposed[inv[rows]].tolist(),
                'frozenWeightsPerVertex':[{joint_names[j]:float(w)for j,w in zip(m.joints[r],m.weights[r])if w>0}for r in rows]})
        retained=[at(t,True)for t in [mc,lo-.0005,cut,.06,ip,.08]]
        # Source-derived pad normal from the isolated proximal-shaft section.
        shaft_geometry=at(.06,True)['thumbContourGeometry']
        pad_record=shaft_geometry['extrema']['palmar']
        pad=np.array(shaft_geometry['palmarSectorPerimeterWeightedGeometricNormal'])
        source_palm_direction=pm-np.array(shaft_geometry['centerWorldM'])
        source_palm_direction-=mc_axis*(source_palm_direction@mc_axis)
        source_palm_direction/=np.linalg.norm(source_palm_direction)
        derivative=float(np.cross(mc_axis,pad)@source_palm_direction)
        anatomical_sign=1 if derivative>0 else -1
        max_radius=max(float(np.linalg.norm(np.cross(np.array(joints[k]['position'])-origin,mc_axis)))for k in ['IP','tip'])
        bounded_angle=np.radians(25.)
        centerline_shift_bound=2*max_radius*np.sin(bounded_angle/2)
        pronation=[]
        for time,target in [(5.75,'index'),(6.85,'little')]:
            worlds=m.globals(clips['HandRanges'],time)
            h=worlds[names['Hand.'+side]]
            thumb=worlds[names['Thumb1.'+side]]
            world_axis=thumb[:3,:3]@mc_axis;world_axis/=np.linalg.norm(world_axis)
            world_pad=thumb[:3,:3]@pad
            thumb_point=np.r_[np.array(pad_record['positionM']),1.]
            skinmat=thumb@m.ibm[m.skin['joints'].index(names['Thumb1.'+side])]
            world_point=(skinmat@thumb_point)[:3]
            posed,posed_normals=m.pose(clips['HandRanges'],time)
            pad_ids=np.asarray(pad_record['vertexIds']);pad_bary=np.asarray(pad_record['barycentric'])
            actual_pad_point=pad_bary@posed[pad_ids]
            actual_pad_normal=pad_bary@posed_normals[pad_ids];actual_pad_normal/=np.linalg.norm(actual_pad_normal)
            targets=[]
            for station_name in ['MCP','DIP','tip']:
                item=landmarks['hands'][side]['digits'][target]['joints'][station_name]
                target_point=np.array(item['position'])
                hn=m.skin['joints'].index(names['Hand.'+side]);world_target=(h@m.ibm[hn]@np.r_[target_point,1.])[:3]
                desired=world_target-world_point
                p=world_pad-world_axis*(world_pad@world_axis);p/=np.linalg.norm(p)
                d=desired-world_axis*(desired@world_axis);d/=np.linalg.norm(d)
                angle=float(np.arctan2(world_axis@np.cross(p,d),p@d))
                actual_desired=world_target-actual_pad_point
                aa=actual_pad_normal-world_axis*(actual_pad_normal@world_axis);aa/=np.linalg.norm(aa)
                dd=actual_desired-world_axis*(actual_desired@world_axis);dd/=np.linalg.norm(dd)
                actual_angle=float(np.arctan2(world_axis@np.cross(aa,dd),aa@dd))
                bounded=R.from_rotvec(world_axis*anatomical_sign*bounded_angle).apply(aa)
                targets.append({'station':station_name,'targetWorldM':world_target.tolist(),'rigidCmcPadFacingSignedAxialAngleRadians':angle,'rigidCmcDegrees':float(np.degrees(angle)),
                    'actualSkinnedPadFacingSignedAxialAngleRadians':actual_angle,'actualSkinnedDegrees':float(np.degrees(actual_angle)),
                    'currentProjectedPadFacingDot':float(aa@dd),'dotAfterSourceJustified25DegreePronation':float(bounded@dd)})
            pronation.append({'clip':'HandRanges','time':time,'targetDigit':target,'axisWorld':world_axis.tolist(),
                'sourcePadWitness':pad_record,'sourcePalmarSectorNormal':pad.tolist(),'rigidCmcPadNormalWorld':world_pad.tolist(),
                'actualSkinnedPadPointWorldM':actual_pad_point.tolist(),'actualSkinnedPadNormalWorld':actual_pad_normal.tolist(),'targets':targets})
        result={'side':side,'projectionAxisCmcToTip':axis.tolist(),'measuredMetacarpalAxisCmcToMcp':mc_axis.tolist(),
            'angleBetweenProjectionAndMetacarpalAxesDegrees':float(np.degrees(np.arccos(np.clip(axis@mc_axis,-1,1)))),
            'mcpProjectionStationM':mc,'ipProjectionStationM':ip,'currentMcpRampBeginM':mc-.014,'currentMcpRampEndM':mc+.014,
            'lastConnectedContourBracketM':[lo,hi],'branchCutStationM':cut,'branchWeldedVertices':int(branch.sum()),'branchAccessorRows':int(branch_rows.sum()),
            'branchBoundsM':[unique[branch].min(0).tolist(),unique[branch].max(0).tolist()],
            'proposedMcpRamp':'Zero outside the connected distal thumb branch; linear from measured neck+0.5mm to existing IP station. Coordinate proposal only, no new skin approval.',
            'hiddenJointCaveat':'Existing CMC/MCP/IP longitudinal stations were explicit fitting assumptions; transverse source-ray evidence does not prove internal joint locations. No pivot is moved here.',
            'offMetacarpalAxisDistancesM':{key:float(np.linalg.norm(np.cross(np.array(joints[key]['position'])-origin,mc_axis)))for key in ['MCP','IP','tip']},
            'sourceJustifiedPronation':{'axis':mc_axis.tolist(),'sign':anatomical_sign,'basis':'Positive sign when derivative(axis cross measured palmar-sector normal) points toward the actual Middle centerline across the web. This is an anatomical mirror-direction check, not a fitted hidden joint limit.',
                'padFacingTowardPalmDerivative':derivative,'measuredPalmwardDirection':source_palm_direction.tolist(),
                'boundedDiagnosticAngleRadians':float(anatomical_sign*bounded_angle),'boundedAngleDegrees':float(anatomical_sign*25),
                'metacarpalCmcMcpCenterlineExactlyFixed':True,'maximumRigidIpTipCenterDisplacementBoundM':float(centerline_shift_bound),
                'warning':'The whole thumb chain is not collinear. Axial CMC rotation fixes CMC/MCP but can move off-axis IP/tip and change distal flexion direction. No claim of zero whole-thumb centerline displacement.'},
            'sectionSamples':samples,'retainedSections':retained,'contactWitnesses':witness_records,'pronationSignAnalysis':pronation}
        all_side.append(result);plot_rows.append((side,basis,origin,retained))
        print(json.dumps({k:result[k]for k in ['side','mcpProjectionStationM','lastConnectedContourBracketM','branchCutStationM','branchWeldedVertices','offMetacarpalAxisDistancesM']}),flush=True)
    np.savez_compressed(out/'branch-coordinate-proposal.npz',**arrays)
    report={'status':'SOURCE_GEOMETRY_DIAGNOSIS_NO_SKIN_OR_MOTION_APPROVAL','sourceSha256':sha(source),'candidateSha256':sha(candidate),
        'landmarkSha256':sha(landmarks_path),'codeSha256':sha(__file__),
        'sectionConnectivity':'Exact triangle-plane segments; endpoints rounded only to1e-7m for connecting contour adjacency, following the existing anatomy helper. Stored points and barycentrics remain unrounded.',
        'boundaryReference':'Contour containing the fitted thumb axis is compared with contour containing the measured Middle MCP-to-tip centerline extrapolated to the same plane. Both must be valid before split classification.',
        'sides':all_side,'coordinateProposalSha256':sha(out/'branch-coordinate-proposal.npz')}
    (out/'thumb-branch-analysis.json').write_text(json.dumps(report,indent=2)+'\n')
    fig,axes=plt.subplots(2,6,figsize=(19,7),constrained_layout=True)
    for ri,(side,basis,origin,sections)in enumerate(plot_rows):
        for ci,row in enumerate(sections):
            ax=axes[ri,ci]
            for idx,contour in enumerate(row['contours']):
                seg=np.asarray(contour['segments'])
                color='tab:orange'if idx in row['thumbAxisContainingContours']else'#999999'
                for line in seg:ax.plot(line[:,1]*1000,line[:,2]*1000,color=color,linewidth=.65)
            ax.scatter([0],[0],c='red',marker='+',s=35)
            ax.set_xlim(-55,55);ax.set_ylim(-45,45);ax.set_aspect('equal');ax.grid(alpha=.2)
            ax.set_title(f'{side} s={row["stationM"]*1000:.2f}mm\n'+('separate thumb'if row['separateThumbContour']else'joined palm/web'),fontsize=9)
            if ci==0:ax.set_ylabel('Dorsal coordinate (mm)')
            ax.set_xlabel('Transverse coordinate (mm)')
    fig.suptitle('Actual source triangle sections perpendicular to the existing CMC-to-tip weight axis\nRed + = fitted thumb axis; orange = its connected contour. Large common palm contour is clipped by plot limits.',fontsize=12)
    fig.savefig(out/'thumb-cross-sections.png',dpi=150);plt.close(fig)


if __name__=='__main__':main()

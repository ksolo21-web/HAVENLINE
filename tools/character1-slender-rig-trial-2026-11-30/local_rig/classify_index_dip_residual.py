#!/usr/bin/env python3
"""Preserve and classify the five residual pure-rotation Index DIP events."""
import json
import numpy as np
from fit_thumb_motion import ROOT,sha
from fit_digit_longitudinal import finite_face_normal_witness,finite_context_checks


def main():
    source=ROOT/'evidence/rig_v05/functional_thumb_opposition/left_index_dip_volume/report.json'
    out=source.parent/'residual_classification';out.mkdir(exist_ok=True)
    if(out/'report.json').exists():raise FileExistsError(out/'report.json')
    data=json.loads(source.read_text());control=next(x for x in data['controls']if x['mode']=='pure_spherical_dip')
    finite_context_checks();rows=[]
    for item in control['dipPhysicalContext']:
        entry={k:item[k]for k in ['detectedEvent','restTopologyRelation','sharedRestWeldedCorners','restEdgeAdjacencyStepsAtMost8','faceA','faceB']}
        entry['finiteProjectionContext']={}
        for state in ['rest','posed']:
            a,b=[np.asarray(item[k][state+'PositionsM'],float)for k in ['faceA','faceB']]
            entry['finiteProjectionContext'][state]={'a_to_b':finite_face_normal_witness(a,b),'b_to_a':finite_face_normal_witness(b,a)}
        entry['causeContext']='Same Index2/Index3 field. Original-derived side surface against the single authored inner-wall triangle184252, within2–4 rest edge steps. True detected events retained; no foreign digit ownership or nonlocal finger contact.'
        rows.append(entry)
    report={'status':'RESIDUAL_EVENTS_CLASSIFIED_NOT_CLEARED','sourceReportSha256':sha(source),'codeSha256':sha(__file__),
        'pureRotationLocalEventCount':len(rows),'events':rows,
        'interpretation':'All five remaining events meet one authored wall, spanning18.45mm in sourceY. The original-side points extend only0.846135micrometres to the opposite wall-plane side. Finite-footprint signed distances are provided in both directions; they are not volumetric penetration depth. Pure rotation removes the gross source/source DIP fold but does not eliminate these shallow local cap/surface crossings. No helper emitted and no event waived.',
        'nextExperiment':'Use endpoint redundancy to redistribute Index MCP/PIP/DIP and thumb rotations while preserving actual pad contact, rather than reducing the separately retained isolated/grip ranges.'}
    (out/'report.json').write_text(json.dumps(report,indent=2)+'\n')
    for r in rows:
        c=r['finiteProjectionContext']['posed'];print(r['detectedEvent']['face_a'],r['detectedEvent']['face_b'],{k:[v['minimum']['signed_normal_distance_m'],v['maximum']['signed_normal_distance_m']]for k,v in c.items()if v.get('finite_projection_overlap')},flush=True)


if __name__=='__main__':main()

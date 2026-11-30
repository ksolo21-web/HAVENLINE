import sys, pathlib, hashlib, json, math
import numpy as np
from full_cycle import GLB, render, sheet

candidate = pathlib.Path(sys.argv[1])
out = pathlib.Path(sys.argv[2]); out.mkdir(parents=True, exist_ok=True)
m = GLB(candidate)
rest = m.pose()[0]
names = {n.get('name',str(i)): i for i,n in enumerate(m.j['nodes'])}
result = {'candidate': {'path': str(candidate.resolve()), 'sha256': hashlib.sha256(candidate.read_bytes()).hexdigest()}, 'clips': []}
for ai, a in enumerate(m.j['animations']):
    duration = m.duration(ai)
    ts = np.linspace(0,duration,math.ceil(duration*240)+1)
    dt = ts[1]-ts[0]
    globals_ = np.array([m.globals(ai,float(t)) for t in ts])
    poses = np.array([m.pose(ai,float(t))[0] for t in ts])
    velocities = np.diff(poses,axis=0)/dt
    jump = np.linalg.norm(velocities[-1]-velocities[0],axis=1)
    internal = np.linalg.norm(np.diff(velocities,axis=0),axis=2)
    k = int(np.argmax(np.linalg.norm(poses[-1]-poses[0],axis=1)))
    report = {'name': a['name'], 'sample_hz': 240, 'sample_count': len(ts),
       'endpoint_surface_max_m': float(np.linalg.norm(poses[-1]-poses[0],axis=1).max()),
       'endpoint_max_vertex': k,
       'endpoint_max_vertex_weights': {m.j['nodes'][m.skin['joints'][int(j)]]['name']:float(w) for j,w in zip(m.joints[k],m.weights[k]) if w>0},
       'max_join_velocity_change_m_s':float(jump.max()),
       'max_internal_adjacent_velocity_change_m_s':float(internal.max()),
       'bend_extrema': []}
    for side in ['L','R']:
      for part, chain in [('elbow',['UpperArm','Forearm','Hand']),('knee',['Thigh','Shin','Foot'])]:
        ids = [names[n+'.'+side] for n in chain]
        q = globals_[:,ids][:,:,:3,3]
        u,v = q[:,0]-q[:,1], q[:,2]-q[:,1]
        angles = 180-np.degrees(np.arccos(np.clip(np.sum(u*v,axis=1)/(np.linalg.norm(u,axis=1)*np.linalg.norm(v,axis=1)),-1,1)))
        imax = int(np.argmax(angles)); t = float(ts[imax])
        p,n = m.pose(ai,t)
        center = q[imax].mean(0); center[1] += .08
        span = .82 if part=='elbow' else 1.03
        paths=[]
        for title,az in [('front',0),('side',90 if side=='L' else -90)]:
            f=out/f'{a["name"]}_{part}_{side}_{title}.png'
            render(m,p,n,az,center,span,size=(640,720),label=f'{a["name"]} {part}.{side} max flex {angles[imax]:.2f} deg t={t:.6f}').save(f)
            paths.append(f)
        f=out/f'{a["name"]}_{part}_{side}_max_bend.jpg';sheet(paths,f,columns=2,thumb=(480,540))
        report['bend_extrema'].append({'part':part+'.'+side,'range_deg':[float(angles.min()),float(angles.max())],'maximum_time_s':t,'sheet':str(f)})
    result['clips'].append(report)
(out/'loop-and-bend.json').write_text(json.dumps(result,indent=2))
print(json.dumps(result,indent=2))

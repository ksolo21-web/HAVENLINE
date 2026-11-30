import json, sys
W='/workspace/c1-rig-test/handfix-loom/'
poses=json.load(open(W+'work/poses.json')); handle=json.load(open(W+'work/handle.json'))
spec=json.loads(sys.argv[1]); cfg={'poses':poses,'handle':handle}; cfg.update(spec)
json.dump(cfg,open(W+'godot/cfg.json','w'),indent=1); print('cfg ok',list(spec))

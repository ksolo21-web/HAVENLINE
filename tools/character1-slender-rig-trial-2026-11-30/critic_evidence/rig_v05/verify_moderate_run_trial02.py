"""Run the same independent contact method on trial02's frozen inputs."""
import hashlib
import verify_moderate_run as V

V.OUT=V.HERE/'moderate_run_trial_02';V.OUT.mkdir(exist_ok=True)
V.TRIAL=V.ROOT/'evidence/rig_v05/moderate_run_fit/trial_02'
V.KEYS=V.TRIAL/'motion-keys.npz'
V.SKIN=V.ROOT/'evidence/rig_v05/continuous_hip_field/weights.npz'
V.EXPECTED={
 V.MODEL:'52898b634f51a273c98962fef30e7dfc6099b4b64e40ce1ab7eb697cd67bc838',
 V.KEYS:'c0eb8731936c9bc3c7dfa70f69dc4b0176e91db0314af5cdb30fb2b2cd703c9f',
 V.SKIN:'ff0bb995b6da7f0c57cf249c29f905edf315a77cdb962efe1e85ac48fcc621a2',
}
for path,expected in V.EXPECTED.items():assert hashlib.sha256(path.read_bytes()).hexdigest()==expected,str(path)
V.main()

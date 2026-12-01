"""R pinky local weight nudge (v7): seam copies 8357/8358/8359 (same welded position) get joint slot of bone index 36
(RightHandPinky1) set to 0.5, the other three influences rescaled proportionally to sum 0.5. arrR_5 -> arrR_6."""
import sys, numpy as np
a = dict(np.load(sys.argv[1])); W = a['W'].copy(); J = a['J']
for v in (8357, 8358, 8359):
    k = int(np.where(J[v] == 36)[0][0]); o = [i for i in range(4) if i != k]
    W[v, o] *= 0.5 / W[v, o].sum(); W[v, k] = 0.5
a['W'] = W; np.savez(sys.argv[2], **a)

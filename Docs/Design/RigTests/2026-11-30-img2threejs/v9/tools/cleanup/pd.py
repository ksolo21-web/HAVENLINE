import sys,numpy as np;from PIL import Image
bg=np.array([0.55,0.6,0.66])*255
L=lambda p: np.asarray(Image.open(p).convert('RGB')).astype(int)
def bad(a,b,dl=40):
    m=(np.abs(a-bg).max(2)>12)|(np.abs(b-bg).max(2)>12); d=np.abs(a-b).max(2); return d>dl,m
ref=L(sys.argv[1])
for p in sys.argv[2:]:
    b,m=bad(L(p),ref); print(p, int(b.sum()), round(100*b.sum()/m.sum(),3))

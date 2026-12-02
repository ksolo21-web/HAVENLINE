import sys, numpy as np; from PIL import Image
bg=np.array([0.55,0.6,0.66])*255
L=lambda p: np.asarray(Image.open(p).convert('RGB')).astype(int)
def cvh(hp,cp,dl=40):
    a=L(hp); b=L(cp); m=(np.abs(a-bg).max(2)>12)|(np.abs(b-bg).max(2)>12); bad=(np.abs(a-b).max(2)>dl)&m
    return int(bad.sum()), int(m.sum()), 100*bad.sum()/m.sum()
if __name__=='__main__':
    for c in sys.argv[2:]:
        print(c, '%d/%d %.3f%%'%cvh(f'ref/{c}/hero_default.png', f'{sys.argv[1].replace("CELL",c)}'))

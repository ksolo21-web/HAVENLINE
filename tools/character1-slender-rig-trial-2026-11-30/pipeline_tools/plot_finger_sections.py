#!/usr/bin/env python3
"""Plot exact triangle-plane contours; no model edits or inferred silhouettes."""
import json
from pathlib import Path
import numpy as np
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
from matplotlib.collections import LineCollection
from fit_source_anatomy import Surface,ROOT,TASK


def main():
    source=Surface(ROOT/'source'/(TASK+'.glb'));out=ROOT/'evidence/anatomy_fit/overlays'
    out.mkdir(parents=True,exist_ok=True)
    fig,axes=plt.subplots(2,3,figsize=(15,7.5),constrained_layout=True)
    colors=['#4477aa','#cc6677','#228833','#aa3377','#66ccee']
    for row,(side,sign) in enumerate([('L',1),('R',-1)]):
        for col,station in enumerate([.790,.830,.845]):
            ax=axes[row,col]
            contours=[r for r in source.section(0,station*sign) if .35<r['center'][1]<.52 and r['center'][2]<.04]
            for i,r in enumerate(contours):
                seg=np.array(r['segments'])[:,:,[2,1]]
                ax.add_collection(LineCollection(seg,colors=colors[i%len(colors)],linewidths=1.8,label=f'connected contour {i+1}'))
            ax.set_xlim(-.12,.04);ax.set_ylim(.395,.49);ax.set_aspect('equal')
            ax.set_title(f'{side}: outward X = {station:.3f}; {len(contours)} contour(s)')
            ax.set_xlabel('Z (front +), original source units');ax.set_ylabel('Y (up), original source units')
            ax.grid(alpha=.22)
            for digit,z in [('little',-.098),('ring',-.064),('middle',-.027),('index',.007)]:
                ax.axvline(z,color='#999999',linewidth=.5,linestyle=':')
                ax.text(z,.398,digit,ha='center',va='bottom',fontsize=8)
    fig.suptitle('Source A: exact finger surface cross-sections\nColors identify connected contours; broad shared surface persists deep into the digits',fontsize=14)
    fig.savefig(out/'finger_cross_sections.png',dpi=160)
    fig.savefig(out/'finger_cross_sections.svg')
    print(json.dumps({'png':str(out/'finger_cross_sections.png'),'svg':str(out/'finger_cross_sections.svg')}))


if __name__=='__main__':main()

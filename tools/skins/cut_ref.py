# 사용자 참고 그림(도트 도미노 스킨 시트)에서 도미노 12개를 잘라 냄: 배경·그림자 지우고, 눈(점)은 둘레 색으로 메움
import sys
from PIL import Image
import numpy as np
from collections import deque
src=np.array(Image.open(sys.argv[1]).convert('RGB')).astype(int)
out=sys.argv[2]
cols={'none':(160,430),'fire':(478,765),'water':(800,1100),'elec':(1120,1435)}
rows={0:(168,418),1:(432,695),2:(704,1030)}
bg=np.array([16,15,30])
META={}
def comps(mask):
    H,W=mask.shape; lab=-np.ones((H,W),int); res=[]
    for y in range(H):
        for x in range(W):
            if mask[y,x] and lab[y,x]<0:
                q=[(y,x)]; lab[y,x]=len(res); pts=[]
                while q:
                    cy,cx=q.pop(); pts.append((cy,cx))
                    for dy,dx in((1,0),(-1,0),(0,1),(0,-1)):
                        yy,xx=cy+dy,cx+dx
                        if 0<=yy<H and 0<=xx<W and mask[yy,xx] and lab[yy,xx]<0:
                            lab[yy,xx]=len(res); q.append((yy,xx))
                res.append(pts)
    return res
for el,(x0,x1) in cols.items():
    for t,(y0,y1) in rows.items():
        a=src[y0:y1,x0:x1].copy(); H,W,_=a.shape
        d=np.abs(a-bg).sum(2); s=a.sum(2)
        shadow=(s>40)&(s<190)&(a[:,:,2]>a[:,:,0]+4)&(a[:,:,2]>a[:,:,1]+4); shadow[:int(H*0.7)]=False
        ok=(d<=45)|shadow
        isbg=np.zeros((H,W),bool); q=deque([(y,x) for x in range(W) for y in (0,H-1)]+[(y,x) for y in range(H) for x in (0,W-1)])
        while q:
            y,x=q.popleft()
            if isbg[y,x] or not ok[y,x]: continue
            isbg[y,x]=True
            for dy,dx in((1,0),(-1,0),(0,1),(0,-1)):
                yy,xx=y+dy,x+dx
                if 0<=yy<H and 0<=xx<W and not isbg[yy,xx]: q.append((yy,xx))
        dark=(s<120)&~isbg
        for pts in comps(dark):
            ys=[p[0] for p in pts]; xs=[p[1] for p in pts]
            bh=max(ys)-min(ys)+1; bw=max(xs)-min(xs)+1
            if 60<=len(pts)<=700 and 0.6<bh/bw<1.7 and 9<=bw<=32 and len(pts)>0.55*bh*bw:
                cy=(max(ys)+min(ys))/2; cx=(max(xs)+min(xs))/2; r=max(bh,bw)/2+3
                ring=[]
                for yy in range(int(cy-r-4),int(cy+r+5)):
                    for xx in range(int(cx-r-4),int(cx+r+5)):
                        if 0<=yy<H and 0<=xx<W and r<((yy-cy)**2+(xx-cx)**2)**0.5<=r+4 and not isbg[yy,xx]: ring.append(a[yy,xx])
                if ring:
                    m=np.median(np.array(ring),axis=0)
                    for yy in range(int(cy-r),int(cy+r+1)):
                        for xx in range(int(cx-r),int(cx+r+1)):
                            if 0<=yy<H and 0<=xx<W and ((yy-cy)**2+(xx-cx)**2)**0.5<=r and not isbg[yy,xx]: a[yy,xx]=m
        rgba=np.dstack([a,np.where(isbg,0,255)]).astype(np.uint8)
        im=Image.fromarray(rgba,'RGBA'); bb=im.getbbox(); im=im.crop(bb); im.save(f'{out}/{el}_{t}.png'); META[f'{el}_{t}']=[x0+bb[0],y0+bb[1]]

import json; json.dump(META,open(f'{out}/meta.json','w'))

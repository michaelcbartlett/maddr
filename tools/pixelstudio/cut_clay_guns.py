"""Cut clay gun sheets into one shared body plus barrel parts, with attach and muzzle points.

Each sheet holds six guns (two rows of three) on chroma green, all built on the same body. The guns
are aligned by the body's top-left, the body/barrel split is the first column where the shortest gun
stops matching the next one, and every barrel is cut from there to its tip.

Usage: python cut_clay_guns.py <set name> <sheet image> [<set name> <sheet image> ...]
Output: export/comfyui/clay-pilot/weapons/<set>/ (body.png, barrel-1..6.png, parts.json, check.png)
"""
from pathlib import Path
import json
import sys
import cv2
import numpy as np
from PIL import Image

ROOT=Path(__file__).resolve().parents[2]
OUT=ROOT/'export/comfyui/clay-pilot/weapons'


def keyed(path):
    rgb=np.asarray(Image.open(path).convert('RGB')).astype(np.int16)
    excess=rgb[...,1]-np.maximum(rgb[...,0],rgb[...,2])
    alpha=np.clip(1-(excess-25)/60,0,1)
    out=rgb.copy();out[...,1]=np.minimum(rgb[...,1],np.maximum(rgb[...,0],rgb[...,2]))   # despill
    return np.dstack([out,alpha*255]).astype(np.uint8)


def guns(rgba):
    """The six largest opaque pieces, row by row, left to right."""
    solid=(rgba[...,3]>128).astype(np.uint8)
    solid=cv2.morphologyEx(solid,cv2.MORPH_CLOSE,np.ones((9,9),np.uint8))   # bridge thin barrel joints
    count,labels,stats,_=cv2.connectedComponentsWithStats(solid,8)
    pieces=sorted(range(1,count),key=lambda i:-stats[i,cv2.CC_STAT_AREA])[:6]
    if len(pieces)<6:raise SystemExit(f'expected six guns, found {len(pieces)}')
    boxes=[tuple(int(v) for v in stats[i,:4]) for i in pieces]
    row_height=max(b[3] for b in boxes)
    boxes.sort(key=lambda b:(round(b[1]/row_height),b[0]))
    crops=[]
    for x,y,w,h in boxes:
        crop=rgba[y:y+h,x:x+w].copy()
        crops.append(crop)
    return crops


def split_column(short,longer,height):
    """First column where the shortest gun stops matching the next one: the end of the shared body."""
    width=min(short.shape[1],longer.shape[1])
    for x in range(width):
        a=short[:height,x].astype(int);b=longer[:height,x].astype(int)
        both=(a[:,3]>128)|(b[:,3]>128)
        if not both.any():continue
        differs=(np.abs(a[:,3]-b[:,3])>128)|(np.abs(a[:,:3]-b[:,:3]).max(axis=1)>70)
        if differs[both].mean()>.12:return x
    raise SystemExit('could not find where the barrels begin')


def tip(part):
    """Muzzle: middle of the rightmost opaque column."""
    ys,xs=np.where(part[...,3]>128);right=xs.max();rows=ys[xs>=right-2]
    return [int(right),int((rows.min()+rows.max())//2)]


def cut(name,path):
    rgba=keyed(path);crops=guns(rgba)
    height=max(c.shape[0] for c in crops)
    canvas=[np.zeros((height,max(c.shape[1] for c in crops),4),np.uint8) for _ in crops]
    for c,full in zip(crops,canvas):full[:c.shape[0],:c.shape[1]]=c   # aligned on the body's top-left
    split=split_column(canvas[0],canvas[1],height)
    # Body: the per-pixel median of all six (they share it), up to the split.
    body=np.median(np.stack([c[:,:split] for c in canvas]),axis=0).astype(np.uint8)
    body[...,3]=np.where(body[...,3]>=128,body[...,3],0)
    rows=np.where(canvas[1][:,split,3]>128)[0]
    attach=[split,int((rows.min()+rows.max())//2) if len(rows) else height//2]
    gx0,gy0=0,int(height*.55);grip=body[gy0:,:int(split*.5),3]>128
    gys,gxs=np.where(grip);grip_point=[int(gxs.mean()+gx0),int(gys.mean()+gy0)]
    out=OUT/name;out.mkdir(parents=True,exist_ok=True)
    Image.fromarray(body).save(out/'body.png')
    barrels=[]
    for i,c in enumerate(canvas,1):
        part=c[:,split:];used=np.where(part[...,3]>0)[1];end=int(used.max())+1 if len(used) else 1
        part=part[:,:end];Image.fromarray(part).save(out/f'barrel-{i}.png')
        muzzle=tip(part)
        barrels.append({'file':f'barrel-{i}.png','size':[int(part.shape[1]),int(part.shape[0])],
            'muzzle':[muzzle[0]+split,muzzle[1]],'length':int(end)})
    parts={'set':name,'source':str(Path(path).name),'units':'source pixels, origin at the gun top-left',
        'body':{'file':'body.png','size':[split,height],'attach':attach,'grip':grip_point},'barrels':barrels}
    (out/'parts.json').write_text(json.dumps(parts,indent=2),encoding='utf-8')
    # Reassembly check: body + each barrel over the original, with attach (red), grip (blue), muzzle (yellow).
    rows_out=[]
    for i,c in enumerate(canvas):
        bar=np.asarray(Image.open(out/f'barrel-{i+1}.png'));assembled=np.zeros_like(c)
        assembled[:,:split]=body;assembled[:bar.shape[0],split:split+bar.shape[1]]=bar
        diff=np.abs(assembled[...,:3].astype(int)-c[...,:3].astype(int)).max(axis=2)*(c[...,3]>128)
        tile=Image.new('RGB',(c.shape[1],height),(40,40,48));tile.paste(Image.fromarray(assembled),(0,0),Image.fromarray(assembled[...,3]))
        img=np.asarray(tile).copy()
        for (x,y),col in [(attach,(255,40,40)),(grip_point,(60,120,255)),(barrels[i]['muzzle'],(255,230,0))]:
            cv2.circle(img,(int(x),int(y)),6,col,2)
        rows_out.append(img)
        print(f'{name} gun {i+1}: length {c.shape[1]}px, reassembly mean colour error {diff[c[...,3]>128].mean():.1f}')
    width=max(r.shape[1] for r in rows_out);sheet=np.full((height*len(rows_out),width,3),30,np.uint8)
    for k,r in enumerate(rows_out):sheet[k*height:(k+1)*height,:r.shape[1]]=r
    Image.fromarray(sheet).save(out/'check.png')
    print(name,'split at',split,'attach',attach,'grip',grip_point)


if __name__=='__main__':
    args=sys.argv[1:]
    if not args or len(args)%2:raise SystemExit(__doc__)
    for name,path in zip(args[::2],args[1::2]):cut(name,path)

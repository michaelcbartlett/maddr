"""Stage clay pilot clips as native game sprites with MoGe normals, without activating them.

Writes godot/art/enemies/<kind>/ in the edited-clip format and lists the clips in art/enemies/edited.json.
Clay kinds are separate sprite variants (cop_clay, det_clay), so the live roster keeps its current art
until a kind is switched over.

Usage (ComfyUI Python, server running): python import_h3_clay_pilot.py
"""
import json
import math
import cv2
import numpy as np
from PIL import Image
import import_h3_enemies as enemies
from review_h3_modular_batch import DEFAULT_BATCH,load
import moge_normals

moge_normals.FRONT=True   # a few dozen quick normal jobs run ahead of the long pilot renders
R=enemies.R
# kind: {state: (clip id, frames, fps, loop, figure height in the source clip)}
# Clay runs at stop-motion 12 fps (every other source frame).
# Clay standard: stored at 2 texels per world pixel with soft anti-aliased edges, and drawn at half
# scale with linear filtering (EnemySheets.frame_density / soft). Same world size as pixel enemies,
# real detail on a 1080p screen. Pass 'density':1 or 'soft':False only for comparisons.
DENSITY=2
SOFT=True
# The H3 clay renders come out softly studio-lit: about 20% less contrast and 13% less saturation than the
# rest of the cast. A mild lift (around a dark pivot, so shadows stay deep) restores their punch.
GRADE={'contrast':1.18,'saturation':1.15,'pivot':0.3}
LOOP='loop'   # frames=LOOP: every other source frame up to the frame that best matches the first (a seamless cycle)
# Attacks keep one strike or shot; 'hits' are frame indices where the blow lands.
CLIPS={
 'cop_clay':{'height':80,'clips':{
  # The clay cop strides every ~1.17s, the pixel cop every 1.21s: same stride timing at 12 fps.
  'idle':('701',LOOP,12,True,500),'walk':('702',LOOP,12,True,500),
  'attack':('703',R(8,34,2),12,False,500),
  'death_melt':('710',R(0,102,2),12,False,330),       # radiation: clay slides off to a skeleton
  'death':('704',R(0,96,2),12,False,330),             # squish retake: tumbles back, red clay lump at the chest
  'death_poison':('706',R(0,104,2),12,False,330),     # sags and melts into a clay puddle
  'death_burnt':('708',R(0,108,2),12,False,330)},     # kiln-baked: chars, cracks and crumbles
  'hits':{'attack':[6]}},
 'det_clay':{'height':88,'clips':{
  # Stride timing matches the pixel detective (one stride cycle per 0.75s); his clay take strides every ~1.15s,
  # so it plays at 18 fps instead of 12 or his feet would skate at the same ground speed.
  'idle':('711',LOOP,12,True,500),'walk':('712',LOOP,18,True,500),
  'shoot':('713',R(14,22,2),12,False,500),
  'attack':('714',R(12,93,3),24,False,500)},   # aim pose bank: one frame per angle, chosen by aim_degrees
  'hits':{}},
 # The Doctor is shot on dark blue-grey (his grip tracking keys the green proxy), so he keys by distance to
 # that backdrop. Staged for lighting previews only; his real game art goes through the layered rig importer.
 'doctor_clay':{'height':92,   # ~1.15x the 80px cop, like the pixel Doctor beside the pixel cops
  'key':(20,32,43),'manifest':False,'cell':'wide','clips':{'idle':('721',LOOP,12,True,620)},'hits':{}}}


def green_cutout(frame,solo=True,key=None):
    """Figure alpha from green dominance (chroma green), or from distance to a flat `key` backdrop colour."""
    rgb=np.asarray(frame).astype(np.int16)
    if key is not None:
        near=(np.abs(rgb-np.array(key)).max(axis=2)<22).astype(np.uint8)
        _,labels=cv2.connectedComponents(near,connectivity=4)
        border=np.unique(np.concatenate((labels[0],labels[-1],labels[:,0],labels[:,-1])));border=border[border!=0]
        alpha=~np.isin(labels,border)
    else:
        excess=rgb[...,1]-np.maximum(rgb[...,0],rgb[...,2]);alpha=excess<55
    count,labels,stats,_=cv2.connectedComponentsWithStats(alpha.astype(np.uint8),8)
    if count<2:return alpha
    if solo:return labels==max(range(1,count),key=lambda i:stats[i,cv2.CC_STAT_AREA])
    return np.isin(labels,[i for i in range(1,count) if stats[i,cv2.CC_STAT_AREA]>260])


def soft_place(rgb,alpha,scale,foot):
    """enemies.place without the pixel-art hard edge: keeps fractional, anti-aliased alpha for clay."""
    cell,origin=enemies.CELL,enemies.ORIGIN
    m=np.array([[scale,0,origin[0]-foot[0]*scale],[0,scale,origin[1]-foot[1]*scale]])
    over=4;mo=m*over;size=(cell[0]*over,cell[1]*over)
    a=cv2.warpAffine(alpha.astype(np.float32),mo,size,flags=cv2.INTER_LINEAR)
    c=cv2.warpAffine(rgb.astype(np.float32)*alpha[...,None],mo,size,flags=cv2.INTER_LINEAR)
    a=cv2.resize(a,cell,interpolation=cv2.INTER_AREA);c=cv2.resize(c,cell,interpolation=cv2.INTER_AREA)
    out=np.zeros((cell[1],cell[0],4),np.uint8);on=a>1/255
    out[on,:3]=np.clip(c[on]/a[on,None],0,255);out[...,3]=np.rint(np.clip(a,0,1)*255)
    return out,m


def finish_tile(tile):
    """Clay tile polish: soft edge pixels take the colour of the solid clay just inside them (their own colour
    is a green-screen mix that despills to a pale grey rim), then the whole figure gets the GRADE lift."""
    from scipy.ndimage import distance_transform_edt
    out=tile.astype(np.float32);solid=out[...,3]>=250;edge=(~solid)&(out[...,3]>0)
    if solid.any() and edge.any():
        _,(iy,ix)=distance_transform_edt(~solid,return_indices=True);out[edge,:3]=out[iy[edge],ix[edge],:3]
    rgb=out[...,:3]/255;lum=(rgb@np.array([0.299,0.587,0.114],np.float32))[...,None]
    rgb=lum+(rgb-lum)*GRADE['saturation'];rgb=(rgb-GRADE['pivot'])*GRADE['contrast']+GRADE['pivot']
    out[...,:3]=np.clip(rgb,0,1)*255;out[out[...,3]==0,:3]=0
    return np.rint(out).astype(np.uint8)


def despill(frame):
    rgb=np.asarray(frame).copy();cap=np.maximum(rgb[...,0],rgb[...,2]);rgb[...,1]=np.minimum(rgb[...,1],cap)
    return rgb


def build(kind,spec):
    density=spec.get('density',DENSITY);base=(enemies.CELL,enemies.ORIGIN)
    enemies.CELL=(base[0][0]*density,base[0][1]*density);enemies.ORIGIN=(base[1][0]*density,base[1][1]*density)
    try:_build(kind,spec,density)
    finally:enemies.CELL,enemies.ORIGIN=base


def loop_frames(video,step=2):
    """Every other frame from 0 to the frame most like frame 0 in the clip's second half."""
    first=np.asarray(video[0]).astype(np.int16)
    best=min(range(len(video)//2,len(video)),key=lambda f:np.abs(np.asarray(video[f]).astype(np.int16)-first).mean())
    return list(range(0,best,step))


def _build(kind,spec,density):
    out=enemies.ART/kind;out.mkdir(parents=True,exist_ok=True)
    for old in out.glob(kind+'_*'):old.unlink()
    normal_cell=(enemies.CELL,enemies.ORIGIN)
    wide=((enemies.WIDE[0][0]*density,enemies.WIDE[0][1]*density),(enemies.WIDE[1][0]*density,enemies.WIDE[1][1]*density))
    for state,(number,frames,fps,loop,height) in spec['clips'].items():
        enemies.CELL,enemies.ORIGIN=wide if state.startswith('death') or spec.get('cell')=='wide' else normal_cell
        name,video=enemies.clip(number);scale=spec['height']*density/height
        if frames==LOOP:frames=loop_frames(video)
        frames=[f for f in frames if f<len(video)];chosen=[video[f] for f in frames]
        key=spec.get('key')
        alphas=[green_cutout(f,not state.startswith('death'),key) for f in chosen]
        foot=enemies.feet(green_cutout(video[0],True,key))
        estimated=moge_normals.estimate(chosen)
        if estimated is None:raise SystemExit('MoGe unavailable: start ComfyUI and retry')
        normals=[enemies.extend(n,a) for n,a in zip(estimated,alphas)]
        if loop and len(normals)>2:normals=moge_normals.smooth_loop(normals)
        cell,origin=enemies.CELL,enemies.ORIGIN
        art=Image.new('RGBA',(cell[0]*len(chosen),cell[1]));nrm=Image.new('RGBA',art.size);anchors=[];clipped=0;aims=[]
        h=spec['height']
        for i,(frame,alpha,n) in enumerate(zip(chosen,alphas,normals)):
            tile,m=(soft_place if spec.get('soft',SOFT) else enemies.place)(despill(frame) if key is None else np.asarray(frame),alpha,scale,foot)
            if spec.get('soft',SOFT):tile=finish_tile(tile)
            solid=tile[:,:,3]>127
            clipped+=int(solid[0].any() or solid[-1].any() or solid[:,0].any() or solid[:,-1].any())
            art.paste(Image.fromarray(tile),(i*cell[0],0));nrm.paste(Image.fromarray(enemies.encode(n,m,tile[:,:,3]>0)),(i*cell[0],0))
            muzzle=[h*.42,-h*.55]
            ys,xs=np.where(solid)
            if kind.startswith('det') and len(xs) and state in ('shoot','walk','attack'):
                # the revolver tip is the right-most solid column; anchors are world px from the foot point
                top=ys[xs>=xs.max()-density];muzzle=[float(xs.max()-origin[0])/density,float(top.min()-origin[1]+1)/density]
            anchors.append({'head':[0,-round(h*.8)],'eye':[round(h*.13),-round(h*.72)],'eye_far':[round(h*.04),-round(h*.72)],
                'chest':[0,-round(h*.42)],'hand_n':[round(h*.25),-round(h*.4)],'hand_f':[-round(h*.2),-round(h*.35)],'muzzle':muzzle})
            if state=='attack' and kind.startswith('det'):aims.append(math.degrees(math.atan2(muzzle[1]+h*.68,muzzle[0]+h*.08)))
        art.save(out/f'{kind}_{state}.png');nrm.save(out/f'{kind}_{state}_n.png')
        meta={'format':'enemy-edited-clip-v1','native':True,'kind':kind,'animation':state,'frame_width':cell[0],'frame_height':cell[1],
            'frame_count':len(chosen),'fps':fps,'holds':[1]*len(chosen),'origin':list(origin),'anchors':anchors,'loop':loop,
            'normal_mode':'moge-2','source_clip':name,'source_frames':frames,'style':'clay-pilot','density':density,'soft':bool(spec.get('soft',SOFT)),'grade':GRADE if spec.get('soft',SOFT) else None}
        if state in spec.get('hits',{}):meta['hit_frames']=spec['hits'][state]
        if aims:meta['aim_degrees']=[round(a,1) for a in aims]
        (out/f'{kind}_{state}.json').write_text(json.dumps(meta),encoding='utf-8')
        print(kind,state,len(chosen),'frames at',fps,'fps',f'CLIPPED {clipped}' if clipped else '')
    enemies.CELL,enemies.ORIGIN=normal_cell
    if not spec.get('manifest',True):return
    manifest_path=enemies.ART/'edited.json';manifest=json.loads(manifest_path.read_text())
    manifest[kind]=list(spec['clips']);manifest_path.write_text(json.dumps(manifest,indent=2),encoding='utf-8')

if __name__=='__main__':
    import sys
    for kind,spec in CLIPS.items():
        if len(sys.argv)<2 or kind in sys.argv[1:]:build(kind,spec)

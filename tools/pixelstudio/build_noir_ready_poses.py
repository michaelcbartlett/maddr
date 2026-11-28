"""Normalize coherent whole-character ready poses and remove calibration props.

The approved unarmed view supplies any torso pixels hidden by the proxy; the
illustrated hand remains intact. Final weapon geometry is a separate rig.
"""
from pathlib import Path
import argparse
import hashlib
import shutil
import uuid
import cv2
import numpy as np
from PIL import Image,ImageDraw
import queue_h3_animations as q
from build_noir_layered_doctor import remove_proxy
from build_noir_directional_kits import StaticMapClient
import build_noir_light_lab as lab

ROOT=Path(__file__).resolve().parents[2]
PACK=ROOT/'export/comfyui/noir-pipeline/ready-poses'
OUT=ROOT/'godot/art/noir-ready-doctor'
STATE=ROOT/'.local/noir-ready-doctor'
VIEWS=['east','southeast','south','southwest','west','northwest','north','northeast']


def fit(image):
    bounds=image.getchannel('A').point(lambda p:255 if p>100 else 0).getbbox();crop=image.crop(bounds);scale=680/crop.height
    a=np.asarray(crop)[:,:,3]>100;_,xs=np.where(a[int(crop.height*.87):])
    anchor=(xs.min()+xs.max())/2 if len(xs) else crop.width/2
    x=round(384-anchor*scale);y=50
    result=Image.new('RGBA',(768,768));result.alpha_composite(crop.resize((round(crop.width*scale),680),Image.Resampling.LANCZOS),(x,y))
    return result,{'source_bounds':bounds,'scale':scale,'origin':[x,y]}


def grip_marker(image,view):
    a=np.asarray(image);rgb=a[:,:,:3].astype(float)
    green=(a[:,:,3]>100)&(rgb[:,:,1]>rgb[:,:,0]*1.4)&(rgb[:,:,1]>rgb[:,:,2]*1.3)&(rgb[:,:,1]>80)
    yy,xx=np.where(green)
    if len(xx)<12:return [470,440],None,np.zeros(green.shape,np.uint8)
    box=[int(xx.min()),int(yy.min()),int(xx.max()),int(yy.max())]
    region=np.zeros(green.shape,np.uint8)
    region[max(0,box[1]-35):min(768,box[3]+45),max(0,box[0]-45):min(768,box[2]+45)]=1
    skin=(rgb.max(axis=2)-rgb.min(axis=2)<18)&(rgb.mean(axis=2)>135)&(rgb.mean(axis=2)<225)&(a[:,:,3]>100)&(region>0)
    skin&=np.indices(skin.shape)[0]>=box[1]+(box[3]-box[1])*.25
    count,labels,stats,centers=cv2.connectedComponentsWithStats(skin.astype(np.uint8),8)
    candidates=[i for i in range(1,count) if stats[i,cv2.CC_STAT_AREA]>40]
    if candidates:
        winner=max(candidates,key=lambda i:stats[i,cv2.CC_STAT_AREA]);point=centers[winner].tolist();hand=labels==winner
    else:point=[float(xx.mean()),float(yy.mean()+18)];hand=np.zeros(green.shape,bool)
    grown=cv2.dilate(hand.astype(np.uint8),np.ones((7,7),np.uint8))>0
    hand|=grown&(rgb.max(axis=2)<60)&(a[:,:,3]>100)
    hand&=~green
    return point,box,(hand.astype(np.uint8)*255)


def prepare(view):
    source=PACK/'references'/(view+'-master-v2.png')
    if not source.exists():source=PACK/'references'/(view+'-master.png')
    source_hash=hashlib.sha256(source.read_bytes()).hexdigest()
    image,transform=fit(Image.open(source).convert('RGBA'))
    folder=OUT/view;folder.mkdir(parents=True,exist_ok=True)
    image.save(folder/'with-proxy.png');hand,box,hand_mask=grip_marker(image,view)
    hand_image=image.copy();hand_image.putalpha(Image.fromarray(hand_mask));hand_image.save(folder/'hand.png')
    raw=np.asarray(image);alpha=raw[:,:,3]
    if box is not None:alpha=remove_proxy(image.convert('RGB'),alpha)
    cleaned=image.copy();cleaned.putalpha(Image.fromarray(alpha))
    # Fill only removed prop pixels where the unarmed character has body behind it.
    unarmed,_=fit(Image.open(ROOT/'export/comfyui/noir-pipeline/turntables/whole-body-reference'/(view+'.png')).convert('RGBA'))
    base=np.asarray(unarmed);paint=np.asarray(cleaned).copy()
    removed=(raw[:,:,3]>100)&(paint[:,:,3]==0)
    fill=removed&(base[:,:,3]>100)
    # Reconstruct broad local ink planes instead of copying misregistered folds
    # from the unarmed pose. Its alpha is used only to identify body coverage.
    if fill.any():
        rgb=cv2.inpaint(paint[:,:,:3],(removed.astype(np.uint8)*255),5,cv2.INPAINT_TELEA)
        paint[fill,:3]=rgb[fill];paint[fill,3]=255
    cleaned=Image.fromarray(paint)
    gray=cleaned.convert('L').convert('RGBA');gray.putalpha(cleaned.getchannel('A'));cleaned=gray
    cleaned.save(folder/'body.png')
    cache=STATE/view;cache.mkdir(parents=True,exist_ok=True)
    bg=Image.new('RGBA',(768,768),(22,29,40,255));bg.alpha_composite(cleaned);bg.convert('RGB').save(cache/'doctor-conditioning.png');cleaned.save(cache/'doctor.png')
    existing=q.read_json(folder/'view.json') if (folder/'view.json').exists() else {}
    if existing.get('source_sha256')!=source_hash:existing={}
    metadata={'name':view,'folder':view,'source_sha256':source_hash,
        'transform':transform,'grip_hand':existing.get('grip_hand',hand),'proxy_box':box,
        'weapon_socket_offset':existing.get('weapon_socket_offset',[0,0]),
        'weapon_held':True,'occluded_weapon':existing.get('occluded_weapon',False),
        'require_current_pose':existing.get('require_current_pose',False),
        'grip_depth':.10 if VIEWS.index(view) in [0,1,2,7] else -.10,
        'gun_scale':existing.get('gun_scale',.62),'lenses':existing.get('lenses',[]),
        'reviewed':existing.get('reviewed',False),'lenses_reviewed':existing.get('lenses_reviewed',False)}
    q.atomic_json(folder/'view.json',metadata)
    review=Image.new('RGBA',(768,768),(62,66,72,255));review.alpha_composite(image);draw=ImageDraw.Draw(review)
    x,y=metadata['grip_hand'];draw.ellipse((x-5,y-5,x+5,y+5),fill='red');review.convert('RGB').save(cache/'grip-review.png')
    print('Prepared coherent ready pose:',view,flush=True)


def lens_maps(folder,ellipses):
    from export_noir_turntable_views import lenses
    # Shared helper expects an upper-body albedo; use the full character's head.
    shutil.copy2(folder/'body.png',folder/'upper-body.png');lenses(folder,ellipses)


def normals(views):
    client=StaticMapClient('http://127.0.0.1:8188')
    # Submit all small exact-source maps together. Collecting one map at a time
    # lets long video jobs slip between them and repeatedly reload both models.
    for view in views:
        folder=STATE/view;source=folder/'doctor-conditioning.png'
        frame=Image.open(source).convert('RGB');key=hashlib.sha256(np.asarray(frame).tobytes()).hexdigest()[:24]
        state_path=folder/'doctor-moge.json';state=q.read_json(state_path) if state_path.exists() else {}
        if not (lab.CACHE/(key+'.png')).exists() and state.get('key')!=key:
            asset={'source':str(source),'server_path':'MadVillain_Normals/'+key+'.png'};client.upload(asset)
            state={'key':key,'source':str(source),'prompt_id':str(uuid.uuid4())};q.atomic_json(state_path,state)
            client.post('/prompt',{'prompt_id':state['prompt_id'],'prompt':lab.graph(key,asset['server_path'])})
            print('Queued pose MoGe:',view,state['prompt_id'],flush=True)
    for view in views:
        folder=STATE/view;lab.OUT=folder;lab.STATE=folder;lab.normals('doctor',client)
        shutil.copy2(folder/'doctor_n.png',OUT/view/'body_n.png');shutil.copy2(folder/'doctor.json',OUT/view/'body.moge.json')


def install():
    records=[]
    for view in VIEWS:
        folder=OUT/view;record=q.read_json(folder/'view.json')
        if not record.get('reviewed') or not record.get('lenses_reviewed'):raise ValueError('Review grip and goggles before installing: '+view)
        with Image.open(folder/'body_n.png') as im:
            if im.size!=(768,768):raise ValueError('Normal dimensions differ')
        bg=Image.new('RGBA',(768,768),(22,29,40,255));bg.alpha_composite(Image.open(folder/'body.png').convert('RGBA'))
        key=hashlib.sha256(np.asarray(bg.convert('RGB')).tobytes()).hexdigest()[:24]
        if q.read_json(folder/'body.moge.json')['cache_key']!=key:raise ValueError('Stale MoGe map: '+view)
        lens_maps(folder,record['lenses']);records.append(record)
    q.atomic_json(OUT/'directions.json',{'version':1,'views':records,'mode':'whole-character with modular weapon'})
    print('Installed eight reviewed whole-character facings',flush=True)


if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('--views',nargs='+',default=VIEWS);p.add_argument('--normals',action='store_true');p.add_argument('--install',action='store_true');a=p.parse_args()
    for view in a.views:prepare(view)
    if a.normals:normals(a.views)
    if a.install:install()

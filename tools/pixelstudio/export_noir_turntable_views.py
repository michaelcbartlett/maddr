"""Export only visually reviewed directional frames from the modular turntables.

The selection file is explicit and source-hash-bound; nominal timestamps alone
never approve a camera angle. Raw source videos and MoGe cache remain intact.
"""
from pathlib import Path
import argparse
import hashlib
import math
import shutil
import av
import numpy as np
from PIL import Image,ImageDraw
import queue_h3_animations as q
from review_h3_modular_batch import matte
from build_noir_directional_kits import arm,canvas,SOCKETS,VIEWS,StaticMapClient
import build_noir_light_lab as lab

ROOT=Path(__file__).resolve().parents[2]
OUT=ROOT/'godot/art/noir-doctor-eight'
STATE=ROOT/'.local/noir-turntable-export'
DEFAULT_SELECTION=ROOT/'export/comfyui/noir-pipeline/turntables/direction-selection.json'


def source_frames(record,required):
    source=Path(record['source'])
    if hashlib.sha256(source.read_bytes()).hexdigest()!=record['source_sha256']:raise ValueError('Reviewed turntable changed: '+str(source))
    if record['status']!='approved_directional_frames':raise ValueError('Turntable has not passed directional review')
    requested=set(required);frames={}
    with av.open(str(source)) as video:
        for i,f in enumerate(video.decode(video=0)):
            if i in requested:
                rgb=f.to_image().convert('RGB');image=rgb.convert('RGBA');image.putalpha(matte(rgb));frames[i]=image
    if requested-set(frames):raise ValueError('Selected source frames are missing')
    return frames


def interpolate_socket(index,count):
    value=index/count*8;lo=int(value)%8;hi=(lo+1)%8;weight=value-int(value)
    a=SOCKETS[VIEWS[lo]];b=SOCKETS[VIEWS[hi]]
    return [((np.array(a[i])*(1-weight)+np.array(b[i])*weight).tolist()) for i in range(3)]


def lenses(folder,ellipses):
    mask=Image.new('L',(768,768));draw=ImageDraw.Draw(mask)
    yy,xx=np.mgrid[:768,:768];normal=np.zeros((768,768,3));normal[:,:,2]=1
    for cx,cy,rx,ry in ellipses:
        draw.ellipse((cx-rx,cy-ry,cx+rx,cy+ry),fill=255)
        x=(xx-cx)/rx;y=(yy-cy)/ry;inside=x*x+y*y<=1
        v=np.stack((x*.84,-y*.84,np.sqrt(np.maximum(.01,1-.7*(x*x+y*y)))),axis=-1)
        v/=np.maximum(np.linalg.norm(v,axis=-1,keepdims=True),1e-6);normal[inside]=v[inside]
    # The authored ellipse is bounded to actual black lens albedo, never white skin.
    albedo=np.asarray(Image.open(folder/'upper-body.png').convert('RGB'))
    data=np.asarray(mask).copy();data[albedo.max(axis=2)>65]=0;Image.fromarray(data).save(folder/'lenses.png')
    Image.fromarray(np.uint8(np.clip((normal+1)*127.5,0,255))).save(folder/'lens_normals.png')


def prepare(selection):
    directions=selection['directions'];count=len(directions)
    if count not in [8,16]:raise ValueError('Expected eight or sixteen reviewed directions')
    parts={name:source_frames(record,[record['frames'][v['name']] for v in directions]) for name,record in selection['parts'].items()}
    if set(parts)!={'torso','legs','grip','offhand'}:raise ValueError('All four modular parts are required')
    output=[];proof=Image.new('RGB',(384*8,768),'#39424b');d=ImageDraw.Draw(proof)
    for index,view in enumerate(directions):
        name=view['name'];folder=OUT/name;folder.mkdir(parents=True,exist_ok=True)
        raw={part:parts[part][record['frames'][name]] for part,record in selection['parts'].items()}
        upper=canvas(raw['torso'],555,anchor='waist');lower=canvas(raw['legs'],340,top=390,anchor='pelvis')
        shoulder,_,off_shoulder=interpolate_socket(index,count)
        angle=index*math.tau/count
        target=[shoulder[0]+math.cos(angle)*110,425]
        grip,grip_meta=arm(raw['grip'],shoulder,hand=target,source_hand=selection['parts']['grip'].get('occluded_hand_markers',{}).get(name))
        offhand,off_meta=arm(raw['offhand'],off_shoulder,target_hand=[off_shoulder[0]+math.cos(angle)*70,off_shoulder[1]+95],source_hand=selection['parts']['offhand'].get('occluded_hand_markers',{}).get(name))
        for label,image in [('upper-body',upper),('lower-body',lower),('grip',grip),('offhand',offhand)]:image.save(folder/(label+'.png'))
        lenses(folder,view.get('lenses',[]))
        depth=.09 if math.cos(angle)>=0 else -.09
        if abs(math.cos(angle))<.01:depth=.09 if math.sin(angle)>0 else -.09
        off_depth=-depth if abs(math.cos(angle))>.01 else depth
        record={'name':name,'folder':name,'angle_radians':angle,'authored':True,'source':'reviewed MiniMax turntables',
            'grip_shoulder':shoulder,'offhand_shoulder':off_shoulder,'grip_hand':grip_meta['hand'],
            'grip_depth':depth,'offhand_depth':off_depth,
            'source_frames':{part:selection['parts'][part]['frames'][name] for part in parts}}
        q.atomic_json(folder/'view.json',record);output.append(record)
        composite=Image.new('RGBA',(768,768),(62,66,72,255))
        order=['lower-body','offhand','upper-body','grip'] if depth>0 else ['lower-body','grip','upper-body','offhand']
        for label in order:composite.alpha_composite(Image.open(folder/(label+'.png')))
        proof.paste(composite.convert('RGB').resize((384,384)),(index%8*384,index//8*384));d.text((index%8*384+8,index//8*384+8),name,fill='white')
    STATE.mkdir(parents=True,exist_ok=True);proof.save(STATE/'assembly-review.png')
    q.atomic_json(STATE/'pending-index.json',{'version':1,'views':output,'scope':'modular authored facings; gait clip coverage recorded separately'})
    print('Prepared',count,'reviewed modular poses; inspect assembly before installing index.',flush=True)


def normals(selection):
    client=StaticMapClient('http://127.0.0.1:8188')
    for view in selection['directions']:
        for part in ['upper-body','lower-body','grip','offhand']:
            folder=STATE/view['name']/part;folder.mkdir(parents=True,exist_ok=True)
            image=Image.open(OUT/view['name']/(part+'.png')).convert('RGBA');image.save(folder/'doctor.png')
            bg=Image.new('RGBA',image.size,(22,29,40,255));bg.alpha_composite(image);bg.convert('RGB').save(folder/'doctor-conditioning.png')
            lab.OUT=folder;lab.STATE=folder;lab.normals('doctor',client)
            shutil.copy2(folder/'doctor_n.png',OUT/view['name']/(part+'_n.png'))
            shutil.copy2(folder/'doctor.json',OUT/view['name']/(part+'.moge.json'))


def install(selection):
    if selection.get('layout_review')!='approved':raise ValueError('Review the assembled coat fit, shoulder seams and hands before installing')
    if any(not view.get('lenses_reviewed',False) for view in selection['directions']):raise ValueError('Author/review pose-specific goggles masks before installing')
    index=q.read_json(STATE/'pending-index.json')
    for view in index['views']:
        for part in ['upper-body','lower-body','grip','offhand']:
            with Image.open(OUT/view['folder']/(part+'_n.png')) as im:
                if im.size!=(768,768):raise ValueError('Missing or misaligned normal map')
            image=Image.open(OUT/view['folder']/(part+'.png')).convert('RGBA')
            bg=Image.new('RGBA',image.size,(22,29,40,255));bg.alpha_composite(image)
            key=hashlib.sha256(np.asarray(bg.convert('RGB')).tobytes()).hexdigest()[:24]
            if q.read_json(OUT/view['folder']/(part+'.moge.json'))['cache_key']!=key:raise ValueError('Stale normal map for '+view['folder']+'/'+part)
    q.atomic_json(OUT/'directions.json',index)
    print('Installed',len(index['views']),'authored directional facings.',flush=True)


if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('--selection',type=Path,default=DEFAULT_SELECTION);p.add_argument('--normals',action='store_true');p.add_argument('--install',action='store_true');args=p.parse_args()
    selection=q.read_json(args.selection)
    prepare(selection)
    if args.normals:normals(selection)
    if args.install:install(selection)

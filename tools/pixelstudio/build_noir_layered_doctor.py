"""Build the first illustrated modular facing, with explicit, inspectable sockets.

This is a southeast assembly study; other facings are not silently substituted.
"""
from pathlib import Path
import argparse
import json
import shutil
import hashlib
import av
import cv2
import numpy as np
from PIL import Image, ImageDraw
import queue_h3_animations as q
import build_noir_light_lab as lab
from comfy_persistent_client import PersistentClient
from noir_normal_filter import smooth_regions
from review_h3_modular_batch import matte
from import_h3_scientist import grip_geometry

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT/'godot/art/noir-layered-doctor'
STATE = ROOT/'.local/noir-layered-doctor'
REFS = ROOT/'export/comfyui/noir-pipeline/layered-body/references'
LIMBS = ROOT/'export/comfyui/noir-pipeline/limb-stills'


def remove_proxy(rgb, alpha):
    """Remove the calibration prop, preserving neutral gray illustrated fingers."""
    a=np.asarray(rgb).astype(float)
    green=(a[:,:,1]>a[:,:,0]*1.35)&(a[:,:,1]>a[:,:,2]*1.25)&(a[:,:,1]>30)&(alpha>100)
    points=cv2.findNonZero(green.astype(np.uint8))
    if points is None:raise ValueError('Grip calibration prop not found')
    hull=np.zeros_like(alpha);cv2.fillConvexPoly(hull,cv2.convexHull(points),255)
    hull=cv2.dilate(hull,np.ones((9,9),np.uint8))>0
    neutral=(a.max(axis=2)-a.min(axis=2)<16)&(a.mean(axis=2)>75)&(a.mean(axis=2)<225)
    near_skin=cv2.dilate(neutral.astype(np.uint8),np.ones((7,7),np.uint8))>0
    keep_outline=near_skin&(a.max(axis=2)<55)
    alpha=alpha.copy();alpha[green|(hull&~neutral&~keep_outline)]=0
    count,labels,stats,_=cv2.connectedComponentsWithStats((alpha>0).astype(np.uint8),8)
    for i in range(1,count):
        if stats[i,cv2.CC_STAT_AREA]<100:alpha[labels==i]=0
    return alpha


def placed(image, size, position):
    canvas = Image.new('RGBA', (768,768))
    canvas.alpha_composite(image.resize(size,Image.Resampling.LANCZOS),position)
    return canvas


def prepare():
    OUT.mkdir(parents=True,exist_ok=True); STATE.mkdir(parents=True,exist_ok=True)
    transforms={}
    for name,height,origin in [('upper-body',555,(195,55)),('lower-body',340,(238,400))]:
        source=Image.open(REFS/(name+'-master.png')).convert('RGBA')
        box=source.getbbox();crop=source.crop(box);scale=height/crop.height
        size=(round(crop.width*scale),height)
        image=placed(crop,size,origin);image.save(OUT/(name+'.png'))
        folder=STATE/name;folder.mkdir(exist_ok=True)
        bg=Image.new('RGBA',(768,768),(22,29,40,255));bg.alpha_composite(image)
        bg.convert('RGB').save(folder/'doctor-conditioning.png')
        transforms[name]={'source_crop':box,'scale':scale,'origin':origin}
    # Authored shoulder caps and width for the first seam study.
    for name,scale,source_shoulder,target in [('grip',.40,(180,220),(295,333)),('offhand',.30,(90,245),(467,330))]:
        position=tuple(round(target[i]-source_shoulder[i]*scale) for i in range(2))
        size=(round(768*scale),round(768*scale))
        if (OUT/name/'000.png').exists():
            shutil.copy2(OUT/name/'000.png',OUT/(name+'.png'))
            shutil.copy2(OUT/name/'000_n.png',OUT/(name+'_n.png'))
        else:
            im=Image.open(LIMBS/(name+'.png')).convert('RGBA')
            placed(im,size,position).save(OUT/(name+'.png'))
            normal=Image.open(LIMBS/(name+'_n.png')).convert('RGBA')
            placed(normal,size,position).save(OUT/(name+'_n.png'))
        transforms[name]={'scale':scale,'origin':position,'source_shoulder':source_shoulder,'socket':target}
    upper=Image.open(OUT/'upper-body.png').convert('RGBA')
    mask=Image.new('L',(768,768));draw=ImageDraw.Draw(mask)
    # Semantic lens locations belong only to this upper-body source.
    # Refine against the assembly proof before approving the facing.
    t=transforms['upper-body'];crop=t['source_crop'];scale=t['scale'];ox,oy=t['origin']
    yy,xx=np.mgrid[:768,:768];normals=np.zeros((768,768,3));normals[:,:,2]=1
    for cx,cy,rx,ry in [(437,213,22,23),(489,201,14,18)]:
        draw.ellipse((cx-rx,cy-ry,cx+rx,cy+ry),fill=255)
        x=(xx-cx)/rx;y=(yy-cy)/ry;inside=x*x+y*y<=1
        vec=np.stack((x*.84,-y*.84,np.sqrt(np.maximum(.01,1-.70*(x*x+y*y)))),axis=-1)
        vec/=np.maximum(np.linalg.norm(vec,axis=-1,keepdims=True),1e-6);normals[inside]=vec[inside]
    mask.save(OUT/'lenses.png')
    Image.fromarray(np.uint8(np.clip((normals+1)*127.5,0,255))).save(OUT/'lens_normals.png')
    q.atomic_json(OUT/'assembly.json',{'facing':'southeast','size':[768,768],
        'ground':[384,740],'waist':[384,430],'layers':transforms,
        'status':'first-facing assembly study; directional locomotion pending',
        'upper_source_sha256':hashlib.sha256((REFS/'upper-body-master.png').read_bytes()).hexdigest()})
    proof()


def proof():
    im=Image.new('RGBA',(768,768),(58,62,68,255))
    for name in ['lower-body','offhand','upper-body','grip']:
        im.alpha_composite(Image.open(OUT/(name+'.png')).convert('RGBA'))
    im.convert('RGB').save(STATE/'assembly-proof.png')


def body_normals():
    client=PersistentClient('http://127.0.0.1:8188')
    for name in ['upper-body','lower-body']:
        folder=STATE/name;folder.mkdir(exist_ok=True)
        shutil.copy2(OUT/(name+'.png'),folder/'doctor.png')
        lab.OUT=folder;lab.STATE=folder;lab.normals('doctor',client)
        shutil.copy2(folder/'doctor_n.png',OUT/(name+'_n.png'))
        shutil.copy2(folder/'doctor.json',OUT/(name+'.json'))


def export_limb_clips():
    index=q.read_json(ROOT/'.local/noir-quiet-limbs/normal-frame-index.json')
    assembly=q.read_json(OUT/'assembly.json');clips=q.read_json(OUT/'clips.json') if (OUT/'clips.json').exists() else {}
    for clip in index['clips']:
        name='grip' if clip['id'].endswith('-grip') else 'offhand'
        trans=assembly['layers'][name];scale=trans['scale'];origin=tuple(trans['origin'])
        size=(round(768*scale),)*2;selected={f['frame']:f for f in clip['frames']}
        frames=[]
        if hashlib.sha256(Path(clip['source']).read_bytes()).hexdigest()!=clip['source_sha256']:
            raise ValueError('Reviewed arm source changed')
        folder=OUT/name;folder.mkdir(exist_ok=True)
        with av.open(clip['source']) as video:
            for i,f in enumerate(video.decode(video=0)):
                if i not in selected:continue
                row=selected[i];normal=Path(row['normal'])
                if not normal.exists():raise ValueError('Exact frame MoGe not ready: '+row['key'])
                rgb=f.to_image().convert('RGB');a=np.asarray(rgb).astype(float);alpha=np.asarray(matte(rgb)).copy()
                anchor=None
                if name=='grip':
                    alpha=remove_proxy(rgb,alpha)
                    point,angle=grip_geometry(rgb)
                    anchor=[point[0]*scale+origin[0],point[1]*scale+origin[1]]
                rgba=rgb.convert('RGBA');rgba.putalpha(Image.fromarray(alpha))
                mapped=smooth_regions(Image.open(normal),rgba).convert('RGBA');mapped.putalpha(rgba.getchannel('A'))
                number=len(frames);stem=f'{number:03}'
                placed(rgba,size,origin).save(folder/(stem+'.png'))
                placed(mapped,size,origin).save(folder/(stem+'_n.png'))
                frames.append({'source_frame':i,'albedo':name+'/'+stem+'.png','normal':name+'/'+stem+'_n.png','grip':anchor,'source_rgb_key':row['key']})
        # Missing contaminated samples are held from the preceding clean frame.
        # Preserve source timing rather than speeding the remaining poses up.
        timeline=[]
        for source_frame in range(0,clip['decoded_frames'],2):
            preceding=[i for i,f in enumerate(frames) if f['source_frame']<=source_frame]
            timeline.append(preceding[-1] if preceding else 0)
        clips[name]={'fps':12,'frames':frames,'timeline':timeline,'source_sha256':clip['source_sha256']}
        shutil.copy2(folder/'000.png',OUT/(name+'.png'))
        shutil.copy2(folder/'000_n.png',OUT/(name+'_n.png'))
        print('Exported illustrated layer',name,len(frames),'exact MoGe frames',flush=True)
    q.atomic_json(OUT/'clips.json',clips)
    proof()


def export_leg_clip():
    state=ROOT/'.local/noir-lower-normals'
    index=q.read_json(state/'normal-frame-index.json')
    clip=index['clips'][0]
    if hashlib.sha256(Path(clip['source']).read_bytes()).hexdigest()!=clip['source_sha256']:
        raise ValueError('Reviewed leg source changed')
    folder=OUT/'lower-body';folder.mkdir(exist_ok=True)
    selected={f['frame']:f for f in clip['frames']};frames=[]
    with av.open(clip['source']) as video:
        for i,f in enumerate(video.decode(video=0)):
            if i not in selected:continue
            row=selected[i];normal=Path(row['normal'])
            if not normal.exists():raise ValueError('Leg MoGe not ready')
            rgb=f.to_image().convert('RGB');image=rgb.convert('RGBA');image.putalpha(matte(rgb))
            mapped=smooth_regions(Image.open(normal),image).convert('RGBA');mapped.putalpha(image.getchannel('A'))
            stem=f'{len(frames):03}';image.save(folder/(stem+'.png'));mapped.save(folder/(stem+'_n.png'))
            frames.append({'source_frame':i,'albedo':'lower-body/'+stem+'.png','normal':'lower-body/'+stem+'_n.png','source_rgb_key':row['key']})
    clips=q.read_json(OUT/'clips.json')
    clips['lower-body']={'fps':12,'frames':frames,'timeline':list(range(len(frames))),'source_sha256':clip['source_sha256']}
    q.atomic_json(OUT/'clips.json',clips)
    print('Installed reviewed paired-leg walk:',len(frames),'exact MoGe frames',flush=True)


if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('--normals',action='store_true');p.add_argument('--clips',action='store_true');p.add_argument('--legs',action='store_true');args=p.parse_args()
    if not args.clips and not args.legs:prepare()
    if args.normals:body_normals()
    if args.clips:export_limb_clips()
    if args.legs:export_leg_clip()

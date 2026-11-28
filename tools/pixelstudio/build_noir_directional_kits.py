"""Eight authored modular facings; exact-source lighting and isolated gait jobs."""
from pathlib import Path
import argparse
import hashlib
import math
import shutil
import av
import cv2
import numpy as np
from PIL import Image,ImageDraw
import queue_h3_animations as q
import build_noir_light_lab as lab
from build_noir_layered_doctor import remove_proxy
from comfy_persistent_client import PersistentClient

ROOT=Path(__file__).resolve().parents[2]
PACK=ROOT/'export/comfyui/noir-pipeline/directional-kits'
OUT=ROOT/'godot/art/noir-doctor-eight'
STATE=ROOT/'.local/noir-doctor-eight'
VIEWS=['east','southeast','south','southwest','west','northwest','north','northeast']
# Canvas-space shoulders, hand centers, and anatomical depth for RIGHT weapon arm.
SOCKETS={
 'east':[(354,334),(472,427),(382,335),.09],
 'southeast':[(295,333),(383,425),(467,330),.09],
 'south':[(287,334),(298,425),(475,334),.08],
 'southwest':[(300,333),(222,425),(467,330),-.08],
 'west':[(411,334),(285,427),(385,335),-.08],
 'northwest':[(465,334),(414,422),(297,334),-.08],
 'north':[(470,334),(474,422),(295,334),-.08],
 'northeast':[(465,334),(505,422),(297,334),.09]}


class StaticMapClient(PersistentClient):
    def post(self,path,value):
        # Small static maps run after the current render, ahead of our long gait
        # batch; this does not interrupt an executing animation.
        return super().post(path,{**value,'front':True} if path=='/prompt' else value)


def gutter(values):
    center=len(values)//2;lo=int(len(values)*.36);hi=int(len(values)*.66)
    runs=[];start=None
    for i in range(lo,hi):
        if values[i]<4 and start is None:start=i
        if values[i]>=4 and start is not None:runs.append((start,i));start=None
    if start is not None:runs.append((start,hi))
    if not runs:raise ValueError('No empty quadrant gutter; review reference sheet')
    a,b=max(runs,key=lambda r:(r[1]-r[0])-.15*abs((r[0]+r[1])/2-center))
    return (a+b)//2


def canvas(image,height,center=384,top=55,anchor='bounds'):
    crop=image.crop(image.getchannel('A').point(lambda v:255 if v>100 else 0).getbbox())
    source_x=crop.width/2
    if anchor in ['waist','pelvis']:
        alpha=np.asarray(crop)[:,:,3]>100
        rows=alpha[int(crop.height*.65):int(crop.height*.90)] if anchor=='waist' else alpha[:max(1,int(crop.height*.25))]
        _,xs=np.where(rows)
        if len(xs):source_x=(xs.min()+xs.max())/2
    scale=height/crop.height;crop=crop.resize((round(crop.width*scale),height),Image.Resampling.LANCZOS)
    result=Image.new('RGBA',(768,768));result.alpha_composite(crop,(round(center-source_x*scale),top))
    return result


def arm(image,shoulder,hand=None,target_hand=None,source_hand=None):
    a=np.asarray(image);alpha=a[:,:,3]>100;rgb=a[:,:,:3].astype(float)
    white=alpha&(rgb.min(axis=2)>220)
    ys,xs=np.where(white)
    if not len(xs):raise ValueError('No illustrated white sleeve')
    top=ys.min();cap=white&(np.indices(white.shape)[0]<top+max(12,int((ys.max()-top)*.16)))
    cy,cx=np.where(cap);source=np.array([np.mean(cx),top+max(12,int((ys.max()-top)*.10))])
    neutral=alpha&(rgb.max(axis=2)-rgb.min(axis=2)<20)&(rgb.mean(axis=2)>90)&(rgb.mean(axis=2)<215)
    count,labels,stats,centers=cv2.connectedComponentsWithStats(neutral.astype(np.uint8),8)
    if source_hand is not None:wrist=np.array(source_hand,dtype=float)
    else:
        if count<2:raise ValueError('No gray hand found; an occluded hand requires an authored marker')
        selected=1+np.argmax(stats[1:,cv2.CC_STAT_AREA]);wrist=centers[selected]
    target=np.array(target_hand if target_hand is not None else (hand if hand is not None else [shoulder[0]+60,shoulder[1]+95]))
    scale=np.linalg.norm(target-np.array(shoulder))/max(1,np.linalg.norm(wrist-source))
    scale=float(np.clip(scale,.22,.70))
    if hand is not None:
        cleaned=image.copy();cleaned.putalpha(Image.fromarray(remove_proxy(image.convert('RGB'),a[:,:,3])))
    else:cleaned=image
    source_delta=wrist-source;target_delta=target-np.array(shoulder)
    angle=math.atan2(target_delta[1],target_delta[0])-math.atan2(source_delta[1],source_delta[0])
    matrix=np.array([[math.cos(angle),-math.sin(angle)],[math.sin(angle),math.cos(angle)]])*scale
    offset=np.array(shoulder)-matrix@source
    affine=np.column_stack((matrix,offset))
    result=Image.fromarray(cv2.warpAffine(np.asarray(cleaned),affine,(768,768),flags=cv2.INTER_CUBIC,borderMode=cv2.BORDER_CONSTANT))
    return result,{'source_shoulder':source.tolist(),'source_hand':wrist.tolist(),'scale':scale,'origin':offset.tolist(),
        'angle_radians':angle,'hand':(matrix@wrist+offset).tolist(),'shoulder':shoulder}


def prepare_view(view):
    folder=OUT/view;folder.mkdir(parents=True,exist_ok=True)
    if view=='southeast':
        original=ROOT/'godot/art/noir-layered-doctor'
        for file in ['upper-body.png','upper-body_n.png','lower-body.png','lower-body_n.png','grip.png','grip_n.png','offhand.png','offhand_n.png','lenses.png','lens_normals.png']:
            shutil.copy2(original/file,folder/file)
        metadata={'facing':view,'grip_hand':[383,425],'grip_depth':.09,'offhand_depth':-.03,'authored':True,'source':'reviewed southeast assembly'}
    else:
        path=PACK/'references'/(view+'-kit-v2.png')
        if not path.exists():path=PACK/'references'/(view+'-kit.png')
        image=Image.open(path).convert('RGBA')
        alpha=np.asarray(image)[:,:,3]>100;x=gutter(alpha.sum(axis=0));y=gutter(alpha.sum(axis=1))
        parts=[image.crop(box) for box in [(0,0,x,y),(x,0,image.width,y),(0,y,x,image.height),(x,y,image.width,image.height)]]
        upper=canvas(parts[0],555);lower=canvas(parts[1],340,top=400)
        primary,hand,other,depth=SOCKETS[view]
        grip,grip_meta=arm(parts[2],primary,hand)
        angle=VIEWS.index(view)*math.tau/8
        off_target=[other[0]+math.cos(angle)*70,other[1]+95]
        offhand,off_meta=arm(parts[3],other,target_hand=off_target)
        for name,part in zip(['upper-body','lower-body','grip','offhand'],[upper,lower,grip,offhand]):part.save(folder/(name+'.png'))
        metadata={'facing':view,'authored':True,'source_sha256':hashlib.sha256(path.read_bytes()).hexdigest(),
            'grid_split':[x,y],'grip_hand':grip_meta['hand'],'grip_depth':depth,'offhand_depth':-depth,
            'grip_alignment':grip_meta,'offhand_alignment':off_meta}
    q.atomic_json(folder/'view.json',metadata)
    proof=Image.new('RGBA',(768,768),(62,66,72,255))
    order=['lower-body','offhand','upper-body','grip'] if metadata['grip_depth']>0 else ['lower-body','grip','upper-body','offhand']
    for name in order:proof.alpha_composite(Image.open(folder/(name+'.png')))
    (STATE/view).mkdir(parents=True,exist_ok=True);proof.convert('RGB').save(STATE/view/'proof.png')
    print('Prepared authored facing:',view,flush=True)


def normals(views):
    client=StaticMapClient('http://127.0.0.1:8188')
    for view in views:
        if view=='southeast':continue
        for name in ['upper-body','lower-body','grip','offhand']:
            folder=STATE/view/name;folder.mkdir(parents=True,exist_ok=True)
            image=Image.open(OUT/view/(name+'.png')).convert('RGBA');image.save(folder/'doctor.png')
            matte=Image.new('RGBA',image.size,(22,29,40,255));matte.alpha_composite(image);matte.convert('RGB').save(folder/'doctor-conditioning.png')
            lab.OUT=folder;lab.STATE=folder;lab.normals('doctor',client)
            shutil.copy2(folder/'doctor_n.png',OUT/view/(name+'_n.png'))


def guide(path,view):
    angle=VIEWS.index(view)*math.tau/8;forward=np.array([math.cos(angle),0,math.sin(angle)])
    side=np.array([-forward[2],0,forward[0]])
    def project(v):return (384+v[0]*94,740-v[1]*94*.97+v[2]*94*.24)
    with av.open(str(path),'w') as output:
        stream=output.add_stream('libx264',rate=24);stream.width=stream.height=768;stream.pix_fmt='yuv420p'
        for i in range(72):
            im=Image.new('RGB',(768,768),'#161d28');draw=ImageDraw.Draw(im)
            for sign,offset,color in [(-1,math.pi,'#683d96'),(1,0,'#e45f22')]:
                phase=i/24*math.tau+offset
                hip=side*.48*sign+np.array([0,3.4,0]);ankle=side*.48*sign+forward*math.sin(phase)*.45+np.array([0,.15+max(0,math.cos(phase))*.22,0])
                delta=ankle-hip;bend=forward-delta*np.dot(forward,delta)/np.dot(delta,delta);bend/=np.linalg.norm(bend)
                knee=(hip+ankle)/2+bend*math.sqrt(max(0,1.7**2-np.dot(delta,delta)/4))
                for a,b,width in [(hip,knee,60),(knee,ankle,48),(ankle,ankle+forward*.5,42)]:
                    pa,pb=project(a),project(b);draw.line([pa,pb],fill=color,width=width)
                    for x,y in [pa,pb]:draw.ellipse((x-width/2,y-width/2,x+width/2,y+width/2),fill=color)
            draw.ellipse((330,410,438,450),fill='#246fae')
            for packet in stream.encode(av.VideoFrame.from_image(im)):output.mux(packet)
        for packet in stream.encode():output.mux(packet)


def gait_pack(views):
    pack=PACK/'gaits';refs=pack/'references';refs.mkdir(parents=True,exist_ok=True)
    for file in ['queue-api-template.json','queue-workflow-template.json']:
        shutil.copy2(ROOT/'export/comfyui/noir-pipeline/isolated-arms'/file,pack/file)
    Image.new('RGB',(64,64),(22,29,40)).save(refs/'calibration.png')
    rows=q.read_json(pack/'animation-queue-manifest.json') if (pack/'animation-queue-manifest.json').exists() else []
    for view in views:
        if view=='southeast':continue
        image=Image.open(OUT/view/'lower-body.png').convert('RGBA');bg=Image.new('RGBA',image.size,(22,29,40,255));bg.alpha_composite(image);bg.convert('RGB').save(refs/(view+'.png'))
        guide(refs/(view+'.mp4'),view)
        ident=f'{960+VIEWS.index(view)}-noir-{view}-paired-walk'
        prompt=f'''subject_definitions:
<Subject 1> is ONLY the isolated pelvis, trousers, two legs and boots in <Picture 1>. <Video 1> is the colored joint-motion reference. <Picture 2> is a neutral swatch.

summary:
[reference generation] Isolated paired-leg walk loop in the exact {view} facing.

retention_analysis:
<Picture 1>: fully_preserved - exact grayscale illustrated trousers and boots, camera view and scale.
<Video 1>: partially_preserved - transfer hip knee ankle motion and timing only, not diagram colors or geometry.

detailed_description:
Only pelvis and both legs. Waist socket stays pinned at the original position. Alternate walking steps in place, gentle heel-to-toe planting and visible knee bends. Constant leg lengths. Keep the exact {view} camera and facing; never turn to camera. All boots inside canvas. Match the first and last gait phase. Preserve broad charcoal planes, hard black ink shadows and sparse large angular folds. No head torso coat arms hands weapon or full person. No effects or camera motion. Empty uniform dark blue-gray background. No extra limbs, floating or sliding feet, anatomy changes or texture shimmer.

overall_soundscape:
Silent.

non_diegetic_music:
N/A'''
        row={'id':ident,'seconds':3,'fps':24,'subject_reference':view+'.png','item_reference':'calibration.png','motion_reference':view+'.mp4','prompt':prompt}
        rows=[r for r in rows if r['id']!=ident]+[row]
    q.atomic_json(pack/'animation-queue-manifest.json',rows)


if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('--views',nargs='+',default=VIEWS);p.add_argument('--normals',action='store_true');p.add_argument('--gaits',action='store_true');a=p.parse_args()
    for view in a.views:prepare_view(view)
    if a.gaits:gait_pack(a.views)
    if a.normals:normals(a.views)

"""Stationed 360 motion studies using the proven colored-joint reference method.

Eight one-second held views plus quarter-second camera transitions. The held
windows, not the turning intervals, are candidates for game-loop extraction.
"""
from pathlib import Path
import argparse
import math
import shutil
import av
import numpy as np
from PIL import Image,ImageDraw
import queue_h3_animations as q
from build_h3_sprite_pack import PALETTE
from comfy_persistent_client import PersistentClient

ROOT=Path(__file__).resolve().parents[2]
PACK=ROOT/'export/comfyui/noir-pipeline/motion-orbits'
STATE=ROOT/'.local/noir-motion-orbits'
NAMES=['southeast','south','southwest','west','northwest','north','northeast','east']


def frame(t,study,forced_station=None):
    station=min(7,int(t/1.25)) if forced_station is None else forced_station
    local=t-station*1.25 if forced_station is None else t
    turn=max(0,min(1,(local-1)/.25)) if forced_station is None else 0
    turn=turn*turn*(3-2*turn)
    angle=math.radians(45+(station+turn)*45)
    forward=np.array([math.cos(angle),0,math.sin(angle)]);side=np.array([-forward[2],0,forward[0]])
    pushing=study=='push-ready'
    striking=study=='baton-hit';falling=study=='death-shot'
    running=study in ['run','run-ready'];shooting=study in ['walk-fire','walk-ready','run-ready','turn-ready','push-ready','walk-baton','baton-hit','death-shot'];frequency=2 if running else 1
    phase=0 if study in ['turn-ready','push-ready','baton-hit','death-shot'] else local*math.tau*frequency;primitives=[];joints={}
    push_amount=max(0,min(1,(local-.35)/.45, (1.65-local)/.65)) if pushing else 0
    push_amount=push_amount*push_amount*(3-2*push_amount)
    def transformed(v):
        if falling:
            recoil=max(0,min(1,(local-.12)/.28));land=max(0,min(1,(local-1.0)/1.0))
            angle=.36*recoil+(math.pi/2-.36)*land
            relative=v-np.array([0,2.25,0]);front=np.dot(relative,forward);sideways=np.dot(relative,side)
            v=side*sideways+forward*(front*math.cos(angle)-relative[1]*math.sin(angle))+np.array([0,2.25*(1-land)+.27*land+front*math.sin(angle)+relative[1]*math.cos(angle),0])
        return v
    def project(v):
        v=transformed(v)
        return ((512 if falling else 384)+v[0]*94,730-v[1]*94*.97+v[2]*94*.24)
    def view_depth(v):
        point=transformed(v)
        return point[2]*.97+point[1]*.24 if falling else point[2]
    def bone(name,a,b,width):primitives.append(((view_depth(a)+view_depth(b))/2,'bone',[project(a),project(b),width,PALETTE[name]]))
    def sphere(at,radius,color):primitives.append((view_depth(at),'circle',[project(at),radius,color]))
    def box(center,width,height,depth,color):
        vertices=[center+side*x+np.array([0,y,0])+forward*z for x in [-width/2,width/2] for y in [-height/2,height/2] for z in [-depth/2,depth/2]]
        for indices in [[0,1,3,2],[4,5,7,6],[0,1,5,4],[2,3,7,6],[0,2,6,4],[1,3,7,5]]:
            points=[vertices[i] for i in indices];primitives.append((np.mean([view_depth(p) for p in points]),'polygon',[[project(p) for p in points],color]))
    for name,sign,offset in [('far',-1,math.pi),('near',1,0)]:
        p=phase+offset;hip=side*.38*sign+np.array([0,2.25,0])
        ankle=side*.38*sign+forward*math.sin(p)*(.65 if running else .42)+np.array([0,.13+max(0,math.cos(p))*(.38 if running else .20),0])
        delta=ankle-hip;bend=forward-delta*np.dot(forward,delta)/np.dot(delta,delta);bend/=np.linalg.norm(bend)
        knee=(hip+ankle)/2+bend*math.sqrt(max(0,1.16**2-np.dot(delta,delta)/4))
        bone(name+'_thigh',hip,knee,37);bone(name+'_shin',knee,ankle,29);bone(name+'_foot',ankle,ankle+forward*.42,24)
        joints[name+'_leg']=[hip.tolist(),knee.tolist(),ankle.tolist()]
    box(np.array([0,3.2,0]),1.5,2.0,.65,PALETTE['torso'])
    box(np.array([0,2.2,0]),1.05,.45,.5,PALETTE['pelvis'])
    sphere(np.array([0,4.65,0]),23,PALETTE['neck'])
    sphere(np.array([0,5.5,0]),95,PALETTE['head'])
    sphere(np.array([0,5.4,0])+forward*.94,20,'#e89c25')
    for name,sign,offset in [('far',-1,math.pi),('near',1,0)]:
        shoulder=side*.72*sign+np.array([0,4.05,0])
        if shooting and name=='near':
            elbow=side*.86*sign+np.array([0,2.95,0]);kick=max(0,math.sin(local*math.tau*3))**10 if study=='walk-fire' else 0
            fore_angle=.10+.06*kick
            wrist=elbow+forward*math.cos(fore_angle)*.985+np.array([0,math.sin(fore_angle)*.985,0])
            if striking:
                ready_elbow=elbow.copy();ready_wrist=wrist.copy()
                raised_elbow=side*.9+forward*-.15+np.array([0,4.3,0])
                raised_wrist=side*.9+forward*-.45+np.array([0,5.0,0])
                hit_elbow=side*.9+forward*.55+np.array([0,3.6,0])
                hit_wrist=side*.9+forward*1.15+np.array([0,3.0,0])
                a=max(0,min(1,(local-.35)/.35));b=max(0,min(1,(local-.70)/.20));c=max(0,min(1,(local-1.10)/.60))
                elbow=(ready_elbow*(1-a)+raised_elbow*a)*(1-b)+hit_elbow*b
                wrist=(ready_wrist*(1-a)+raised_wrist*a)*(1-b)+hit_wrist*b
                elbow=elbow*(1-c)+ready_elbow*c;wrist=wrist*(1-c)+ready_wrist*c
                baton_tip=wrist+forward*((-.35*(1-b)+.85*b)*(1-c))+np.array([0,(1.05*(1-b)-.75*b)*(1-c)+1.05*c,0])
                bone('near_hand',wrist,baton_tip,12)
            elif study in ['walk-baton','death-shot']:
                box(wrist+np.array([0,.5,0])+forward*.15,.14,1.15,.14,'#dac349')
            else:
                box(wrist+np.array([0,.25,0])+forward*.25,.20,.24,.8,'#00ff00')
                box(wrist+np.array([0,.03,0]),.18,.4,.18,'#00ff00')
        elif pushing and name=='far':
            upper_angle=push_amount*1.0
            elbow=shoulder+forward*math.sin(upper_angle)*1.13+np.array([0,-math.cos(upper_angle)*1.13,0])
            fore_angle=-math.pi/2+push_amount*(math.pi/2+.12)
            wrist=elbow+forward*math.cos(fore_angle)*.985+np.array([0,math.sin(fore_angle)*.985,0])
        else:
            swing=math.sin(phase+offset)*(.55 if running else .28)
            elbow=shoulder+forward*math.sin(swing)*1.13+np.array([0,-math.cos(swing)*1.13,0])
            wrist=elbow+forward*(.3 if running else .08)+np.array([0,-.65 if running else -.85,0])
        bone(name+'_upper_arm',shoulder,elbow,35);bone(name+'_forearm',elbow,wrist,29);sphere(wrist,15,PALETTE[name+'_hand'])
        if pushing and name=='far' and push_amount>.1:
            for finger in range(5):
                base=wrist+side*(finger-2)*.07
                tip=base+np.array([0,.25+(2-abs(finger-2))*.04,0])+side*(finger-2)*.035
                bone(name+'_hand',base,tip,7)
        joints[name]=dict(shoulder=shoulder.tolist(),elbow=elbow.tolist(),wrist=wrist.tolist())
    im=Image.new('RGB',(1024,1024) if falling else (768,768),'#14202b');draw=ImageDraw.Draw(im)
    for _,kind,values in sorted(primitives,key=lambda p:p[0]):
        if kind=='polygon':draw.polygon(values[0],fill=values[1])
        elif kind=='circle':
            (x,y),r,color=values;draw.ellipse((x-r,y-r,x+r,y+r),fill=color)
        else:
            a,b,width,color=values;draw.line([a,b],fill=color,width=width)
            for x,y in [a,b]:draw.ellipse((x-width/2,y-width/2,x+width/2,y+width/2),fill=color)
    if falling:im=im.resize((768,768),Image.Resampling.LANCZOS)
    return im,{'station':NAMES[int(station)%8],'held':local<1,'phase':phase,'joints':joints}


def prepare(study,half='full'):
    refs=PACK/'references';refs.mkdir(parents=True,exist_ok=True);records=[]
    offset=5 if half=='second' else 0;count=240 if half=='full' else 120
    suffix='-360' if half=='full' else '-orbit-'+half
    with av.open(str(refs/(study+suffix+'.mp4')),'w') as output:
        stream=output.add_stream('libx264',rate=24);stream.width=stream.height=768;stream.pix_fmt='yuv420p';stream.options={'crf':'12'}
        for i in range(count):
            im,record=frame(i/24+offset,study);records.append(record)
            for packet in stream.encode(av.VideoFrame.from_image(im)):output.mux(packet)
        for packet in stream.encode():output.mux(packet)
    names=NAMES if half=='full' else NAMES[0:4] if half=='first' else NAMES[4:8]
    q.atomic_json(refs/(study+suffix+'.json'),{'fps':24,'duration':count/24,'frames':records,
        'held_windows':[{'view':name,'first_frame':i*30,'last_frame':i*30+23} for i,name in enumerate(names)]})
    sheet=Image.new('RGB',(1536,384),'#39424b');d=ImageDraw.Draw(sheet)
    for i,name in enumerate(NAMES):
        im,_=frame(i*1.25+.5,study);sheet.paste(im.resize((192,192)),(i*192,0));d.text((i*192+5,195),name,fill='white')
    sheet.save(refs/(study+suffix+'-guide-review.png'))


def main():
    p=argparse.ArgumentParser();p.add_argument('--studies',nargs='+',default=['walk','run','walk-fire']);p.add_argument('--halves',nargs='+',choices=['first','second','full'],default=['first','second']);p.add_argument('--submit',action='store_true');p.add_argument('--priority',action='store_true');args=p.parse_args()
    refs=PACK/'references';refs.mkdir(parents=True,exist_ok=True);STATE.mkdir(parents=True,exist_ok=True)
    for file in ['queue-api-template.json','queue-workflow-template.json']:
        shutil.copy2(ROOT/'export/comfyui/noir-pipeline/isolated-arms'/file,PACK/file)
    source=Image.open(ROOT/'export/comfyui/noir-pipeline/references/scientist-gray-v1.png').convert('RGBA').resize((768,768),Image.Resampling.LANCZOS)
    bg=Image.new('RGBA',source.size,(22,29,40,255));bg.alpha_composite(source);bg.convert('RGB').save(refs/'scientist.png')
    shutil.copy2(ROOT/'export/comfyui/scientist-modular/references/proxy-grip.png',refs/'proxy-grip.png')
    Image.new('RGB',(64,64),(22,29,40)).save(refs/'calibration.png')
    rows=[]
    for study in args.studies:
      for half in args.halves:
        prepare(study,half);shooting=study=='walk-fire';number=({'walk':985,'run':986,'walk-fire':987}[study] if half=='full' else {'walk-fire':988,'walk':990,'run':992}[study]+(half=='second'))
        suffix='-orbit' if half=='full' else '-orbit-'+half
        start=NAMES[4] if half=='second' else NAMES[0]
        span='one complete revolution with eight held camera stations' if half=='full' else 'one half-revolution with four held camera stations, starting in the '+start+' view'
        action={'walk':'Walking in place at a steady ordinary pace, one complete step cycle per held view, natural restrained arm counter-swing, both hands empty.',
            'run':'Running in place, short energetic strides and two complete step cycles per held view, natural bent-arm counter-swing, both hands empty.',
            'walk-fire':'Walking in place while holding the green calibration pistol in his anatomical RIGHT hand at waist height. Fingers remain wrapped around the SAME rigid grip. Brief restrained physical shooting recoil three times per second; no drawn firing effects. Left arm stays relaxed with a modest natural counter-swing.'}[study]
        prompt=f'''subject_definitions:
<Subject 1> is the exact mad scientist in <Picture 1>. <Video 1> is a colored-joint motion and camera-orbit diagram. <Picture 2> {'defines the rigid green calibration pistol' if shooting else 'is a neutral background swatch'}.

summary:
[reference generation] Full-body {study} motion study viewed through {span}.

retention_analysis:
<Picture 1>: fully_preserved - exact identity, stocky compact anatomy, proportions, long white coat silhouette and flat grayscale illustration.
<Video 1>: partially_preserved - ONLY joint motion, timing, depth and camera-facing progression; ignore all diagram colors, shapes and mannequin appearance.

detailed_description:
{action}
The camera follows {span}, matching Video 1. At each view the camera holds steady for the full movement cycle shown before moving to the next view. Begin immediately at the {start} view shown by Video 1. The scientist walks or runs IN PLACE, never translating across the canvas. His head and torso retain the same world-facing direction; only the camera view changes. Genuine front, side and rear views. Fixed framing, full body visible, constant size and planted floor height.
Keep the pelvis and upper legs inside the coat outline, with coat panels overlapping the thighs exactly as in Picture 1. Coat keeps the same broad shape and length, never replaced by wide exposed trousers. Both arms attached naturally at shoulders, correct wrists and hands. Constant limb lengths, natural foot planting, no extra limbs or added accessories.
Exact graphic noir artwork: broad white hair and coat, pale-gray skin, black shirt and goggles, charcoal trousers and black boots. Hard large black ink planes, bold clean contours, sparse broad folds, no texture or gradients. {'Only the existing calibration pistol is green; its shape remains rigid throughout.' if shooting else 'The entire character remains strictly grayscale.'} Empty uniform dark blue-gray background. No text, particles, smoke or light effects.

overall_soundscape:
Silent.

non_diegetic_music:
N/A'''
        subject='scientist.png'
        if half=='second':
            back=ROOT/'.local/noir-turntables/reviewed/full/244fe27a-2a4c-4dab-998e-d5bd49a3a665/sample-08.png'
            if back.exists():shutil.copy2(back,refs/'scientist-back.png');subject='scientist-back.png'
        rows.append({'id':f'{number}-noir-{study}'+suffix,'seconds':10 if half=='full' else 5,'fps':24,'subject_reference':subject,
            'item_reference':'proxy-grip.png' if shooting else 'calibration.png','motion_reference':study+('-360' if half=='full' else suffix)+'.mp4','prompt':prompt})
    existing=q.read_json(PACK/'animation-queue-manifest.json') if (PACK/'animation-queue-manifest.json').exists() else []
    requested={r['id'] for r in rows};q.atomic_json(PACK/'animation-queue-manifest.json',[r for r in existing if r['id'] not in requested]+rows)
    jobs=q.prepare_jobs(PACK,rows,q.read_json(PACK/'queue-api-template.json'),q.read_json(PACK/'queue-workflow-template.json'),12,None,None,None,None)
    if args.submit:
        class PriorityClient(PersistentClient):
            def post(self,path,value):return super().post(path,{**value,'front':True} if path=='/prompt' and args.priority else value)
        client=PriorityClient('http://127.0.0.1:8188');q.check_server(client,jobs);q.submit_jobs(client,list(reversed(jobs)) if args.priority else jobs,STATE)
    print('Prepared',len(jobs),'stationed 360 motion studies, 12 steps, 24 fps source / 12 fps delivery.',flush=True)


if __name__=='__main__':main()

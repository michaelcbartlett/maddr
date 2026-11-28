"""Deterministic colored stick-figure videos for the illustrated H3 pipeline.

These are calibration diagrams, never the visible in-game character or hands.
"""
import json
import math
import av
import numpy as np
from PIL import Image, ImageDraw
from build_h3_sprite_pack import PALETTE

ANGLES={'east':0,'southeast':45,'south':90,'northeast':-45,'north':-90}


def project(p):
    return (384+float(p[0])*94,730-float(p[1])*94*.97+float(p[2])*94*.24)


def frame(t, direction, study):
    angle=math.radians(ANGLES[direction]);forward=np.array([math.cos(angle),0,math.sin(angle)])
    side=np.array([-forward[2],0,forward[0]])
    travel={'walk':forward,'backpedal':-forward,'strafe-left':-side,'strafe-right':side}.get(study,np.zeros(3))
    image=Image.new('RGB',(768,768),'#14202b');draw=ImageDraw.Draw(image);joints={}
    def limb(name,a,b,width):
        p,q=project(a),project(b);draw.line([p,q],fill=PALETTE[name],width=width)
        for x,y in [p,q]:draw.ellipse((x-width/2,y-width/2,x+width/2,y+width/2),fill=PALETTE[name])
    for label,sign,offset in [('far',-1,math.pi),('near',1,0)]:
        phase=t*math.tau*1.2+offset
        hip=side*.38*sign+np.array([0,2.25,0])
        ankle=side*.38*sign+travel*(math.sin(phase)*.42)+np.array([0,.13+max(0,math.cos(phase))*.20 if np.linalg.norm(travel)>0 else .13,0])
        delta=ankle-hip;middle=(hip+ankle)*.5
        bend=forward-delta*np.dot(forward,delta)/np.dot(delta,delta)
        bend/=np.linalg.norm(bend)
        knee=middle+bend*math.sqrt(max(0,1.16**2-np.dot(delta,delta)*.25))
        limb(label+'_thigh',hip,knee,37);limb(label+'_shin',knee,ankle,29)
        limb(label+'_foot',ankle,ankle+forward*.42,24)
        joints[label+'_leg']=[hip.tolist(),knee.tolist(),ankle.tolist()]
    torso=[project(side*x+np.array([0,y,0])) for x,y in [(-.75,4.20),(.75,4.20),(.58,2.15),(-.58,2.15)]]
    draw.polygon(torso,fill=PALETTE['torso'])
    cx,cy=project(np.array([0,5.5,0]));draw.ellipse((cx-95,cy-100,cx+95,cy+100),fill=PALETTE['head'])
    for label,sign in [('far',-1),('near',1)]:
        shoulder=side*.72*sign+np.array([0,4.05,0]);elbow=side*.85*sign+np.array([0,2.92,0])
        fore_angle=-math.pi/2
        prop=False
        if study=='hold-micro' and label=='near':
            k=max(0,min(1,(t-.5)/1.0));k=k*k*(3-2*k)
            fore_angle=-math.pi/2+(math.pi/2+.08)*k
            if t>1.5:fore_angle+=math.sin(t*math.tau*.5)*math.radians(3)
            prop=True
        if study=='palm-push' and label=='far':
            k=max(0,1-abs(t-1.6)/.65)
            fore_angle=-math.pi/2+(math.pi/2+.14)*k
        wrist=elbow+(forward*math.cos(fore_angle)+np.array([0,math.sin(fore_angle),0]))*.98
        limb(label+'_upper_arm',shoulder,elbow,35);limb(label+'_forearm',elbow,wrist,29)
        wx,wy=project(wrist)
        if prop:
            dx,dy=project(wrist+forward*.5);a=math.atan2(dy-wy,dx-wx)
            # Match the established green calibration-pistol handle geometry.
            points=[(wx+x*math.cos(a)-y*math.sin(a),wy+x*math.sin(a)+y*math.cos(a)) for x,y in [(-8,-25),(77,-25),(77,-5),(12,-5),(12,20),(-8,20)]]
            draw.polygon(points,fill='#00ff00')
        draw.ellipse((wx-13,wy-14,wx+13,wy+14),fill=PALETTE[label+'_hand'])
        if study=='palm-push' and label=='far':
            for i in range(5):
                a=-1.3+i*.45;draw.line([(wx,wy),(wx+math.cos(a)*24,wy+math.sin(a)*24)],fill=PALETTE[label+'_hand'],width=7)
        joints[label]=dict(shoulder=shoulder.tolist(),elbow=elbow.tolist(),wrist=wrist.tolist())
    return image,joints


def video(path, direction, study):
    records=[]
    with av.open(str(path),'w') as output:
        stream=output.add_stream('libx264',rate=24);stream.width=768;stream.height=768
        stream.pix_fmt='yuv420p';stream.options={'crf':'12'}
        for i in range(120):
            image,joints=frame(i/24,direction,study);records.append(joints)
            for packet in stream.encode(av.VideoFrame.from_image(image)):output.mux(packet)
        for packet in stream.encode():output.mux(packet)
    path.with_suffix('.json').write_text(json.dumps({'fps':24,'frames':records}),encoding='utf-8')
    image,_=frame(2.0,direction,study);image.save(path.with_suffix('.png'))

"""Isolated illustrated limbs, using the proven elbow-guide mechanics; no body."""
import hashlib
import json
import math
import shutil
from pathlib import Path
import av
from PIL import Image,ImageDraw
from build_h3_sprite_pack import arm_pose, PALETTE
from noir_pipeline import STYLE, DEFAULT_ANIMATION_STEPS
import queue_h3_animations as q

ROOT=Path(__file__).resolve().parents[2]
OUT=ROOT/'export/comfyui/noir-pipeline/isolated-arms'


def guide(path,kind):
    records=[]
    # These source-pose joints are authored on the isolated 1280-square masters.
    raw=((300,400),(260,720),(620,840)) if kind=='grip' else ((180,470),(340,760),(810,720))
    shoulder,elbow,wrist=[(x*.6,y*.6) for x,y in raw]
    upper=math.dist(shoulder,elbow);fore=math.dist(elbow,wrist)
    base_upper=math.atan2(elbow[1]-shoulder[1],elbow[0]-shoulder[0])
    base_fore=math.atan2(wrist[1]-elbow[1],wrist[0]-elbow[0])
    with av.open(str(path),'w') as output:
        stream=output.add_stream('libx264',rate=24);stream.width=stream.height=768
        stream.pix_fmt='yuv420p';stream.options={'crf':'12'}
        for i in range(120):
            image=Image.new('RGB',(768,768),'#14202b');draw=ImageDraw.Draw(image)
            _,legacy_bend=arm_pose(i/24,'elbow')
            amount=legacy_bend/120.0
            ua=base_upper+(math.radians(2)*amount if kind=='offhand' else 0)
            fa=base_fore+math.radians(legacy_bend*(.05 if kind=='grip' else .12))
            a=shoulder;b=(a[0]+math.cos(ua)*upper,a[1]+math.sin(ua)*upper)
            c=(b[0]+math.cos(fa)*fore,b[1]+math.sin(fa)*fore)
            for name,p,r,width in [('near_upper_arm',a,b,74),('near_forearm',b,c,56)]:
                draw.line([p,r],fill=PALETTE[name],width=width)
                for x,y in [p,r]:draw.ellipse((x-width/2,y-width/2,x+width/2,y+width/2),fill=PALETTE[name])
            if kind=='grip':
                draw.polygon([(c[0]+x,c[1]+y) for x,y in [(-12,-62),(260,-62),(260,-20),(35,-20),(35,36),(-12,36)]],fill='#00ff00')
            draw.ellipse((c[0]-30,c[1]-32,c[0]+30,c[1]+32),fill=PALETTE['near_hand'])
            if kind=='offhand':
                for finger in range(5):
                    angle=-1.25+finger*.42
                    draw.line([c,(c[0]+math.cos(angle)*64,c[1]+math.sin(angle)*64)],fill=PALETTE['near_hand'],width=13)
            records.append({'shoulder':a,'elbow':b,'wrist':c})
            if i==60:image.save(path.with_suffix('.png'))
            for packet in stream.encode(av.VideoFrame.from_image(image)):output.mux(packet)
        for packet in stream.encode():output.mux(packet)
    q.atomic_json(path.with_suffix('.json'),{'fps':24,'source_mechanics':'build_h3_sprite_pack.arm_pose(elbow)',
        'upper_length':upper,'fore_length':fore,'frames':records})


def main():
    refs=OUT/'references';refs.mkdir(parents=True,exist_ok=True)
    base=ROOT/'export/comfyui/scientist-modular'
    for name in ['queue-api-template.json','queue-workflow-template.json']:shutil.copy2(base/name,OUT/name)
    template=q.read_json(OUT/'queue-api-template.json')
    q.one_node(template,'BasicScheduler')[1]['inputs']['steps']=DEFAULT_ANIMATION_STEPS
    for node in template.values():
        if node['class_type']=='DaSiWa_LTX2LoraLoader':
            stack=json.loads(node['inputs']['stack_data'])
            for row in stack:
                if row.get('lora')=='H3_Combat_V2.safetensors':row['on']=False
            node['inputs']['stack_data']=json.dumps(stack)
    q.atomic_json(OUT/'queue-api-template.json',template)
    ui=q.read_json(OUT/'queue-workflow-template.json')
    def quiet_ui(graph):
        for node in graph.get('nodes',[]):
            if node.get('type')=='DaSiWa_LTX2LoraLoader':
                values=node.get('widgets_values',[])
                if values:
                    stack=json.loads(values[0])
                    for row in stack:
                        if row.get('lora')=='H3_Combat_V2.safetensors':row['on']=False
                    values[0]=json.dumps(stack)
        for child in graph.get('definitions',{}).get('subgraphs',[]):quiet_ui(child)
    quiet_ui(ui);q.atomic_json(OUT/'queue-workflow-template.json',ui)
    shutil.copy2(base/'references/proxy-grip.png',refs/'proxy-grip.png')
    Image.new('RGB',(64,64),(22,29,40)).save(refs/'calibration.png')
    legacy={}
    for name in ['puppet-elbow.mp4','puppet-far-elbow-behind-head-v2.mp4','puppet-shoulder.mp4','puppet-shoulder-behind-head-v2.mp4']:
        source=base/'references'/name;shutil.copy2(source,refs/('legacy-'+name))
        legacy[name]=hashlib.sha256(source.read_bytes()).hexdigest()
    rows=[]
    for number,kind in [(952,'grip'),(953,'offhand')]:
        source=refs/(kind+'-master.png');rgba=Image.open(source).convert('RGBA').resize((768,768),Image.Resampling.LANCZOS)
        matte=Image.new('RGBA',rgba.size,(22,29,40,255));matte.alpha_composite(rgba)
        matte.convert('RGB').save(refs/(kind+'.png'))
        motion='isolated-'+kind+'-guide.mp4';guide(refs/motion,kind)
        prop=kind=='grip'
        action=('Keep the fingers wrapped around the SAME rigid green handle throughout. Only the elbow makes the tiny 6-degree aiming adjustment shown in Video 1; shoulder cap stays pinned. This is already a holding pose: no raise from rest or prop appearance transition.' if prop else 'One organic bare hand stays open for a short elbow-driven forward palm push and return, exactly following Video 1. The sleeve remains white and skin remains gray throughout. There are NO held objects or green parts anywhere.')
        prompt=f'''subject_definitions:
<Subject 1> is ONE isolated illustrated sleeve, cuff and human hand in <Picture 1>. It is a finished modular costume layer, NOT a full person. <Picture 2> {'defines the same green calibration pistol already held' if prop else 'is a neutral calibration swatch only'}. <Video 1> is an isolated colored joint-motion diagram.

summary:
[reference generation] Isolated {'gripping arm micro-aim' if prop else 'empty off-arm palm push'} costume layer.

retention_analysis:
<Picture 1>: fully_preserved - only the parts present, exact grayscale artwork, closed cloth shoulder cap, natural fingers, silhouette and scale.
<Picture 2>: {'fully_preserved - rigid green proxy and grip' if prop else 'not_preserved - never render an object'}.
<Video 1>: partially_preserved - transfer shoulder/elbow/wrist motion and timing only. Ignore diagram colors and geometric appearance.

detailed_description:
{action}
The complete subject is ONLY one detached illustrated arm costume piece. No head, face, hair, neck, torso, coat body, pelvis, legs, second arm or person may appear. Rounded closed white-cloth cap at shoulder, no anatomy at that end. Natural human forearm and hand, never a mechanical limb, pipe, cylinder, gadget or glove. Preserve the style of Picture 1: bold clean ink contours, broad white sleeve planes, gray skin and black shadow shapes.
Constant bone lengths and attached wrist. Shoulder cap fixed. Match the guide while keeping the exact supplied starting pose, camera and framing. Full sleeve, fingers and {'proxy' if prop else 'palm'} always within the canvas. Empty uniform dark blue-gray background. No magic, firing, flashes, sparks, electricity, colored cuff, particles, smoke, glow, text, blur or added texture.

overall_soundscape:
Silent.

non_diegetic_music:
N/A'''
        ident=f'{number}-noir-isolated-{kind}'
        rows.append({'id':ident,'seconds':5,'fps':24,'subject_reference':kind+'.png',
            'item_reference':'proxy-grip.png' if prop else 'calibration.png','motion_reference':motion,'prompt':prompt})
        (OUT/(ident+'-prompt.txt')).write_text(prompt+'\n',encoding='utf-8')
    q.atomic_json(OUT/'animation-queue-manifest.json',rows)
    q.atomic_json(OUT/'guide-provenance.json',{'legacy_reference_hashes':legacy,'active_guides':'isolated reduced-range elbow mechanics',
        'behind_head_guides':'retained for depth/occlusion studies, not used as full overhead sweeps in these waist-level shots',
        'steps':DEFAULT_ANIMATION_STEPS,'source_fps':24,'delivery_fps':12,
        'combat_lora':False,'motion_repair_lora':True,'reason':'Quiet limb studies must not invent weapon effects or props.'})
    print('Prepared two isolated-arm jobs at',DEFAULT_ANIMATION_STEPS,'steps. No jobs queued.')

if __name__=='__main__':main()

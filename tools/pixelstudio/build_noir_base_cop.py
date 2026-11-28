"""Prepare eight reviewed ink-cop views and fixed-camera H3 walking studies."""
from pathlib import Path
import argparse,hashlib,shutil
import av
from PIL import Image,ImageDraw
import queue_h3_animations as q
from build_noir_ready_poses import fit
from build_noir_motion_orbits import frame,NAMES
from comfy_persistent_client import PersistentClient
import noir_cop_profile as profile

ROOT=Path(__file__).resolve().parents[2]
PACK=profile.pack()
STATE=profile.state()
VIEWS=['east','southeast','south','southwest','west','northwest','north','northeast']

def main():
    p=argparse.ArgumentParser();p.add_argument('--sheet',type=Path);p.add_argument('--views',nargs='+',choices=VIEWS,default=VIEWS);p.add_argument('--submit',action='store_true');a=p.parse_args()
    refs=PACK/'references';refs.mkdir(parents=True,exist_ok=True);STATE.mkdir(parents=True,exist_ok=True)
    sheet=a.sheet or refs/'turnaround-v2.png'
    image=Image.open(sheet).convert('RGBA');width,height=image.size
    if not 1.7<width/height<2.3:raise ValueError('Expected the reviewed four-column/two-row turnaround')
    if image.getchannel('A').getextrema()[0]>0:raise ValueError('Source sheet must retain its generated transparency')
    metadata=[];board=Image.new('RGB',(4*256,2*280),'#39424b');draw=ImageDraw.Draw(board)
    for i,view in enumerate(VIEWS):
        cell=image.crop((i%4*width//4,i//4*height//2,(i%4+1)*width//4,(i//4+1)*height//2))
        body,transform=fit(cell);folder=STATE/view/'pose';folder.mkdir(parents=True,exist_ok=True)
        body.save(folder/'doctor.png');body.save(refs/(view+'-master.png'))
        bg=Image.new('RGBA',(768,768),(22,29,40,255));bg.alpha_composite(body)
        bg.convert('RGB').save(folder/'doctor-conditioning.png');bg.convert('RGB').save(refs/(view+'.png'))
        board.paste(bg.convert('RGB').resize((256,256)),(i%4*256,i//4*280));draw.text((i%4*256+5,i//4*280+258),view,fill='white')
        metadata.append({'name':view,'folder':view,'source_sha256':hashlib.sha256(body.tobytes()).hexdigest(),'transform':transform,'reviewed':True,'weapon':'right-hand revolver' if profile.DETECTIVE else 'right-hand baton'})
    board.save(STATE/'pose-review.png')
    q.atomic_json(STATE/'directions.json',{'views':metadata,'source_sheet':str(sheet.resolve()),'sheet_sha256':hashlib.sha256(sheet.read_bytes()).hexdigest()})
    for name in ['queue-api-template.json','queue-workflow-template.json']:shutil.copy2(ROOT/'export/comfyui/noir-pipeline/isolated-arms'/name,PACK/name)
    Image.new('RGB',(64,64),(22,29,40)).save(refs/'calibration.png')
    rows=[]
    for view in a.views:
        motion=view+'-baton-walk-guide.mp4'
        with av.open(str(refs/motion),'w') as output:
            stream=output.add_stream('libx264',rate=24);stream.width=stream.height=768;stream.pix_fmt='yuv420p';stream.options={'crf':'12'}
            for i in range(72):
                diagram,_=frame(i/24,'walk-baton',NAMES.index(view))
                for packet in stream.encode(av.VideoFrame.from_image(diagram)):output.mux(packet)
            for packet in stream.encode():output.mux(packet)
        rear=view in ['northwest','north','northeast']
        prompt=f'''subject_definitions:
<Subject 1> is the exact grayscale police officer in <Picture 1>, viewed from the {'BACK, never from the front' if rear else view+' camera'}. <Video 1> is a colored-joint walking timing diagram. <Picture 2> is only a neutral background swatch.

summary:
[reference generation] Fixed {view} view of one police officer walking IN PLACE with his baton.

retention_analysis:
<Picture 1>: fully_preserved - exact {'back of head, rear cap and shirt' if rear else 'face, cap and stern expression'}, stocky angular proportions, shirt, rolled sleeves, radio, belt, gloves, trousers, boots and rigid black baton.
<Video 1>: partially_preserved - transfer alternating leg joints, foot planting and modest empty-left-arm counter-swing only. Ignore mannequin proportions, colors and prop appearance.

detailed_description:
Walk IN PLACE through three complete natural alternating steps. Both boots visibly lift, pass one another, plant heel-to-toe and trade front/back positions; knees bend naturally. No planted stationary feet, sliding a single boot or only bobbing the torso. Pelvis stays centered and body size stays constant. Keep the EXACT {view} view throughout: locked camera, no orbit, no independent body turning, no zoom or translation. Level head with only slight gait bob. Preserve the exact source silhouette, uniform and short stocky limbs.
The anatomical RIGHT hand stays wrapped around the SAME rigid BLACK baton at the same comfortable waist-height ready position. Wrist may tilt by two degrees, but never exchange hands or bend/melt the baton. The empty LEFT arm counter-swings modestly. The baton is not a pistol, sword or flashlight. No attacks or gestures. Preserve the reference's arm occlusion; an occluded far baton is correct. No green or colored prop may appear.
Strict graphic noir grayscale: pale gray skin, mid-gray shirt and trousers, charcoal cap, black gloves/boots/baton, gray badge. Large broad black negative-space shadow planes, clean bold contours, few simple folds. No blue/gold/tan, texture, hatching, fine details or realistic gradients. Full figure always within generous margins, feet at the same floor height. Flat dark blue-gray background. No flashes, particles, smoke, text, labels, scenery, extra objects or lighting reflections. First and last gait phase match.
{'REAR VIEW IS MANDATORY: Keep only the BACK of the hat, hair and shirt visible throughout. No eyes, face, goggles, nose or chest badge may be invented on the back of his head/body. The radio stays on the right shoulder. In straight rear view the baton arm is on image RIGHT; in rear-left view the near LEFT arm is empty and the far RIGHT baton is partially hidden by the torso.' if rear else ''}

overall_soundscape:
Silent.

non_diegetic_music:
N/A'''
        rows.append({'id':f'{860+VIEWS.index(view)}-noir-base-cop-{view}-walk','seconds':3,'fps':24,'subject_reference':view+'.png','item_reference':'calibration.png','motion_reference':motion,'prompt':prompt,'view':view,'gait':'walk'})
    rows=profile.adapt_rows(rows)
    old=q.read_json(PACK/'animation-queue-manifest.json') if (PACK/'animation-queue-manifest.json').exists() else []
    ids={r['id'] for r in rows};q.atomic_json(PACK/'animation-queue-manifest.json',[r for r in old if r['id'] not in ids]+rows)
    jobs=q.prepare_jobs(PACK,rows,q.read_json(PACK/'queue-api-template.json'),q.read_json(PACK/'queue-workflow-template.json'),12,None,None,None,None)
    if a.submit:
        client=PersistentClient('http://127.0.0.1:8188');q.check_server(client,jobs);q.submit_jobs(client,jobs,STATE)
    print('Prepared',len(jobs),'fixed-view base cop walks at 12 inference steps.',flush=True)

if __name__=='__main__':main()

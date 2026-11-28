"""Fixed-camera left-palm shove studies for the camera-facing 170-degree fan."""
from pathlib import Path
import argparse
import shutil
import av
from PIL import Image
import queue_h3_animations as q
from build_noir_motion_orbits import frame,NAMES
from comfy_persistent_client import PersistentClient

ROOT=Path(__file__).resolve().parents[2]
PACK=ROOT/'export/comfyui/noir-pipeline/ready-pushes'
STATE=ROOT/'.local/noir-ready-pushes'
VIEWS=['east','southeast','south','southwest','west','northwest','north','northeast']

def main():
    p=argparse.ArgumentParser();p.add_argument('--views',nargs='+',choices=VIEWS,default=VIEWS);p.add_argument('--submit',action='store_true');a=p.parse_args()
    refs=PACK/'references';refs.mkdir(parents=True,exist_ok=True);STATE.mkdir(parents=True,exist_ok=True)
    for name in ['queue-api-template.json','queue-workflow-template.json']:
        shutil.copy2(ROOT/'export/comfyui/noir-pipeline/isolated-arms'/name,PACK/name)
    Image.new('RGB',(64,64),(22,29,40)).save(refs/'calibration.png')
    rows=[]
    for view in a.views:
        source=Image.open(ROOT/'godot/art/noir-ready-doctor'/view/'with-proxy.png').convert('RGBA')
        background=Image.new('RGBA',source.size,(22,29,40,255));background.alpha_composite(source);background.convert('RGB').save(refs/(view+'.png'))
        motion=view+'-left-palm-guide.mp4'
        with av.open(str(refs/motion),'w') as output:
            stream=output.add_stream('libx264',rate=24);stream.width=stream.height=768;stream.pix_fmt='yuv420p';stream.options={'crf':'12'}
            for i in range(72):
                image,_=frame(i/24,'push-ready',NAMES.index(view))
                for packet in stream.encode(av.VideoFrame.from_image(image)):output.mux(packet)
            for packet in stream.encode():output.mux(packet)
        prompt=f'''subject_definitions:
<Subject 1> is the exact scientist in <Picture 1>. <Video 1> is a colored-joint guide of the anatomical LEFT empty arm extending an open palm and returning. <Picture 2> is only a background swatch.

summary:
[reference generation] One brisk LEFT-handed open-palm shove, fixed {view} camera.

retention_analysis:
<Picture 1>: fully_preserved - exact identity, grayscale ink artwork, stocky proportions, white coat silhouette, black goggles, right-hand green pistol and camera.
<Video 1>: partially_preserved - transfer only LEFT shoulder/elbow/wrist articulation and gesture timing. Never copy mannequin colors or geometry.

detailed_description:
Begin in the exact ready pose. Keep the anatomical RIGHT hand holding the SAME inert green calibration pistol at waist height throughout. The gray right fingers remain wrapped around its grip. The right arm and gun stay still, with at most a two-degree natural wrist tilt. Never fire or raise the gun.
ONLY the anatomical LEFT empty arm acts: lift the forearm, open ONE natural hand, thrust the palm forward firmly in the scientist's facing direction, briefly hold full extension, then bend the elbow and lower it back to the original resting pose. Exactly five attached fingers with a slightly spread palm and relaxed thumb. No second palm, extra fingers or detached wrist. Do not wave, punch with a fist, point or switch hands.
Start the gesture at 0.35 seconds, reach full extension near 0.8 seconds, recover to the original pose by 1.65 seconds. Hold the starting pose for the remainder. Both boots stay planted. Head, body, legs, coat panels and RIGHT weapon arm remain stable. Keep the entire sleeve, fingers, hair and boots inside the canvas. Natural shoulder attachment and constant limb lengths. Where the body occludes the left arm, respect that overlap.
The camera is LOCKED to the exact {view} view in Picture 1: never orbit, turn, zoom or translate. Full character at constant size. Broad flat white and black ink shapes, pale-gray skin, charcoal trousers, no fine texture or gradients. Only the existing proxy pistol is green. Uniform dark blue-gray backdrop. No magic, beams, flashes, smoke, particles, motion blur, text or new objects. The game renders all effects separately.

overall_soundscape:
Silent.

non_diegetic_music:
N/A'''
        if view in ['northwest','north','northeast']:
            prompt+='''\nREAR CAMERA AND OCCLUSION: Preserve the exact rear-facing reference. Show the BACK of the hair, neck, coat and sleeves throughout. Never rotate the head or torso toward the viewer. The LEFT arm shoves away from this camera, in front of the scientist's chest: much of that forearm, palm and fingers can correctly disappear behind his own torso. Show the left shoulder/elbow motion without dragging the palm around to the back of his coat. Anatomical RIGHT arm keeps the inert pistol; never swap hands. In the northwest view the large near LEFT hand starts EMPTY and the far RIGHT pistol may be entirely hidden by the torso; do not invent a visible raised pistol beside his head.\n'''
        if view=='north':
            prompt=prompt.replace('the exact scientist in <Picture 1>','the exact BACK VIEW in <Picture 1>, seen strictly from BEHIND for the entire clip')
            prompt=prompt.replace('black goggles, right-hand green pistol','back of his hair covering the entire face, rear coat panels, far right-hand green pistol')
            prompt=prompt.replace('Begin in the exact ready pose.','REAR VIEW ONLY: Picture 1 is his BACK. The face, eyes, nose, mouth, glasses and front of the shirt are completely invisible throughout. Never interpret the back of his hair as a face or draw goggles on the back of his head. Retain the uninterrupted white BACK of the coat. The right arm is on the RIGHT of the image, and the empty left arm starts on the LEFT. Keep this exact rear silhouette while that left elbow gestures forward AWAY from the camera, mostly hidden behind his back. Begin in this exact rear ready pose.')
        rows.append({'id':f'{920+VIEWS.index(view)}-noir-{view}-left-palm-shove','seconds':3,'fps':24,'subject_reference':view+'.png','item_reference':'calibration.png','motion_reference':motion,'prompt':prompt,'view':view,'gait':'push'})
    old=q.read_json(PACK/'animation-queue-manifest.json') if (PACK/'animation-queue-manifest.json').exists() else []
    ids={r['id'] for r in rows};q.atomic_json(PACK/'animation-queue-manifest.json',[r for r in old if r['id'] not in ids]+rows)
    jobs=q.prepare_jobs(PACK,rows,q.read_json(PACK/'queue-api-template.json'),q.read_json(PACK/'queue-workflow-template.json'),12,None,None,None,None)
    if a.submit:
        client=PersistentClient('http://127.0.0.1:8188');q.check_server(client,jobs);q.submit_jobs(client,jobs,STATE)
    print('Prepared',len(jobs),'left-palm shove studies; 12 steps, 24fps source / 15fps delivery.',flush=True)

if __name__=='__main__':main()

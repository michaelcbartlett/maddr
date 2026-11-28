"""Eight backward blaster deaths, with room for whole-body airborne poses."""
from pathlib import Path
import argparse,shutil
import av
from PIL import Image
import queue_h3_animations as q
from build_noir_base_cop import ROOT,VIEWS
from comfy_persistent_client import PersistentClient
from build_noir_motion_orbits import frame,NAMES
import noir_cop_profile as profile
PACK=profile.pack('-shot-deaths')
STATE=profile.state('-shot-deaths')

def main():
    p=argparse.ArgumentParser();p.add_argument('--views',nargs='+',choices=VIEWS,default=VIEWS);p.add_argument('--submit',action='store_true');p.add_argument('--guided',action='store_true');p.add_argument('--priority',action='store_true');a=p.parse_args()
    refs=PACK/'references';refs.mkdir(parents=True,exist_ok=True);STATE.mkdir(parents=True,exist_ok=True)
    for name in ['queue-api-template.json','queue-workflow-template.json']:shutil.copy2(ROOT/'export/comfyui/noir-pipeline/isolated-arms'/name,PACK/name)
    Image.new('RGB',(64,64),(22,29,40)).save(refs/'calibration.png')
    backward=['screen LEFT','away from camera and screen LEFT','AWAY from camera','away from camera and screen RIGHT','screen RIGHT','toward camera and screen RIGHT','TOWARD camera','toward camera and screen LEFT']
    rows=[]
    for view in a.views:
        source=Image.open(profile.pack()/'references'/(view+'-master.png')).convert('RGBA')
        scale=380/680;small=source.resize((round(768*scale),round(768*scale)),Image.Resampling.LANCZOS)
        canvas=Image.new('RGBA',(768,768),(22,29,40,255));canvas.alpha_composite(small,(round(384-384*scale),round(650-730*scale)));canvas.convert('RGB').save(refs/(view+'.png'))
        rear=view in ['northwest','north','northeast']
        prompt=f'''subject_definitions:
<Subject 1> is the exact grayscale officer in <Picture 1>, initially seen from the fixed {view} {'REAR' if rear else ''} view. <Picture 2> is calibration only.

summary:
[reference generation] Forceful BACKWARD blaster-impact death: airborne recoil, limp landing, held corpse.

retention_analysis:
<Picture 1>: fully_preserved - exact {'back of cap/head and rear shirt' if rear else 'square jaw, cap and stern face'}, graphic ink artwork, radio, rolled sleeves, belt, gloves, boots, rigid right-hand black baton and compact proportions. Keep the SMALL reference size, constant scale and generous empty margins.

detailed_description:
One complete officer in the exact initial {view} pose. At 0.12 seconds the chest snaps BACKWARD and the attached head tilts back. Arch the torso, lift BOTH boots off the invisible floor and bend knees and elbows loosely, reaching a readable limp airborne recoil by 0.40 seconds. Hold that complete airborne pose through 1.0 seconds. From 1.05 seconds tip the whole attached body onto his BACK/near side, land limp by 2.0 seconds with one short settling bounce, and stay completely still from 2.2 through 3.0. Backward is opposite his initial facing: {backward[VIEWS.index(view)]}. This must read as a violent shot knockback, never a forward kneeling collapse, seated pose, crouch or recovery.
BODY POSES ONLY: root stays near canvas center; the game supplies flight distance, gravity and impact effects. Keep the EXACT SMALL source size even when fallen. Never zoom or enlarge him. Entire cap, hands, boots, baton and final body stay inside the empty canvas. Fixed camera and viewing angle throughout. Maintain constant anatomy and limb lengths. Keep baton, hat and all clothing attached; the anatomical right hand retains the same baton. No swapped hands, extra props, detached accessories, duplicated or stretched limbs.
Strict grayscale graphic noir, large flat black negative-space cuts, bold contours and few broad gray planes. No fine texture, pixel art, gradients or realistic rendering. {'Start from the actual back of his head and shirt: no invented facial features on the back. Surfaces may only become visible through the physical backward fall, never a camera change.' if rear else 'Preserve the original face and costume identity throughout the physical fall.'} Flat dark blue-gray background. No scenery, floor shadow, projectile, beam, flash, smoke, particles, blood or text.

overall_soundscape:
Silent.

non_diegetic_music:
N/A'''
        if view == 'northwest':
            prompt += '''
CRITICAL NORTHWEST CORRECTION: This is a FRONT/CHEST impact viewed from behind the officer. The invisible incoming force is from the upper-left, in front of his chest, NOT from the camera and NOT into his back. First throw his shoulders and head TOWARD THE CAMERA AND SCREEN RIGHT, behind his hips. His face points upward as his chest arches open. His heels lead toward the lower-right and he lands on his BACK with chest facing upward. Never pitch his head forward away from camera, never land chest-down or face-down. Do not draw any impact star, speed line, streak or hit mark anywhere on his back. The reference is a rear camera view, not a rear hit location.
'''
        rows.append({'id':f'{870+VIEWS.index(view)}-noir-base-cop-{view}-death-shot','seconds':3,'fps':24,'subject_reference':view+'.png','item_reference':'calibration.png','prompt':prompt,'view':view,'gait':'death-shot','reference_height':380,'ground':650})
        if a.guided:
            motion=view+'-fall-guide.mp4'
            with av.open(str(refs/motion),'w') as output:
                stream=output.add_stream('libx264',rate=24);stream.width=stream.height=768;stream.pix_fmt='yuv420p';stream.options={'crf':'12'}
                for tick in range(72):
                    diagram,_=frame(tick/24,'death-shot',NAMES.index(view))
                    for packet in stream.encode(av.VideoFrame.from_image(diagram)):output.mux(packet)
                for packet in stream.encode():output.mux(packet)
            rows[-1]['motion_reference']=motion
            rows[-1]['prompt']=f'''subject_definitions:
<Subject 1> is the small grayscale officer in <Picture 1>, fixed {view} view. <Video 1> is a full-body joint-motion guide for falling onto his BACK. <Picture 2> is calibration only.

summary:
[reference generation] One backward airborne fall, landing supine with face toward the sky.

retention_analysis:
<Picture 1>: fully_preserved - exact compact stocky officer, cap, radio, uniform, gloves, boots, anatomical RIGHT-hand rigid BLACK baton, large flat ink planes, small size and empty margins.
<Video 1>: partially_preserved - transfer ONLY the full-body rotation, limb articulation, timing and fixed camera. Ignore diagram colors, mannequin proportions and large drawing size.

detailed_description:
Start in the exact reference pose. Follow the guide's backward body rotation: chest arches up and the BACK of his shoulders moves {backward[VIEWS.index(view)]}, behind his heels. Lift both boots into a brief airborne recoil at 0.4 seconds and hold through 1.0. From 1.0 to 2.0 continue rotating backward onto his SPINE. At the end the BACK of his head and shoulder blades touch the floor, his chest and FACE point UP toward the sky, knees loose. The guide shows the actual geometric rotation. Keep the same world-facing orientation as the reference and the same camera: the head tilts backward, it does not nod forward toward the chest. Surfaces becoming visible must follow this physical rotation. Hold the limp supine body still from 2.2 through 3.0.
The pelvis stays near canvas center and original feet stay near the same ground line; the game supplies flight distance. Maintain the EXACT SMALL source size even when fallen. Keep the complete cap, head, hands, boots and rigid baton inside generous canvas margins throughout. Preserve attached anatomy and constant limb lengths. Right hand retains its baton, empty left hand remains empty. {'Initially show the real BACK of cap, head and uniform. The face only becomes visible as his head physically tilts back and looks skyward.' if rear else 'Preserve his exact face and costume.'}
Only the solid officer and rigid baton move. Uniform empty dark blue-gray backdrop stays unchanged in every frame. Broad flat grayscale graphic noir shapes, solid black negative-space cuts and simple gray planes. Body articulation only. Silent, fixed camera, constant scale and framing.

overall_soundscape:
Silent.

non_diegetic_music:
N/A'''
    rows=profile.adapt_rows(rows)
    old=q.read_json(PACK/'animation-queue-manifest.json') if (PACK/'animation-queue-manifest.json').exists() else []
    ids={r['id'] for r in rows};q.atomic_json(PACK/'animation-queue-manifest.json',[r for r in old if r['id'] not in ids]+rows)
    jobs=q.prepare_jobs(PACK,rows,q.read_json(PACK/'queue-api-template.json'),q.read_json(PACK/'queue-workflow-template.json'),12,None,None,None,None)
    if a.submit:
        class ShotClient(PersistentClient):
            def post(self,path,value):return super().post(path,{**value,'front':True} if path=='/prompt' and a.priority else value)
        client=ShotClient('http://127.0.0.1:8188');q.check_server(client,jobs);q.submit_jobs(client,list(reversed(jobs)) if a.priority else jobs,STATE)
    print('Prepared',len(jobs),'backward shot deaths; status deaths remain separate.',flush=True)

if __name__=='__main__':main()

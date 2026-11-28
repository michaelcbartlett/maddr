"""Use complete-character context to obtain stable legs, then separate layers.

The orbit supplies appearance references; production loops keep the camera
fixed at one reviewed direction for the entire gait cycle.
"""
from pathlib import Path
import argparse
import shutil
import av
from PIL import Image
import queue_h3_animations as q
from build_noir_motion_orbits import frame,NAMES
from comfy_persistent_client import PersistentClient

ROOT=Path(__file__).resolve().parents[2]
PACK=ROOT/'export/comfyui/noir-pipeline/fixed-walks'
STATE=ROOT/'.local/noir-fixed-walks'
VIEWS=['east','southeast','south','southwest','west','northwest','north','northeast']


def main():
    p=argparse.ArgumentParser();p.add_argument('--views',nargs='+',default=VIEWS);p.add_argument('--submit',action='store_true');p.add_argument('--priority',action='store_true');p.add_argument('--armed',action='store_true');p.add_argument('--gait',choices=['walk','run'],default='walk');args=p.parse_args()
    refs=PACK/'references';refs.mkdir(parents=True,exist_ok=True);STATE.mkdir(parents=True,exist_ok=True)
    for file in ['queue-api-template.json','queue-workflow-template.json']:
        shutil.copy2(ROOT/'export/comfyui/noir-pipeline/isolated-arms'/file,PACK/file)
    Image.new('RGB',(64,64),(22,29,40)).save(refs/'calibration.png')
    rows=[]
    for name in args.views:
        source_path=ROOT/'godot/art/noir-ready-doctor'/name/'with-proxy.png' if args.armed else ROOT/'export/comfyui/noir-pipeline/turntables/whole-body-reference'/(name+'.png')
        source=Image.open(source_path).convert('RGBA');suffix=args.gait+('-ready' if args.armed else '')
        reference=name+'-'+suffix+'.png';motion=name+'-'+suffix+'-guide.mp4'
        bg=Image.new('RGBA',source.size,(22,29,40,255));bg.alpha_composite(source);bg.convert('RGB').save(refs/reference)
        with av.open(str(refs/motion),'w') as output:
            stream=output.add_stream('libx264',rate=24);stream.width=stream.height=768;stream.pix_fmt='yuv420p';stream.options={'crf':'12'}
            for i in range(72):
                im,_=frame(i/24,suffix,NAMES.index(name))
                for packet in stream.encode(av.VideoFrame.from_image(im)):output.mux(packet)
            for packet in stream.encode():output.mux(packet)
        number=(940 if args.gait=='walk' else 950) if args.armed else 970
        ident=f'{number+VIEWS.index(name)}-noir-{name}-fixed-'+suffix
        prompt=f'''subject_definitions:
<Subject 1> is the exact full-body mad scientist in <Picture 1>. <Video 1> is a colored joint-motion diagram for walking in the SAME fixed {name} camera view. <Picture 2> is a neutral background swatch.

summary:
[reference generation] A natural full-body walking-in-place loop, camera locked in the {name} view.

retention_analysis:
<Picture 1>: fully_preserved - exact face, camera angle, body proportions and coat silhouette.
<Video 1>: partially_preserved - only alternating leg motion and restrained arm counter-swing; ignore mannequin geometry and diagram colors.

detailed_description:
Walk naturally IN PLACE for three repeated step cycles. Keep exactly the {name} facing and exact camera angle of Picture 1 throughout. Camera is LOCKED: never orbit, turn toward camera, change facing or zoom. Torso and pelvis stay centered. Two distinct legs alternate forward and backward, with clear heel-to-toe foot planting and bending knees. Constant anatomy and leg lengths. Do not fuse the legs, rock a single leg, slide the boots, crouch repeatedly or turn the pelvis toward the viewer.
The pelvis and upper thighs stay contained within the original coat panels. Coat keeps the original length, broad outline and overlap of the upper legs. Natural correctly attached arms and relaxed empty hands, matching the original proportions. Level head with very slight gait bob only.
Exact flat graphic noir art: white hair and coat, pale-gray skin, charcoal trousers, black boots/shirt/goggles. Hard large black ink planes and bold contours, few broad folds. Uniform dark blue-gray background. Full character stays inside frame at a constant size. No added objects, accessories, color, texture, effects or text. First and last gait phase match.

overall_soundscape:
Silent.

non_diegetic_music:
N/A'''
        if args.armed:
            prompt=prompt.replace('Natural correctly attached arms and relaxed empty hands, matching the original proportions.',
                'His anatomical RIGHT hand keeps the same rigid green calibration pistol at waist height throughout. The exact gray fingers stay wrapped around its grip; preserve the pictured arm pose with only subtle gait motion. His LEFT arm remains relaxed with modest counter-swing. Never swap hands or create extra fingers. The pistol remains a single constant rigid object, never bending or melting. No muzzle flash, beam, smoke or particles; firing effects will be rendered separately.')
            prompt=prompt.replace('No added objects, accessories, color, texture, effects or text.', 'Only the existing green calibration pistol has color; the scientist remains grayscale. No added objects, accessories, texture, effects or text.')
        if args.gait=='run':
            prompt=prompt.replace('walking','running').replace('Walk naturally','Run naturally').replace('three repeated step cycles','six repeated energetic step cycles').replace('restrained arm counter-swing','compact bent-arm counter-swing')
        if name=='north':
            prompt=prompt.replace('exact face, camera angle','exact rear hair silhouette, rear coat and camera angle')
            prompt=prompt.replace('north','straight REAR camera')
            prompt+='''\nREAR-VIEW REQUIREMENT: The camera is behind the scientist for the entire clip. Picture 1 shows his BACK and is the absolute authority for the view. Show the back of his white hair, back of his white coat, backs of his sleeves and heels. His head and chest point away from the viewer throughout. The right forearm and green pistol point away from the viewer, showing the pistol rear. Keep the exact rear silhouette from Picture 1 while the legs alternate underneath it. This is a rear-view walk, with the back of the head covering the face. The motion diagram supplies leg timing only; it never overrides the rear-facing artwork.\n'''
        if name=='northwest':
            prompt+='''\nHANDEDNESS AND OCCLUSION: In this rear-left camera view the anatomical RIGHT weapon arm is the FAR arm, largely HIDDEN BEHIND the torso. Preserve Picture 1 exactly: the large visible LEFT arm on the LEFT side of the picture hangs naturally with an EMPTY hand. Only the far right sleeve and bent elbow show at the RIGHT edge of his back. The right forearm, right hand and inert pistol remain occluded in front of his own chest, away from this camera. A completely hidden pistol is correct. The near left hand NEVER holds anything and never rises to the grip. Preserve this arrangement throughout the gait. The leg diagram must not change the illustrated arm visibility.\n'''
            if args.gait=='run':
                prompt+='''\nPRIMARY MOTION REQUIREMENT: Animate the LEGS and BOOTS, not the gun. Start running immediately. Both boots must visibly travel in opposite directions below the coat: one boot lifts and reaches forward, plants, then travels back while the other passes it. Show at least three complete alternating running strides with a short airborne phase and visibly bent knees. Keep the pelvis centered and the upper thighs behind the coat. The boots must separate, cross in depth, and trade front/back positions every stride; planted stationary feet or only bobbing the torso is a failed take. The far pistol stays hidden for the entire clip.\n'''
        rows.append({'id':ident,'seconds':3,'fps':24,'subject_reference':reference,'item_reference':'calibration.png','motion_reference':motion,'prompt':prompt,'view':name,'gait':args.gait,'armed':args.armed})
    existing=q.read_json(PACK/'animation-queue-manifest.json') if (PACK/'animation-queue-manifest.json').exists() else []
    ids={r['id'] for r in rows};q.atomic_json(PACK/'animation-queue-manifest.json',[r for r in existing if r['id'] not in ids and not r['id'].startswith(('110','111'))]+rows)
    jobs=q.prepare_jobs(PACK,rows,q.read_json(PACK/'queue-api-template.json'),q.read_json(PACK/'queue-workflow-template.json'),12,None,None,None,None)
    if args.submit:
        class Client(PersistentClient):
            def post(self,path,value):return super().post(path,{**value,'front':True} if path=='/prompt' and args.priority else value)
        client=Client('http://127.0.0.1:8188');q.check_server(client,jobs);q.submit_jobs(client,list(reversed(jobs)) if args.priority else jobs,STATE)
    print('Prepared',len(jobs),'fixed-camera full-context walk loops at 12 steps.',flush=True)


if __name__=='__main__':main()

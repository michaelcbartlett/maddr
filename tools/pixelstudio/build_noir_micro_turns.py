"""Generate short adjacent-facing pivots from exact start/end illustrations.

The same approved clip can play backwards for the opposite turn. Generation
stays separate from frame review, exact MoGe and installation.
"""
from pathlib import Path
import argparse,shutil,math
import av
from PIL import Image
import queue_h3_animations as q
from build_noir_motion_orbits import frame,NAMES
from comfy_persistent_client import PersistentClient

ROOT=Path(__file__).resolve().parents[2]
PACK=ROOT/'export/comfyui/noir-pipeline/micro-turns'
STATE=ROOT/'.local/noir-micro-turns'
VIEWS=['east','southeast','south','southwest','west','northwest','north','northeast']

def main():
    p=argparse.ArgumentParser();p.add_argument('--from-views',nargs='+',default=['east']);p.add_argument('--submit',action='store_true');a=p.parse_args()
    refs=PACK/'references';refs.mkdir(parents=True,exist_ok=True);STATE.mkdir(parents=True,exist_ok=True)
    for file in ['queue-api-template.json','queue-workflow-template.json']:shutil.copy2(ROOT/'export/comfyui/noir-pipeline/isolated-arms'/file,PACK/file)
    rows=[]
    for name in a.from_views:
        i=VIEWS.index(name);target=VIEWS[(i+1)%8];stem=name+'-to-'+target
        for view in [name,target]:
            image=Image.open(ROOT/'godot/art/noir-ready-doctor'/view/'with-proxy.png').convert('RGBA');bg=Image.new('RGBA',image.size,(22,29,40,255));bg.alpha_composite(image);bg.convert('RGB').save(refs/(view+'.png'))
        with av.open(str(refs/(stem+'-guide.mp4')),'w') as output:
            stream=output.add_stream('libx264',rate=24);stream.width=stream.height=768;stream.pix_fmt='yuv420p';stream.options={'crf':'12'}
            for n in range(48):
                t=n/24;progress=max(0,min(1,(t-.4)/.8));progress=progress*progress*(3-2*progress)
                image,_=frame(t,'turn-ready',NAMES.index(name)+progress)
                for packet in stream.encode(av.VideoFrame.from_image(image)):output.mux(packet)
            for packet in stream.encode():output.mux(packet)
        prompt=f'''subject_definitions:
<Subject 1> is the exact graphic mad scientist in <Picture 1> and <Picture 2>. Picture 1 is the START pose viewed from {name}. Picture 2 is the END pose viewed from {target}. Video 1 is a colored joint diagram showing only the small turn timing.

summary:
[reference generation] One small stationary 45-degree character pivot between the two supplied poses, camera completely fixed.

retention_analysis:
<Picture 1>: fully_preserved - exact starting silhouette, stocky proportions, coat length, right-hand green prop and relaxed left hand.
<Picture 2>: fully_preserved - exact ending silhouette, matching identity, costume and the same right-hand prop.
<Video 1>: partially_preserved - only the slow 45-degree body pivot. Ignore mannequin colors and shape.

detailed_description:
Begin exactly in Picture 1's pose. Hold for 0.4 seconds. Turn the scientist smoothly IN PLACE through only 45 degrees over 0.8 seconds, ending EXACTLY in Picture 2's pose. Hold that final pose for the remaining time. The camera remains locked. This is a character pivot, with quiet planted feet and a small natural boot swivel. It is not a camera orbit, walk, gesture or full revolution.
His anatomical RIGHT fingers keep their grip on one rigid inert green calibration pistol. The pistol stays at waist height and turns with his right forearm. His LEFT arm remains naturally relaxed. Keep both arms, wrists and all fingers anatomically coherent. No hand swaps or extra fingers. The pelvis and upper thighs remain inside the original coat panels; preserve the coat's broad length and overlap.
Preserve the supplied angles, including the back of the head and coat whenever the references show them. Both references define the same exact scientist. Opaque black goggles, pale gray skin, broad white hair/coat, black shirt/boots, charcoal trousers. Strict flat graphic noir ink, big clean black planes, sparse broad folds. Crisp individual animation poses, constant limb lengths, consistent scale and floor height. Plain uniform dark blue-gray background. The green pistol is an inert calibration shape throughout; hands do not operate it. No effects, lettering or added objects.

overall_soundscape:
Silent.

non_diegetic_music:
N/A'''
        if 'northwest' in [name,target]:
            prompt=prompt.replace('\noverall_soundscape:', '''
HANDEDNESS/OCCLUSION: In the back-left pose the visible NEAR LEFT arm hangs EMPTY on the LEFT side of the image. The RIGHT weapon arm is FAR, raised in front of his own chest and hidden by his torso. A hidden right hand and pistol are correct. Preserve this exact arrangement from the references. During the turn the pistol can disappear behind his body, then emerge on the RIGHT side in the straight rear view. Never move the pistol into the visible left hand just to keep it visible. The far bent right sleeve stays at the right edge of his back; the near empty left hand stays down.

overall_soundscape:''')
        rows.append({'id':f'{900+i}-noir-{stem}-micro-turn','seconds':2,'fps':24,'subject_reference':name+'.png','item_reference':target+'.png','motion_reference':stem+'-guide.mp4','prompt':prompt,'from_view':name,'to_view':target,'delivery_fps':15})
    existing=q.read_json(PACK/'animation-queue-manifest.json') if (PACK/'animation-queue-manifest.json').exists() else [];ids={r['id'] for r in rows};q.atomic_json(PACK/'animation-queue-manifest.json',[r for r in existing if r['id'] not in ids]+rows)
    jobs=q.prepare_jobs(PACK,rows,q.read_json(PACK/'queue-api-template.json'),q.read_json(PACK/'queue-workflow-template.json'),12,None,None,None,None)
    if a.submit:
        client=PersistentClient('http://127.0.0.1:8188');q.check_server(client,jobs);q.submit_jobs(client,jobs,STATE)
    print('Prepared',len(jobs),'adjacent-facing turn studies; review before MoGe/import.',flush=True)

if __name__=='__main__':main()

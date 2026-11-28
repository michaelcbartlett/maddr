"""Fixed-view detective shooting, retreating and running; explicit review required."""
import os
os.environ['NOIR_COP_VARIANT']='detective'
import argparse,shutil
from PIL import Image
import queue_h3_animations as q
from build_noir_base_cop import ROOT,VIEWS
from comfy_persistent_client import PersistentClient
import noir_cop_profile as profile

def main():
    p=argparse.ArgumentParser();p.add_argument('--submit',action='store_true');a=p.parse_args()
    pack=profile.pack('-combat');refs=pack/'references';refs.mkdir(parents=True,exist_ok=True)
    for name in ['queue-api-template.json','queue-workflow-template.json']:
        shutil.copy2(ROOT/'export/comfyui/noir-pipeline/isolated-arms'/name,pack/name)
    Image.new('RGB',(64,64),(22,29,40)).save(refs/'calibration.png')
    motions={
      'shoot':'Hold the low-ready revolver for 0.2 seconds. Raise the anatomical right forearm and aim the barrel horizontally in the actual facing direction by 0.7 seconds, keeping the empty left hand near the torso. At 1.0 seconds give ONE short sharp wrist and elbow recoil, barrel rises slightly and immediately returns. Recover to EXACT low-ready pose by 2.0 seconds, hold to end. No muzzle flash, bullet, smoke or effects: body articulation only. Never swing the revolver like a baton.',
      'run':'Run IN PLACE for three complete alternating strides, knees lift and both boots trade front and back positions. Small forward lean in the actual facing direction. Coat tails follow the legs, never obscure or replace them. Revolver stays rigid and secure in anatomical right hand, low-ready, without firing. Empty left arm counter-swings. Root stays centered and fixed size; first and last stride phase match.',
      'backpedal':'Walk BACKWARD IN PLACE for three natural alternating steps while head and torso remain looking in the original facing direction. Boots step back behind the hips, knees flex modestly, no running or independent body turn. Keep right-hand revolver securely low-ready, empty left arm balances. Root stays centered with fixed size; first and last phase match.'}
    rows=[]
    for action,motion in motions.items():
      for i,view in enumerate(VIEWS):
        height=500 if action=='shoot' else 680;ground=690 if action=='shoot' else 730
        scale=height/680;body=Image.open(profile.pack()/'references'/(view+'-master.png')).convert('RGBA')
        small=body.resize((round(768*scale),round(768*scale)),Image.Resampling.LANCZOS)
        canvas=Image.new('RGBA',(768,768),(22,29,40,255));canvas.alpha_composite(small,(round(384-384*scale),round(ground-730*scale)))
        name=f'{view}-{height}.png';canvas.convert('RGB').save(refs/name)
        rear=view in ['northwest','north','northeast']
        prompt=f'''subject_definitions:
<Subject 1> is the exact grayscale detective in <Picture 1>, fixed {view} view. <Picture 2> is calibration only.
summary:
[reference generation] One {action} animation in the fixed {view} view.
retention_analysis:
<Picture 1>: fully_preserved - exact detective identity, costume, proportions and right-hand revolver.
detailed_description:
{motion}
Preserve exact fedora, square angular jaw, raised trenchcoat collar, tie, belt, gloves, trousers, boots and single rigid revolver. Anatomical RIGHT hand always holds revolver; LEFT hand empty. Same small figure size and floor line, fixed camera, no orbit, zoom, direction change or translation. Full hat, coat, limbs and gun always inside generous margins. One head, two attached arms and two legs.
{'REAR VIEW: only back of hat, hair and coat. No face, nose, eyes or tie invented on back. Far right arm may be correctly occluded.' if rear else 'Preserve exact face and hat identity.'}
Flat grayscale graphic noir: large black negative-space shadow shapes, broad neutral gray planes, bold clean contours, few simple folds. Uniform flat dark blue-gray background, no scenery or floor shadow, color, texture, hatching, particles, blood, speed lines, text or lighting reflections. Solid body and weapon motion only.
overall_soundscape:
Silent.
non_diegetic_music:
N/A'''
        rows.append({'id':f'{500+list(motions).index(action)*8+i}-noir-detective-{view}-{action}','seconds':3,'fps':24,'subject_reference':name,'item_reference':'calibration.png','prompt':prompt,'view':view,'gait':action,'reference_height':height,'ground':ground})
    path=pack/'animation-queue-manifest.json';old=q.read_json(path) if path.exists() else []
    ids={r['id'] for r in rows};q.atomic_json(path,[r for r in old if r['id'] not in ids and r['gait'] not in motions]+rows)
    jobs=q.prepare_jobs(pack,rows,q.read_json(pack/'queue-api-template.json'),q.read_json(pack/'queue-workflow-template.json'),12,None,None,None,None)
    if a.submit:
      client=PersistentClient('http://127.0.0.1:8188');q.check_server(client,jobs);q.submit_jobs(client,jobs,profile.state('-combat'))
    print('Prepared',len(rows),'detective action clips; explicit visual review required.',flush=True)
if __name__=='__main__':main()

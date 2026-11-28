"""Build body-only knockback deaths; game physics supplies the actual flight."""
import json,shutil
from pathlib import Path
import queue_h3_animations as q
ROOT=Path(__file__).resolve().parents[2]
PACKS=['female-cop','attack-dog','brute-cop','female-brute-cop','pursuer-drone','swat-shield','detective','undercover-cop','captain-ironclad','surge','witch-scientist','fbi-agent','police-captain']
def main():
    out=ROOT/'export/comfyui/launch-deaths';refs=out/'references';refs.mkdir(parents=True,exist_ok=True)
    source=ROOT/'export/comfyui/nov25-reviewed-redos'
    for f in ['queue-api-template.json','queue-workflow-template.json']:shutil.copy2(source/f,out/f)
    api=q.read_json(out/'queue-api-template.json');q.one_node(api,'BasicScheduler')[1]['inputs']['steps']=16;q.atomic_json(out/'queue-api-template.json',api)
    rows=[]
    for index,name in enumerate(PACKS):
        pack=ROOT/'export/comfyui'/name;original=q.read_json(pack/'animation-queue-manifest.json')[0]
        identity='\n'.join(line for line in q.prompt_fields(original['prompt'])['retention_analysis'].splitlines() if '<Video ' not in line)
        if name=='attack-dog':
            action='At 0.3 seconds the chest recoils and the head tilts back slightly. Tuck all four attached legs loosely inward and curl the torso into a clear limp airborne pose by 0.8 seconds. Hold that airborne silhouette from 0.8 to 2.3 seconds, all four paws visible and attached. At 2.4 seconds roll the body onto its side with legs relaxing, settle flat by 3.4 seconds, then hold motionless through 5 seconds. Keep the harness attached. This is a four-legged dog; it never stands upright.'
        elif name=='pursuer-drone':
            action='At 0.3 seconds the central body jolts backward and pitches nose-up. All four rigid rotor rings, their arms, antenna and barrels remain attached. Tilt and roll the complete machine 40 degrees into a powerless tumbling pose by 0.9 seconds. Hold that readable tilted pose through 2.2 seconds, blades stopped. At 2.4 seconds roll onto one side and settle as one intact wreck by 3.4 seconds, motionless through 5 seconds. No human anatomy, melting or blood.'
        else:
            action='At 0.3 seconds the chest snaps backward and the attached head tilts back. Arch the torso, lift both attached boots off the invisible floor, bend the knees loosely forward and let both arms trail in a readable limp airborne recoil pose by 0.8 seconds. Hold that complete airborne pose from 0.8 to 2.3 seconds. From 2.4 seconds rotate the whole attached body onto its back/near side, legs and arms going limp, settle in one complete fallen pose by 3.4 seconds, then hold motionless through 5 seconds. Keep every original held object visibly gripped and all headwear, armor, cape and clothing attached. It must read as being blasted backward, with no kneeling or supported sitting stage.'
        prompt=f'''subject_definitions:
<Subject 1> is the one original subject in <Picture 1>.
<Picture 2> is calibration only, excluded from the scene.

summary:
[reference generation] Backward impact death: airborne recoil pose, limp landing, held corpse.

retention_analysis:
{identity}
Preserve original proportions and all attached equipment throughout. Any department lettering stays a solid blank panel.

detailed_description:
{action}
Pose study only: root stays near canvas center with generous clear margins throughout. The game supplies flight distance, trajectory, landing dust and impact effects. Face the original three-quarter screen-right direction. Fixed camera, view angle and scale, full body visible in every frame, crisp chunky pixel art. Exactly one original subject and its original attached equipment over a flat empty dark blue-gray backdrop. No beam, projectile, flash, smoke, fire, blood, ground plane, duplicate limbs or detached accessories.

overall_soundscape:
Silent.

non_diegetic_music:
N/A'''
        ident=f'{571+index}-{name}-death-launch'
        row={'id':ident,'seconds':5,'fps':24,'motion_reference':None,'prompt':prompt,'source_pack':name,'review_steps':16}
        for field in ['subject_reference','item_reference']:
            dest=name+'--'+original[field];shutil.copy2(pack/'references'/original[field],refs/dest);row[field]=dest
        rows.append(row);(out/(ident+'-prompt.txt')).write_text(prompt+'\n',encoding='utf-8')
    q.atomic_json(out/'animation-queue-manifest.json',rows)
    q.atomic_json(out/'import-plan.json',{'state':'death_launch','steps':16,'old_male_cop_excluded':True,'clips':len(rows),'status':'Await render review, then exact-frame MoGe, then import.','timing':'Recoil frames, held airborne pose until runtime land contact, landing frames, held corpse. Runtime supplies actual displacement.','damage_rule':'Strong direct physical fatal hit only; status deaths remain tied to the fatal damage source.'})
    print('Prepared',len(rows),'knockback death clips at 16 steps.')
if __name__=='__main__':main()

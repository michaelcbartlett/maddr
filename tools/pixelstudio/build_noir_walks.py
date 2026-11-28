"""Prepare directional locomotion; weapons, wrists and off-arm actions remain procedural."""
import shutil
import csv
from pathlib import Path
import queue_h3_animations as q
from noir_pipeline import STYLE, DEFAULT_ANIMATION_STEPS
from noir_motion_guides import video

ROOT=Path(__file__).resolve().parents[2]
OUT=ROOT/'export/comfyui/noir-pipeline/locomotion'
VIEWS=['east','southeast','south','northeast','north']
GAITS={
 'walk':'Alternate ordinary forward walking steps in place. Modest knee lift and clear heel-to-toe contact. Stable planted ground height.',
 'backpedal':'Alternate careful backward walking steps in place while retaining the exact supplied body-facing angle. Do not turn to face the travel direction.',
 'strafe-left':'Alternate short lateral sidesteps toward the character anatomical left, in place. Retain the supplied body-facing angle and level shoulders.',
 'strafe-right':'Alternate short lateral sidesteps toward the character anatomical right, in place. Retain the supplied body-facing angle and level shoulders.'}

def main():
    refs=OUT/'references';refs.mkdir(parents=True,exist_ok=True)
    for file in ['queue-api-template.json','queue-workflow-template.json']:
        shutil.copy2(ROOT/'export/comfyui/detective'/file,OUT/file)
    template=q.read_json(OUT/'queue-api-template.json')
    q.one_node(template,'BasicScheduler')[1]['inputs']['steps']=DEFAULT_ANIMATION_STEPS
    q.atomic_json(OUT/'queue-api-template.json',template)
    from PIL import Image
    Image.new('RGB',(64,64),(22,29,40)).save(refs/'calibration.png')
    rows=[]
    for direction in VIEWS:
        source=ROOT/'.local/noir-directions'/(direction+'-conditioning.png')
        shutil.copy2(source,refs/(direction+'.png'))
        for gait,motion in GAITS.items():
            guide=f'puppet-{direction}-{gait}.mp4'
            video(refs/guide,direction,gait)
            ident=f'{920+len(rows)}-noir-{direction}-{gait}'
            prompt=f'''subject_definitions:
<Subject 1> is the exact scientist shown in <Picture 1>. <Picture 2> is an empty calibration swatch, never an object. <Video 1> is the colored stick-figure motion guide only.

summary:
[reference generation] {direction} facing scientist, {gait} locomotion cycle. Body-only modular game sprite.

retention_analysis:
<Picture 1>: fully_preserved - identity, silhouette, proportions, exact camera and body-facing angle. {STYLE}
<Picture 2>: not_preserved - empty swatch only.
<Video 1>: partially_preserved - transfer leg joint motion and timing, not mannequin colors or shapes.

detailed_description:
{motion}
Follow <Video 1> for hip, knee and ankle motion while preserving the supplied character artwork.
Animate the legs and a slight coat-tail follow-through only. Both upper arms, elbows, forearms and hands remain in their supplied relaxed positions relative to the torso, with both hands always visible. No arm swing, hands behind back, gestures, weapons or effects. The game replaces the forearms with independent equipment and action layers.
Preserve the exact supplied facing: {direction}. A back view remains a back view; never reveal a face or goggles on a rear-facing head. No turning or camera movement. Full figure centered, fixed 768-square framing, stable size, hair and boots wholly visible, boots grounded at 95 percent from top. Match first and final gait phase for a loop. Root does not translate. Flat uniform dark blue-gray backdrop, no shadows, scenery, particles, blur or text.

overall_soundscape:
Silent.

non_diegetic_music:
N/A'''
            (OUT/(ident+'-prompt.txt')).write_text(prompt+'\n',encoding='utf-8')
            rows.append({'id':ident,'seconds':5,'fps':24,'subject_reference':direction+'.png',
                         'item_reference':'calibration.png','motion_reference':guide,'prompt':prompt})
    q.atomic_json(OUT/'animation-queue-manifest.json',rows)
    q.atomic_json(OUT/'delivery-plan.json',{'source_fps':24,'delivery_fps':12,'steps':DEFAULT_ANIMATION_STEPS,
        'mirrors':{'west':'east','southwest':'southeast','northwest':'northeast'},
        'gaits':list(GAITS),'normal_filter':'connected-ink-region',
        'review_required':True,'installed':False,'procedural':['small rotation of illustrated layers','weapon components','body additions'],
        'illustrated_H3_layers':['locomotion','grip and fingers','recoil','off-arm force push']})
    cases=[]
    originals={(direction,gait):rows[VIEWS.index(direction)*4+list(GAITS).index(gait)]['id'] for direction in VIEWS for gait in GAITS}
    mirrors={'west':'east','southwest':'southeast','northwest':'northeast'}
    for facing in ['east','southeast','south','southwest','west','northwest','north','northeast']:
        for gait in GAITS:
            original=mirrors.get(facing,facing)
            source_gait=({'strafe-left':'strafe-right','strafe-right':'strafe-left'}.get(gait,gait) if facing in mirrors else gait)
            cases.append({'facing':facing,'movement_relative_to_waist':gait,'source_shot':originals[original,source_gait],
                          'mirror':facing in mirrors,'status':'guided_pack_prepared_not_reviewed'})
    q.atomic_json(OUT/'coverage.json',{'initial_cases':32,'authored_sources':20,'cases':cases,
        'diagonal_travel':'planned expansion; not authored or claimed as covered',
        'independent_layers':['locomotion','upper-body facing','illustrated H3 arms and grip','3D weapon components','body additions'],
        'visible_limbs':'Illustrated H3 output only. Stick figures are motion references, never runtime arms.'})
    with (OUT/'coverage.csv').open('w',newline='',encoding='utf-8') as output:
        writer=csv.DictWriter(output,fieldnames=list(cases[0]));writer.writeheader();writer.writerows(cases)
    print(f'Prepared {len(rows)} locomotion clips. No jobs queued.')

if __name__=='__main__':main()

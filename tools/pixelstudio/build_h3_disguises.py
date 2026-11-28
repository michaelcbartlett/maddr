"""Prepare four walk-only disguises and one normal scientist activation gesture."""
import shutil
from pathlib import Path
from build_h3_female_cop import reference
import queue_h3_animations as queue
ROOT=Path(__file__).resolve().parents[2]
OUT=ROOT/'export/comfyui/scientist-disguises'
BASE=ROOT/'export/comfyui/scientist-modular'
SOURCES=[
 ('police','e7f19728-afb5-4fbd-80b6-decb2401ddba','Blue police cap, gold POLICE badges, blue jacket and star-patterned tie, burgundy shirt, white lab coat tails, belt radio and handcuffs, brown shoes. Restrained natural arm movement: upper arms hang almost vertically beside the ribs, elbows stay close to the body with only a slight fixed bend. Empty relaxed hands stay BELOW the belt and near their own hip throughout. Each arm swings only a few degrees forward and backward in the direction of travel, opposite its corresponding leg. Keep the shoulders level. Never swing an arm across the chest, lift a hand to the stomach, pump the elbows outward, punch, wave or make a marching gesture. Maintain continuous small alternating steps from the first frame through the last, without an idle introduction.'),
 ('bowler','4f1a002b-97bc-4ba1-ac94-737e120ceec3','Black bowler hat, small false black mustache, black tailcoat and bow tie, cream waistcoat, red flower, dark trousers and black shoes. The same far hand keeps the one brown cane; plant its tip naturally alongside alternating steps without spinning or using it as a weapon.'),
 ('plant','efd468fc-b50c-46ec-be12-81574a3514ab','White lab coat, burgundy shirt, dark trousers and brown shoes. Both hands hold the same terracotta pot at chest height; preserve the leaf shapes and count. The pot stays rigid and upright, attached to the hands. Only a slight leaf sway; no arm swing or throwing.'),
 ('crossing-guard','0db9a5b4-2a17-40f8-a405-a9f1e6ba8fe1','Dark crossing-guard cap with yellow crossing emblem, fluorescent yellow vest with orange/silver reflective stripes, burgundy tie, silver whistle, white gloves, dark trousers and brown shoes. The same far hand holds the STOP sign upright. Preserve its octagonal shape, red face and readable STOP lettering; no waving it or switching hands.'),
]

def main():
    refs=OUT/'references';refs.mkdir(parents=True,exist_ok=True)
    rows=[]
    for number,(name,ident,outfit) in enumerate(SOURCES,371):
        source=Path('C:/Users/micha/AppData/Local/Temp')/('codex-clipboard-'+ident+'.png')
        saved=refs/(name+'-source.png')
        if not saved.exists():shutil.copy2(source,saved)
        reference(saved,refs/(name+'.png'),500,690)
        prompt=f'''subject_definitions:
<Subject 1> is the ONE disguised mad scientist in <Picture 1>.
<Picture 2> is a calibration swatch only. Never render it.

summary:
[reference generation] A normal in-place walking loop in this exact disguise.

retention_analysis:
<Picture 1>: fully_preserved - original scientist face, white hair and eyebrows, black square glasses, toothy grin, proportions, full outfit, accessories, thick black outlines and chunky pixel-art palette. Exactly one hat when the reference has one; never a second, stacked, floating or duplicated hat.
<Picture 2>: not_preserved - no calibration object.

detailed_description:
Exactly one full-body character in the original three-quarter SCREEN-RIGHT view. {outfit}
Only a relaxed standard walking loop: alternate left/right leg steps, gentle natural torso bob, attached hair and coat sway. Walk IN PLACE with fixed root; the game supplies world travel. Keep body scale and limb lengths constant. Match first and last walking phase. No running, hopping, attack, gesture, disguise change or transformation.
Keep every hat, leaf, sign, cane, hair, hand and shoe inside the frame with generous margin. Locked camera, no pan, zoom, orbit or cuts. Uniform flat dark blue-gray background, no ground shadow or scenery. No other person, extra limb, weapon, smoke, particles, lettering changes, blur, ghosting or smoothing. The game supplies transformation smoke separately.

overall_soundscape:
Silent. No speech, sound effects or music.

non_diegetic_music:
N/A'''
        rows.append({'id':f'{number}-disguise-{name}-walk','seconds':5,'fps':24,'subject_reference':name+'.png','item_reference':'proxy-grip.png','motion_reference':None,'prompt':prompt})
    shutil.copy2(BASE/'references/scientist.png',refs/'scientist-source.png')
    reference(refs/'scientist-source.png',refs/'scientist.png',500,690)
    gesture='''subject_definitions:
<Subject 1> is the ONE normal mad scientist in <Picture 1>.
<Picture 2> is a calibration swatch only. Never render it.

summary:
[reference generation] One short smoke-disguise activation gesture, body only.

retention_analysis:
<Picture 1>: fully_preserved - bald crown, wild white hair and eyebrows, black square glasses, toothy grin, burgundy shirt, white lab coat, dark trousers, belt, brown shoes, original proportions and chunky pixel-art style. No mustache.
<Picture 2>: not_preserved - no calibration object.

detailed_description:
One full-body scientist in the original three-quarter SCREEN-RIGHT view, both hands EMPTY. Feet stay planted. Neutral pose until 0.5s, draw the near empty hand toward the chest, then flick it sharply down beside the hip by 1.2s as though activating a concealed smoke device. Brief shoulder hunch, settle back to neutral by 2.0s and hold to 5.0s. One gesture only. The game emits a big comic smoke cloud at the downward flick and swaps to a separately generated outfit under its cover. DO NOT draw smoke, outfit change, pellet, weapon, extra object or second character.
Locked camera, no zoom, pan, orbit or cuts. Full hair, hands and feet stay in frame with generous margins. Uniform flat dark blue-gray background, no floor shadow. Crisp pixel-art frames, no blur, ghosting or smoothing.

overall_soundscape:
Silent. No speech, music or sound effects.

non_diegetic_music:
N/A'''
    rows.append({'id':'375-scientist-disguise-trigger','seconds':5,'fps':24,'subject_reference':'scientist.png','item_reference':'proxy-grip.png','motion_reference':None,'prompt':gesture})
    shutil.copy2(BASE/'references/proxy-grip.png',refs/'proxy-grip.png')
    api=queue.read_json(BASE/'queue-api-template.json');queue.one_node(api,'BasicScheduler')[1]['inputs']['steps']=8
    queue.atomic_json(OUT/'queue-api-template.json',api);shutil.copy2(BASE/'queue-workflow-template.json',OUT/'queue-workflow-template.json')
    queue.atomic_json(OUT/'animation-queue-manifest.json',rows)
    for row in rows:(OUT/(row['id']+'-prompt.txt')).write_text(row['prompt']+'\n',encoding='utf-8')
    print('Prepared four disguise walk loops and one normal scientist activation gesture, all 8 steps. No jobs submitted.')

if __name__=='__main__':main()

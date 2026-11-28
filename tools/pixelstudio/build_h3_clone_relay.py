"""Prepare scientist death/clone body clips; relay and machinery animate in the game."""
import shutil
from pathlib import Path
from build_h3_female_cop import reference
import queue_h3_animations as queue

ROOT=Path(__file__).resolve().parents[2]
OUT=ROOT/'export/comfyui/scientist-clone-relay'
BASE=ROOT/'export/comfyui/scientist-modular'
SHOTS=[
 ('361-scientist-death-upload','One death with a readable head-upload pose.',
  'Start in the reference stance with empty hands. By 0.5s the arms drop and the knees weaken; tilt the head back slightly and hold it readable until 1.2s. Knees buckle to the ground by 1.8s, then collapse onto the near side by 2.7s. The head remains attached. Hold a completely motionless corpse from 3.2s through 5.0s. No recovery or disappearance. The game adds brainwaves from the head and an upward signal separately; DO NOT draw a brain, beam, particles or satellite.'),
 ('362-scientist-clone-receive','A dormant clone receiving memories in an upright tank pose.',
  'Move from the reference pose to a symmetrical upright dormant pose by 0.6s: head slumped slightly forward, mouth closed, arms hanging empty and relaxed beside the body, feet close together. Hold to 1.6s. At 1.8s a small head twitch and shoulder flinch mark the memory injection, followed by a restrained breath. Keep eyes hidden behind the unchanged black glasses. Hold the dormant upright pose from 3.0s through 5.0s. The game supplies the tank, injection needle and green signal; DO NOT draw machinery or effects.'),
 ('363-scientist-clone-awaken','The restored clone wakes and prepares to leave its tank.',
  'By 0.5s assume an upright dormant pose: head slumped, mouth closed, empty arms down and feet close together. Hold until 1.1s, then lift the head, straighten the back, flex both empty hands and recover the familiar confident grin by 2.5s. Take one short step in place and settle into a neutral ready stance by 3.5s. Hold through 5.0s. No gun, tank, machinery, syringe or glow. The game supplies the lab environment.'),
]

def main():
    refs=OUT/'references';refs.mkdir(parents=True,exist_ok=True)
    source=BASE/'references/scientist.png'
    shutil.copy2(source,refs/'source.png')
    reference(source,refs/'scientist.png',460,670)
    reference(source,refs/'scientist-small.png',320,620)
    shutil.copy2(BASE/'references/proxy-grip.png',refs/'proxy-grip.png')
    api=queue.read_json(BASE/'queue-api-template.json')
    queue.one_node(api,'BasicScheduler')[1]['inputs']['steps']=8
    queue.atomic_json(OUT/'queue-api-template.json',api)
    shutil.copy2(BASE/'queue-workflow-template.json',OUT/'queue-workflow-template.json')
    rows=[]
    for ident,summary,action in SHOTS:
        prompt=f'''subject_definitions:
<Subject 1> is the ONE mad scientist from <Picture 1>.
<Picture 2> is a calibration swatch only; never render it.

summary:
[reference generation] {summary}

retention_analysis:
<Picture 1>: fully_preserved - same bald crown, wild white hair, white eyebrows, black square glasses, face and teeth, white laboratory coat, burgundy shirt, dark trousers, black belt, brown shoes, proportions, thick outlines and chunky pixel-art palette. No mustache.
<Picture 2>: not_preserved - no held calibration object.

detailed_description:
One full-body scientist in the original three-quarter SCREEN-RIGHT view. Exactly two arms and two legs; both hands empty. Same glasses, clothing and face throughout. Body size stays fixed.
{action}
Locked camera, no zoom, pan, orbit or cuts. Entire character, hair, hands, feet and fallen body stay inside the frame with generous margins. Uniform flat dark blue-gray background. No floor shadow, scenery, words, symbols, weapons, other character, blood, wounds, gore, detached brain, sparks, smoke, particles, beams, satellite, tank or injector. Crisp separate pixel-art frames without blur, ghosting or smoothing.

overall_soundscape:
Silent. No speech, music or sound effects.

non_diegetic_music:
N/A'''
        (OUT/(ident+'-prompt.txt')).write_text(prompt+'\n',encoding='utf-8')
        rows.append({'id':ident,'seconds':5,'fps':24,'subject_reference':'scientist-small.png' if 'death' in ident else 'scientist.png','item_reference':'proxy-grip.png','motion_reference':None,'prompt':prompt})
    queue.atomic_json(OUT/'animation-queue-manifest.json',rows)
    queue.atomic_json(OUT/'sequence-plan.json',{'beats':['death: brainwave signal leaves head','upload rises out of arena','satellite receives memories','satellite transmits back to lab','cut to lab: injector delivers memory to clone','clone awakens; player walks to teleportation chamber','chamber dematerializes scientist; wave 1 arrival materializes him'], 'effects':'Game draws signals, satellite, tank, injector and teleportation independently of body clips.', 'status':'Starter scene is playable with existing rig placeholders. Generated body clips still require review, MoGe and import.', 'timing':'Clip time is source footage; select and retime each body phase on import.'})
    print('Prepared 3 scientist death/clone clips at 8 steps. No jobs submitted.')

if __name__=='__main__':main()

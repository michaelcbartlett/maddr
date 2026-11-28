"""Prepare the accelerating pursuer drone's 8-step full-body animation set. Never queues."""
import argparse
import shutil
from pathlib import Path
from build_h3_female_cop import reference
import queue_h3_animations as queue
ROOT=Path(__file__).resolve().parents[2]
OUT=ROOT/'export/comfyui/pursuer-drone'
BASE=ROOT/'export/comfyui/cop'
SHOTS=[
 ('341-pursuer-hover','A stable hovering idle loop.','Small restrained vertical hover, body level, all four propellers turn within their original guards. Lens remains red. Match first and last pose.'),
 ('342-pursuer-chase','A slow pursuit flight loop in place.','Root stays fixed. Slight forward nose-down tilt toward screen-left, four rotors turning at a moderate rate, small stabilizing movements. The game supplies travel. Match loop phase.'),
 ('343-pursuer-accelerate','A clear transition from slow hover to fast pursuit.','Neutral hover to 0.5s, progressively tilt the nose down and increase visible rotor speed by 2.2s, red lens brightens slightly, settle into a stable fast-flight pose through 5.0s. Body does not stretch or translate.'),
 ('344-pursuer-fast-chase','A fast pursuing flight loop in place.','Root fixed. Hold a stronger forward tilt toward screen-left, all four rotor disks spinning rapidly with distinct crisp blade positions. Stable central body and attached arms. No horizontal screen travel, trails or blur. Match loop phase.'),
 ('345-pursuer-brake','A controlled brake and return to hover.','Start leaning forward in pursuit, tilt slightly nose-up to brake by 1.3s, level the central body and slow the rotors into a steady hover by 3.0s. Hold hover through 5.0s.'),
 ('346-pursuer-hurt','Three short mechanical flinches.','At 0.5, 2.0 and 3.5s, twitch sideways and roll the central body slightly, correct immediately using the four rotors. Nothing detaches; guards remain rigid. Return to steady hover each time. No visible incoming object or hit effect.'),
 ('347-pursuer-shutdown','A damaged loss-of-control transition.','Root fixed. Rotor rotation slows unevenly, central body begins to wobble, lens fades to dark, nose drops slightly, then hold a powerless pose by 3.2s. All four arms and guards remain attached. No explosion or missing parts.'),
 ('348-pursuer-death','One mechanical defeat and a held wreck.','Keep the smaller reference scale and wide margins. Hover to 0.4s, lens fades, rotors stop unevenly and body tilts down. Lower to the ground by 1.6s, touch down with a short physical bounce, settle onto one side by 2.5s, then hold a completely motionless intact wreck through 5.0s. No explosion, disappearing body or replacement scrap pile.'),
]

def prompt(summary,action):
    return f'''subject_definitions:
<Subject 1> is the ONE police pursuer quadcopter in <Picture 1>, exactly as drawn.
<Picture 2> is a calibration swatch only. Never render its object.

summary:
[reference generation] {summary}

retention_analysis:
<Picture 1>: fully_preserved - exactly four separate ring-guard rotors and arms, navy/purple armored central body, blank side panel, generic gold star emblem, yellow warning stripes, one central red lens, upper camera and antenna, exactly two lower barrels, original proportions, thick black outlines and chunky pixel-art palette.
<Picture 2>: not_preserved - no calibration object.

detailed_description:
One complete drone in the original three-quarter SCREEN-LEFT-facing view. The four rotor guards remain rigid circles in perspective, connected to the same four arms. Only blades inside them rotate. No extra rotor, merged ring, changing arm length, bent gun barrel, human limb, landing leg or new weapon. Body identity and size remain constant. The game supplies world travel and progressive chase speed.

{action}

Keep every rotor, antenna and barrel inside the canvas with generous margins. No NYPD, MTA, agency names or new lettering. Side panel stays blank. No shots, muzzle flashes, projectiles, sparks, smoke, particles, glow trails, target or second drone. Locked camera, no zoom, pan, orbit, cut or reframing. Uniform flat dark blue-gray background, no floor shadow or scenery. Crisp individual pixel-art frames with no motion blur, ghosting or smoothing.

overall_soundscape:
Silent. No propeller audio, speech, music or sound effects.

non_diegetic_music:
N/A'''

def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--source',type=Path,default=OUT/'references/source.png');args=p.parse_args()
    source=args.source.resolve()
    if not source.is_file():p.error('Missing cleaned pursuer drone source: '+str(source))
    refs=OUT/'references';refs.mkdir(parents=True,exist_ok=True)
    if source!=(refs/'source.png').resolve():shutil.copy2(source,refs/'source.png')
    reference(source,refs/'drone.png',320,570);reference(source,refs/'drone-small.png',240,620)
    shutil.copy2(BASE/'references/proxy-grip.png',refs/'proxy-grip.png')
    api=queue.read_json(BASE/'queue-api-template.json');queue.one_node(api,'BasicScheduler')[1]['inputs']['steps']=8
    queue.atomic_json(OUT/'queue-api-template.json',api);shutil.copy2(BASE/'queue-workflow-template.json',OUT/'queue-workflow-template.json')
    rows=[]
    for ident,summary,action in SHOTS:
        text=prompt(summary,action);(OUT/(ident+'-prompt.txt')).write_text(text+'\n',encoding='utf-8')
        rows.append({'id':ident,'seconds':5,'fps':24,'subject_reference':'drone-small.png' if ident.endswith('-death') else 'drone.png','item_reference':'proxy-grip.png','motion_reference':None,'prompt':text})
    queue.atomic_json(OUT/'animation-queue-manifest.json',rows)
    queue.atomic_json(OUT/'behavior-plan.json',{'role':'pursuer','first_wave':11,'damage_taken':{'poison':0,'radiation':0,'fire':1,'lightning':2},'death_policy':'Mechanical wreck or fire death; no poison collapse or radiation melt.','speed':'increases with each second alive, up to a finite cap; never accelerates from frame playback alone','presentation':'rotor speed, forward tilt and red lens indicate the buildup','ready':False,'note':'New drone art/behavior remain out of the current roster until generated clips, normals and import are approved.'})
    print('Prepared 8 pursuer drone clips, 8 steps, 5s, 24fps, 768x768. No jobs submitted.')

if __name__=='__main__':main()

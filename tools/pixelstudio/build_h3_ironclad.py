"""Prepare Captain Ironclad's flight, rocket-slam, punch and knee-collapse clips. Never queues."""
import argparse
import shutil
from pathlib import Path
from build_h3_female_cop import reference
import queue_h3_animations as queue

ROOT=Path(__file__).resolve().parents[2]
OUT=ROOT/'export/comfyui/captain-ironclad'
BASE=ROOT/'export/comfyui/cop'
SHOTS=[
 ('321-ironclad-idle','An armored ready idle loop.','Feet planted, fists relaxed but ready, slow breathing and a small cape sway. Match first and last poses.'),
 ('322-ironclad-walk','An imposing approach walk in place.','Heavy deliberate alternating steps, fists held ready, shoulders steady, cape following the body. No screen travel. Match the loop phase.'),
 ('323-ironclad-taunt','A short confident challenge.','Neutral to 0.4s, raise one armored fist near the chest, square the shoulders, brief confident chin lift, return to neutral by 3.0s and hold.'),
 ('324-ironclad-flight-windup','A readable flying-rush wind-up.','At 0.4s bend both knees and lower the shoulders, draw fists back and lean screen-right into a compact launch brace by 1.1s. Hold until 2.0s, return to neutral by 3.0s. No rush yet.'),
 ('325-ironclad-flight-loop','A fast flying rush pose loop, in place.','Root fixed; game supplies fast horizontal travel. Lean strongly toward screen-right, lead with one armored fist, other fist tucked, both boots lifted into an aerodynamic trailing pose. Cape streams behind but stays attached and fully inside the frame. No running footfalls. Match the loop phase.'),
 ('326-ironclad-flight-recovery','A readable recovery from a missed flying rush.','Start leaning screen-right in flight, pull the torso upright, lower the boots to a planted stance by 1.3s, lean back to brake, then hold a vulnerable low guard until 2.3s. Return to neutral by 3.4s.'),
 ('327-ironclad-rocket-launch','A vertical rocket-like takeoff pose.','Neutral to 0.4s, crouch deeply, thrust shoulders and fists upward, extend legs into a powerful straight upward launch, then tuck the knees into a compact airborne pose by 1.5s and hold. The game supplies vertical displacement. No rocket hardware or flames.'),
 ('328-ironclad-air-loop','A brief airborne aiming pose loop.','Root fixed; game positions him above the landing target. Both knees bent and boots raised, torso upright, one armored fist poised for a downward landing, cape hanging below and slightly behind him. Keep the same screen-right view, no spin. Match loop phase.'),
 ('329-ironclad-slam-land','A forceful area-damage landing pose.','Start airborne with bent knees. At 0.6s snap into a low three-point landing with one armored fist and both boots grounded. Absorb through the knees and shoulders, cape settles. Hold the landed pose until 2.0s; stand to guard by 3.4s. No drawn crater, shockwave, dust or explosion; the game supplies area damage.'),
 ('330-ironclad-slam-recovery','A punishable recovery after the landing.','Begin low with one fist on the floor, shoulders forward, boots planted. Remain vulnerable until 1.5s, then slowly straighten knees and torso, recover a ready stance by 3.4s and hold.'),
 ('331-ironclad-punch','A close-range straight punch, repeated twice.','At 0.4 and 2.7s draw the near armored fist back for 0.3s, drive a short forceful punch toward screen-right, extend elbow without detaching shoulder, hold follow-through briefly, recover to guard within 1.4s of each start. The far fist stays near the torso. No target or impact flash.'),
 ('332-ironclad-punch-recovery','A brief close-range punch recovery.','Begin with the near fist extended toward screen-right, draw it back slowly, leave a readable open guard from 0.4 to 1.4s, then square shoulders and return to neutral by 2.8s. No second punch.'),
 ('333-ironclad-hurt','A short armored hit reaction.','At 0.4, 1.9 and 3.4s shoulders jolt back, head recoils slightly, fists tense, knees flex, then recover to neutral within 0.8s. Feet stay planted. No attacker, damage mark, weapon, projectile or particles.'),
 ('334-ironclad-stagger','A heavy stagger without defeat.','Neutral to 0.4s, bend forward, drop onto one knee by 1.1s while keeping one fist near the ground, hold until 2.0s, push up and regain guard by 3.6s. Remain inside the canvas.'),
 ('335-ironclad-death','One defeat: knees first, then collapse.','Keep the smaller reference size with wide margins. Neutral to 0.4s, shoulders slump, BOTH KNEES buckle and touch the ground by 1.2s. Hold visibly kneeling until 1.7s. Then torso tips forward and onto the near side, one arm fails to support him, and he collapses fully by 2.6s. Cape settles beside and partly over the armored body. Hold a completely motionless corpse from 3.0s to 5.0s. Do not skip the kneeling phase, get up, vanish, disintegrate or turn into an armor pile.'),
]


def prompt(summary,action):
    return f'''subject_definitions:
<Subject 1> is the ONE Captain Ironclad in <Picture 1>, exactly as drawn.
<Picture 2> is a calibration swatch only. Never render its object.

summary:
[reference generation] {summary}

retention_analysis:
<Picture 1>: fully_preserved - original face, swept dark hair with silver temples, stern eyebrows and eyes, broad human proportions, steel-gray armor with gold trim and star chest emblem, shoulder clasps, navy undersuit, brown utility pouches, gold belt buckle, gray armored fists and boots, flowing red cape with gold border, thick black outlines, chunky pixel clusters and palette.
<Picture 2>: not_preserved - no calibration object.

detailed_description:
One full-body armored superhero in the same original three-quarter SCREEN-RIGHT view. Exactly two natural arms and two legs. Hands remain armored fists, no weapon or shield. Keep the cape attached to both original shoulder clasps and preserve its red/gold pattern. Body scale stays fixed. The game supplies world movement, target selection, damage and effects.

{action}

No other character, target, weapon, projectile, dust, smoke, sparks, debris, flames, energy trails, shockwave, blood, wounds, gore or floating symbols. No floor shadow or scenery. Preserve facial identity, armor plate shapes, gold trim and cape attachments throughout. Do not add a helmet, mask, jetpack, new chest lettering or mechanical wings.
Locked orthographic-style camera: no zoom, pan, orbit, cuts or reframing. Entire hair, cape, hands, boots and fallen body remain inside the canvas with generous margin. Uniform flat dark blue-gray background. Crisp separate pixel-art frames, no blur, ghosting, crossfades, texture crawling or smoothing.

overall_soundscape:
Silent. No speech, music or sound effects.

non_diegetic_music:
N/A'''


def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--source',type=Path,default=OUT/'references/source.png');args=p.parse_args()
    source=args.source.resolve()
    if not source.is_file():p.error('Missing Captain Ironclad source: '+str(source))
    refs=OUT/'references';refs.mkdir(parents=True,exist_ok=True)
    if source!=(refs/'source.png').resolve():shutil.copy2(source,refs/'source.png')
    reference(source,refs/'ironclad.png',460,690);reference(source,refs/'ironclad-small.png',320,630)
    shutil.copy2(BASE/'references/proxy-grip.png',refs/'proxy-grip.png')
    api=queue.read_json(BASE/'queue-api-template.json');queue.one_node(api,'BasicScheduler')[1]['inputs']['steps']=16
    queue.atomic_json(OUT/'queue-api-template.json',api);shutil.copy2(BASE/'queue-workflow-template.json',OUT/'queue-workflow-template.json')
    overrides_path=OUT/'clean-retake-overrides.json'
    overrides=queue.read_json(overrides_path) if overrides_path.exists() else {}
    rows=[]
    for ident,summary,action in SHOTS:
        override=overrides.get(ident,{})
        text=override.get('prompt',prompt(summary,action));(OUT/(ident+'-prompt.txt')).write_text(text+'\n',encoding='utf-8')
        row={'id':ident,'seconds':5,'fps':24,'subject_reference':'ironclad-small.png' if ident.endswith('-death') else 'ironclad.png','item_reference':'proxy-grip.png','motion_reference':None,'prompt':text}
        row.update(override);rows.append(row)
    queue.atomic_json(OUT/'animation-queue-manifest.json',rows)
    queue.atomic_json(OUT/'action-timing.json',{'flight':{'windup':0.55,'active':0.65,'recovery':0.4,'target':'player position captured at wind-up; direction locked'},'rocket_slam':{'airtime':1.0,'landing_radius':100,'target':'player position captured on takeoff; visible landing warning'},'punch':{'windup':0.3,'active':0.1,'recovery':0.3,'range':75},'death':{'knees_down':1.2,'collapse_start':1.7,'corpse_hold_start':3.0},'note':'Clip timing and gameplay timing are separate; import must identify and retime their phases. New boss art is not activated by this builder.'})
    print('Prepared 15 Captain Ironclad clips at 16 steps, 5s, 24fps, 768x768. No jobs submitted.')
    timing=queue.read_json(OUT/'action-timing.json')
    timing['arrival']={'drop_seconds':0.65,'pose_hold_seconds':0.65,'one_time':True,'landing_pose':'three-point superhero pose; use approved clean section of 330 until 329 retake is approved','name_splash':'CAPTAIN IRONCLAD in supplied Bangers font','title_seconds':1.6,'impact_shake':14.0,'note':'Separate entrance clock; no repeat name splash on ordinary combat slams.'}
    queue.atomic_json(OUT/'action-timing.json',timing)


if __name__=='__main__':main()

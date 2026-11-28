"""Prepare the wave-15 undercover cop: mobile three-shot pistol bursts and roundhouse."""
import shutil
from pathlib import Path
from build_h3_female_cop import reference
import queue_h3_animations as queue
ROOT=Path(__file__).resolve().parents[2]
OUT=ROOT/'export/comfyui/undercover-cop'
BASE=ROOT/'export/comfyui/detective'
SHOTS=[
 ('381-undercover-idle','Guarded standing loop.','Feet planted, alert eyes, small breathing and badge sway; pistol remains raised in its original hand. Match loop phase.'),
 ('382-undercover-walk','Measured walking loop in place.','Alternating ordinary steps, shoulders stable, pistol carried steadily at low ready, free hand relaxed. Root fixed. Match gait phase.'),
 ('383-undercover-run','Fast pursuit gait in place.','Quick alternating strides with both knees lifting naturally, slight forward torso lean, pistol close to the chest in its original hand; free arm uses restrained counter-swing. No root travel. Match loop phase.'),
 ('384-undercover-start-stop','Start and brake pose study.','Hold neutral to 0.4s, accelerate the legs into an in-place run by 1.0s, continue through 2.5s, plant a leading boot and lean backward slightly, settle to neutral by 3.6s and hold. Clean foot plane.'),
 ('385-undercover-aim','Pistol elevation study.','Feet planted. Keep the pistol in the same hand. Slowly move the joined shoulder/elbow/wrist so the barrel points slightly down, then level screen-right, then slightly up, and return to level. Head follows with the eyes. No discharge; no torso spin.'),
 ('386-undercover-three-shot','Three brief wrist-recoil pulses.','Hold a level screen-right aim. At 0.80, 0.94 and 1.08s make three separate small pistol-and-wrist recoil movements, each returning to the same aim. Repeat at 3.00, 3.14 and 3.28s. The slide shifts only slightly along the barrel axis. Feet and torso stable. The complete scene contains only the officer and his ONE attached pistol. Game supplies bullets and flash.'),
 ('387-undercover-backpedal','Guarded backward gait in place.','Face screen-right throughout, pistol aimed toward screen-right, alternating backward steps and stable upper body. No world travel; match loop phase.'),
 ('388-undercover-flee','Quick retreat gait in place.','Body remains in the original screen-right view while feet make quick backward escape steps; pistol stays tucked close, head glances slightly toward the threat without turning fully. Root fixed. Match loop phase.'),
 ('389-undercover-cornered','A cornered ready stance.','Neutral to 0.5s, lower hips and widen stance, draw pistol close to chest, raise empty hand for balance. Hold braced from 1.2 to 3.0s, then return to neutral by 4.0s. No strike.'),
 ('390-undercover-kick-windup','Single-leg balance preparation.','Hold neutral to 0.5s. Keep the far boot planted, shift weight onto it, lift the near knee toward the waist by 1.2s, turn the hip slightly toward screen-right and hold through 2.5s. Pistol stays tucked close in its original hand, directed away from his body. Lower to neutral by 3.8s.'),
 ('391-undercover-roundhouse','One controlled sweeping leg extension.','Neutral to 0.4s, pivot the far planted foot, raise the near knee to hip height, extend that near leg in ONE roundhouse arc toward SCREEN-RIGHT at waist height by 1.2s, fold the knee back by 1.7s, plant both boots and regain guard by 2.4s. Hold neutral to 5.0s. The torso turns only slightly, preserving the three-quarter view; no full spin. Pistol remains tucked in the same hand. Only one body and four natural limbs, no opponent or contact event.'),
 ('392-undercover-kick-recovery','Return from a raised-leg pose.','By 0.4s lift the near knee, briefly extend the boot toward screen-right at waist height, then slowly fold and lower it to the floor by 1.6s. Hold a low open guard through 2.5s, regain neutral by 3.5s. Keep the pistol and both arms attached. No second kick.'),
 ('393-undercover-hurt','Compact shoulder and head pose study.','Feet planted. At 0.6s pull the shoulders and head backward slightly, flex knees, pause for 0.2s, then return to neutral by 1.5s. Hold through 5.0s. Keep the mouth closed and pistol gripped. The room stays empty throughout.'),
 ('394-undercover-stagger','Heavy balance correction.','At 0.5s lean backward, bend both knees and take one small corrective step in place, free arm balances at the side, pistol stays close. Recover by 2.0s, hold neutral to 5.0s.'),
 ('395-undercover-stunned','Dazed standing loop.','Both boots planted, shoulders slack, head droops and gently sways, free hand hangs. Pistol is lowered safely but stays in the same hand. No floating symbols. Match loop phase.'),
 ('396-undercover-frozen','A still held pose.','Remain in the supplied alert stance, then stop ALL movement by 0.7s. Hold the same pixels from 1.0s through 5.0s; no ice object. Game applies frost.'),
 ('397-undercover-sick','Queasy standing loop.','Slight forward hunch, knees loose, ears/face unchanged, subdued expression, one small head dip. Keep pistol lowered and gripped. No vomiting or expelled material. Match loop phase.'),
 ('398-undercover-hypnotized','Stiff walking loop in place.','Vacant expression and short even alternating steps, torso level, pistol lowered in its original hand, empty hand at side. Root fixed; match loop phase.'),
 ('399-undercover-burning','Alarmed quick gait in place.','Fast alternating steps, worried eyes and tense shoulders; pistol stays tucked, free arm balances. Normal intact clothes and skin throughout. Game supplies fire separately. Root fixed; match loop phase.'),
 ('400-undercover-search','Quiet search and shrug.','Look left with eyes and a small head turn, look back right, shrug once, lower the empty hand and return to neutral by 3.5s. Keep pistol and cap unchanged, no symbols.'),
 ('401-undercover-death-back','One backward collapse.','Use the smaller reference scale. Neutral to 0.4s, knees buckle, lower to a seated position, roll onto the back by 2.3s. Keep cap, pistol and badge attached; hold a completely still body from 3.0s to 5.0s.'),
 ('402-undercover-death-front','One forward and side collapse.','Use the smaller reference scale. Neutral to 0.4s, knees touch down, free palm briefly supports the body, then settle onto the near side by 2.5s. Keep the pistol in its original hand. Hold completely still from 3.0s to 5.0s.'),
 ('403-undercover-death-poison','One exhausted side collapse.','Use the smaller reference scale. Shoulders slump and torso hunches, knees weaken and fold by 1.5s; settle onto the near side by 2.7s, hold completely still after 3.0s. Game supplies green tint; original skin and clothing colors stay fixed.'),
 ('404-undercover-death-ash','One charred collapse.','Use the smaller reference scale. Body and clothing turn sooty black by 1.3s; knees fold, body slumps and crumbles vertically into a compact ash pile with the cap and pistol resting on top by 3.0s. Hold motionless to 5.0s. No airborne cloud or flame.'),
]

def main():
    refs=OUT/'references';refs.mkdir(parents=True,exist_ok=True)
    if not (refs/'source.png').is_file():raise SystemExit('Missing cleaned semi-automatic pistol reference')
    reference(refs/'source.png',refs/'undercover.png',500,690);reference(refs/'source.png',refs/'undercover-small.png',340,650)
    shutil.copy2(ROOT/'export/comfyui/cop/references/proxy-grip.png',refs/'proxy-grip.png')
    api=queue.read_json(BASE/'queue-api-template.json');queue.one_node(api,'BasicScheduler')[1]['inputs']['steps']=8
    queue.atomic_json(OUT/'queue-api-template.json',api);shutil.copy2(BASE/'queue-workflow-template.json',OUT/'queue-workflow-template.json')
    rows=[]
    for ident,summary,action in SHOTS:
        prompt=f'''subject_definitions:
<Subject 1> is the ONE undercover officer in <Picture 1>, exactly as drawn.
<Picture 2> is a calibration swatch only. Never render its object.

summary:
[reference generation] Solo joint-motion study: {summary}

retention_analysis:
<Picture 1>: fully_preserved - exact brown hair, face and short stubble, ONE dark transit-emblem cap with two blue stripes, brown jacket, gray hood/shirt, hanging gold badge, navy jeans, brown boots, ONE compact dark semi-automatic pistol with rectangular slide and no cylinder, thick black outlines and chunky pixel palette.
<Picture 2>: not_preserved - no calibration object.

detailed_description:
One full-body person in the original three-quarter SCREEN-RIGHT view, exactly two arms and two legs. Keep the pistol in the original foreground hand, with a closed natural grip; the other hand stays empty. Clothing, badge and weapon remain attached and retain their original shapes. The game supplies faster movement, projectile speed, targeting, damage and effects.
{action}
The scene contains only this character and his original required clothing/accessories/one pistol on uniform flat dark blue-gray. No extra object, other person, projectile, muzzle flash, smoke, shell casing, sparks, dust, floor ring, shadow, trail, blood, wound or gore. No second cap, floating symbol or extra limb. Keep the entire cap, coat, hands, muzzle, boots and fallen body within generous canvas margins. Fixed scale and root position. Locked camera: no zoom, pan, cut, orbit or perspective change. Crisp individual pixel-art frames, no blur, smoothing, ghosting or crossfade.

overall_soundscape:
Silent. No voice, music or effects.

non_diegetic_music:
N/A'''
        (OUT/(ident+'-prompt.txt')).write_text(prompt+'\n',encoding='utf-8')
        rows.append({'id':ident,'seconds':5,'fps':24,'subject_reference':'undercover-small.png' if '-death-' in ident else 'undercover.png','item_reference':'proxy-grip.png','motion_reference':None,'prompt':prompt})
    queue.atomic_json(OUT/'animation-queue-manifest.json',rows)
    queue.atomic_json(OUT/'behavior-plan.json',{'first_wave':15,'reference_slot':'Fin Alien (normal/default first-wave schedule)','role':'fast mobile marksman with close-range roundhouse','relative_to_detective':{'run_speed_multiplier':1.25,'projectile_speed_multiplier':1.35},'burst':{'shots':3,'interval_seconds':0.14,'weapon':'semi-automatic pistol; three trigger pulls, not a continuous automatic spray'},'roundhouse':{'trigger':'player closes to melee range; cancel ranged burst','windup_seconds':0.35,'active_seconds':0.12,'recovery_seconds':0.55,'one_hit_per_kick':True,'direction':'locked after wind-up; dodgeable'},'ready':False,'note':'Ratios/timing are initial tuning targets, not active gameplay. Queue creation never enables the old undercover enemy or legacy art. Needs reviewed clips, normals and import. Source revolver/smoke preserved separately; cleaned semi-auto reference used for generation.'})
    print('Prepared 24 undercover clips at 8 steps, wave-15 role plan. No jobs submitted.')

if __name__=='__main__':main()

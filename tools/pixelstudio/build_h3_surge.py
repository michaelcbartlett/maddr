"""Prepare replacement Surge body animation; Godot supplies lightning and fire."""
import shutil
from pathlib import Path
from build_h3_female_cop import reference
import queue_h3_animations as queue

ROOT=Path(__file__).resolve().parents[2]
OUT=ROOT/'export/comfyui/surge'
BASE=ROOT/'export/comfyui/scientist-modular'
SHOTS=[
 ('431-surge-idle','Calm ready loop.','Feet planted, small breathing, empty hands relaxed. Match first and last pose.'),
 ('432-surge-walk','Ordinary in-place walk.','Alternate relaxed steps with natural opposite arm movement. Root fixed. Match gait phase.'),
 ('433-surge-run','Fast in-place running cycle.','Lean forward, quick alternating high-knee strides and opposite bent-arm pumps, clear planted and airborne phases. Root fixed. No sliding, world travel or trails. Match gait phase.'),
 ('434-surge-fire-brace','Low sprinter preparation.','Lower into the crouched ready posture from Picture 2 by 1.0s, front knee bent, rear leg extended, empty near hand open for balance. Hold to 2.6s, return to neutral by 3.8s. No electricity outside the body.'),
 ('435-surge-fire-run','Maximum-speed run loop for fire-lane passes.','Fast alternating full strides in place, deeper forward lean, both arms pump naturally, hair bounces slightly. Keep face and costume readable and root fixed. Feet never emit anything. Match loop phase. Godot creates the fire on the ground behind his actual world path.'),
 ('436-surge-brake','One braking pose and recovery.','Start in a forward running lean, plant the leading foot and bend both knees, torso leans back briefly by 1.0s, settle into guard by 2.2s. Hold to 5.0s. No dust or floor mark.'),
 ('437-surge-blink-out','A compact blink departure body pose.','Neutral to 0.5s, crouch with both hands tucked near chest by 1.0s, hold compressed ready pose to 2.0s, straighten by 3.2s and hold. Never disappear; game handles disappearance and reappearance.'),
 ('438-surge-blink-in','Blink arrival recovery body pose.','Crouch low by 0.5s, hold until 1.1s, rise confidently to the supplied neutral stance by 2.0s and hold to 5.0s. No external effect or second silhouette.'),
 ('439-surge-cast','One two-handed electrical casting gesture.','Hold neutral to 0.4s, bring empty hands beside chest, extend them screen-right with open palms by 1.2s, hold briefly, withdraw by 2.2s. Hold guard thereafter. Nothing comes from the palms. Game supplies lightning projectiles.'),
 ('440-surge-hurt','One small physical flinch.','Boots planted and mouth closed, shoulders and head pull back slightly at 0.6s, knees flex, recover by 1.5s and hold. No incoming projectile or impact effect.'),
 ('441-surge-stagger','One balance correction.','At 0.6s bend both knees and lean back, one small corrective step, empty arms balance. Regain standing by 2.0s, hold thereafter.'),
 ('442-surge-death','Knees-first collapse.','Use smaller reference size. Neutral to 0.4s, both knees touch down by 1.3s, hold visibly kneeling to 1.7s, collapse onto near side by 2.7s. Hold entirely motionless from 3.1 to 5.0s. No getting up or disappearance.'),
 ('443-surge-death-poison','One exhausted side collapse.','Use smaller reference size. Hunch, knees weaken, lower to knees by 1.4s and settle onto near side by 2.7s. Hold entirely still after 3.2s. Game supplies green tint, no vomiting or expelled material.'),
 ('444-surge-death-melt','One cartoon radiation melt.','Use smaller reference size. At 0.5s look down, then entire body softens like warm wax and sags straight down into one low navy-and-gold puddle by 2.8s. Mask and gold ear discs settle on top. Hold still puddle from 3.2 to 5.0s. Silhouette transformation deliberately overrides constant-shape constraints. No bones, blood or exposed anatomy.'),
 ('445-surge-death-ash','One cartoon ash collapse.','Use smaller reference size. Darken body and suit to sooty black by 1.2s, hold briefly, crumble straight downward into a compact gray ash pile by 3.0s. Mask rests on top. Hold still after 3.3s. No flames, smoke or airborne ash. Transformation deliberately overrides constant-shape constraints.'),
 ('446-surge-arrival-skid','Run-in and skidding stop body study.','Run rapidly in place from 0.0 to 0.8s with natural opposite arm pumps. At 0.8s plant the forward boot, bend both knees and lean torso backward into a clear skid-stop pose by 1.4s; arms spread slightly for balance, trailing boot stays low. Hold the skid until 2.2s, then stand confidently by 3.0s and hold to 5.0s. Root fixed: the game moves the sprite onto screen and supplies motion blur and the boss name. No dust, trails or words.'),
]

def main():
 refs=OUT/'references';refs.mkdir(parents=True,exist_ok=True)
 for image in ['source.png','action-source.png']:
  if not (refs/image).exists():raise SystemExit('Missing '+image)
 reference(refs/'source.png',refs/'surge.png',460,680)
 reference(refs/'source.png',refs/'surge-small.png',300,640)
 reference(refs/'action-source.png',refs/'surge-crouch.png',460,680)
 shutil.copy2(BASE/'references/proxy-grip.png',refs/'proxy-grip.png')
 api=queue.read_json(BASE/'queue-api-template.json');queue.one_node(api,'BasicScheduler')[1]['inputs']['steps']=8
 queue.atomic_json(OUT/'queue-api-template.json',api)
 shutil.copy2(BASE/'queue-workflow-template.json',OUT/'queue-workflow-template.json')
 rows=[]
 for ident,summary,action in SHOTS:
  pose=ident.startswith('434-')
  second=('<Picture 2> is a crouched posture reference for the SAME character. Copy the pose only; NEVER copy its detached lightning or floor shadow.' if pose else '<Picture 2> is a calibration swatch only; never render its object.')
  prompt=f'''subject_definitions:
<Subject 1> is the ONE electric speedster Surge from <Picture 1>.
{second}

summary:
[reference generation] {summary}

retention_analysis:
<Picture 1>: fully_preserved - swept spiky brown hair, navy eye mask with white eyes, uncovered lower face, gold round lightning ear discs, navy fitted suit, gold lightning chest emblem and suit trim, cyan luminous inset strips, gray knee pads, gold belt with lightning buckle and side pouch, fingerless gloves, navy/gold boots with cyan soles, original proportions, thick outlines and chunky pixel palette.
<Picture 2>: {'partially_preserved - crouched body posture only, never detached bolts or backdrop.' if pose else 'not_preserved - calibration only.'}

detailed_description:
One complete character in the original three-quarter SCREEN-RIGHT view. Exactly two natural arms, two legs, original face, costume and attached accessories. Hands empty, no weapon. Cyan suit strips are inset details and remain attached, not floating lightning. Fixed body scale and root except the explicitly described death transformation.
{action}
Keep all hair, hands, boots and fallen body inside generous canvas margins. Uniform flat dark blue-gray background. No floor shadow, dust, smoke, particles, fire, sparks, detached lightning, energy ball, projectile, glow trail, incoming object, second character, duplicate limb, lettering, blood, gore, skeleton or wounds. Game supplies fire and electrical effects separately. Fixed camera: no zoom, pan, orbit or cuts. Crisp pixel frames, no motion blur, smoothing or ghosting.

overall_soundscape:
Silent. No voice, music or sound effects.

non_diegetic_music:
N/A'''
  (OUT/(ident+'-prompt.txt')).write_text(prompt+'\n',encoding='utf-8')
  rows.append({'id':ident,'seconds':5,'fps':24,'subject_reference':'surge-small.png' if '-death' in ident else 'surge.png','item_reference':'surge-crouch.png' if pose else 'proxy-grip.png','motion_reference':None,'prompt':prompt})
 queue.atomic_json(OUT/'animation-queue-manifest.json',rows)
 queue.atomic_json(OUT/'behavior-plan.json',{'hero':'surge','ready':False,'existing_attacks':['blink reposition','lightning volleys'],'new_attack':{'name':'fire box runs','path':'three committed U-shaped sides around the player position captured at windup; fourth side remains open','speed':760,'windup':0.45,'recovery':0.7,'cooldown':7.5,'fire_life':4.5,'fire_half_width':10,'damage':'0.65x boss contact damage, normal player hit protection applies','counter':'Phase dash safely crosses a line; walking across or standing in one takes damage. Swept crossing checks prevent skipping fire between frames.','walls':'Run path rejected or aborted on solid props; no phasing through walls.'},'integration':'Body clips require review, MoGe and import. Preparing this pack does not enable unfinished boss art in the current arena roster.'})
 plan=queue.read_json(OUT/'behavior-plan.json');plan['arrival']={'sequence':'Fast blurred run onto screen, skid to a stop, then STATIC SURGE name splash','body_clip':'446-surge-arrival-skid','run_seconds':0.25,'stop_at_seconds':0.6,'hold_until_seconds':1.0,'title_seconds':1.6,'effects':'Game draws afterimages and speed streaks separately.'};queue.atomic_json(OUT/'behavior-plan.json',plan)
 print('Prepared 16 replacement Surge clips, 8 steps. No jobs submitted.')

if __name__=='__main__':main()

"""Prepare the poison witch-scientist body set; effects remain game-owned."""
import shutil
from pathlib import Path
from PIL import Image
from build_h3_female_cop import reference
import queue_h3_animations as queue
ROOT=Path(__file__).resolve().parents[2]
OUT=ROOT/'export/comfyui/witch-scientist'
BASE=ROOT/'export/comfyui/scientist-modular'
SHOTS=[
 ('451-witch-idle','Quiet idle loop.','Small breathing and slight hair sway. Both arms stay lowered and the corked flask remains steady beside her hip. No casting, throwing or vapor. Match first and last pose.'),
 ('452-witch-walk','Walking loop in place.','Natural alternating steps with restrained arm counter-swing. Flask remains steady in original hand beside hip. Root fixed; match gait phase.'),
 ('453-witch-backpedal','Retreating walk loop.','Remain facing screen-right, take alternating backward steps in place, shoulders alert, bottle stays low and free hand balances. No turn, shot or spell. Match loop phase.'),
 ('454-witch-flee','Fast retreat gait loop.','Quick backward steps in place while facing screen-right; knees lift naturally, body leans away slightly and free arm balances. Bottle stays in original hand. Root fixed; match loop phase.'),
 ('455-witch-cornered','Cornered low guard.','Neutral to 0.4s, bend both knees, hold flask close to torso and raise empty palm defensively by 1.0s. Hold through 2.5s, return to neutral by 3.7s. No attack.'),
 ('456-witch-bottle-windup','One bottle throw preparation.','From 0.5 to 1.3s draw flask-holding hand behind shoulder while free hand points screen-right; turn torso only slightly, preserve face view. Hold to 2.4s, lower flask again by 3.5s. Do not release or cast anything.'),
 ('457-witch-bottle-throw','One controlled bottle release gesture.','Neutral to 0.3s, draw flask hand back, swing that arm forward screen-right, open its fingers at 1.0s to release. At release the held flask disappears from the open hand; the GAME creates its flying projectile, so no loose bottle travels through this footage. Bottle-removal action overrides the initial held-accessory constraint. Follow through to 1.4s, lower the now-empty hand by 2.1s and hold empty hands to 5.0s. No extra flask appears.'),
 ('458-witch-throw-recovery','Lower empty throwing arm.','By 0.6s remove the original held flask and extend the now-empty throwing hand toward screen-right. Slowly draw it back, lower beside hip by 1.7s, hold empty-handed guard to 5.0s. Removal overrides held-accessory constraint. No flask projectile, refilling or extra object.'),
 ('459-witch-magic-windup','Open-palm magic preparation.','Keep corked flask lowered in its original hand. From 0.5 to 1.2s bring the OTHER empty hand beside chest with spread fingers, bend knees slightly, hold to 2.3s and relax by 3.4s. Nothing forms in her palm.'),
 ('460-witch-magic-blast','One forceful empty-palm casting gesture.','Flask stays lowered in original hand. Bring free hand beside chest by 0.6s, thrust that open palm screen-right at shoulder height by 1.0s, briefly hold extension, draw it back by 1.7s and settle by 2.3s. No projectile, glowing orb, beam, floating rune or secondary hand. Game supplies magic blasts.'),
 ('461-witch-magic-recovery','Recover from open-palm cast.','Flask stays lowered. Extend free empty palm screen-right by 0.5s, lower it slowly to side by 1.6s, settle into neutral by 2.2s and hold. No second casting gesture.'),
 ('462-witch-hurt','One compact flinch.','Feet planted and mouth closed. Head and shoulders pull back slightly at 0.6s, knees flex, then recover by 1.6s and hold. Flask stays attached, no incoming object or effect.'),
 ('463-witch-stagger','One heavy balance correction.','At 0.6s bend knees and lean back; free hand balances, flask stays gripped, take one small corrective step in place and regain guard by 2.2s. Hold to 5.0s.'),
 ('464-witch-stunned','Dazed standing loop.','Feet planted, shoulders slack, head droops and gently sways; flask hangs safely in original hand. No stars, symbols or expelled material. Match loop phase.'),
 ('465-witch-frozen','Completely still held pose.','Remain in original neutral stance and stop all movement by 0.6s. Hold exact same pose from 1.0 to 5.0s. No ice, shards or tint; game supplies frost.'),
 ('466-witch-smoke-arrival','Confident arrival body pose.','One full body visible throughout; the game reveals her through PURPLE SMOKE drawn separately. Neutral to 0.4s, lift chin and raise free empty hand beside shoulder, smile confidently by 1.1s, hold until 2.3s, lower to neutral by 3.3s and hold. Flask stays lowered and corked. No generated smoke, disappearance, duplicate silhouette or words.'),
 ('467-witch-death-side','One knees-first side collapse.','Use smaller reference scale. Neutral to 0.4s, knees weaken, kneel by 1.4s, settle fully on near side by 2.7s; hat stays attached and flask rests in its original hand. Hold entirely motionless after 3.2s. No standing back up or spilled liquid.'),
 ('468-witch-death-poison','One exhausted poison collapse.','Use smaller scale. Hunch and shudder slightly, lower to knees by 1.5s, collapse on near side by 2.7s. Hold entirely still after 3.2s. Game supplies poison tint. No vomiting, floating cloud or spilled potion.'),
 ('469-witch-death-melt','One cartoon radiation melt.','Use smaller scale. At 0.5s look down; body softens like colored warm wax, sags straight down into one low purple-white-gold puddle by 2.8s. Hat and corked flask settle gently on top. Hold completely motionless puddle after 3.2s. Silhouette transformation overrides body-shape constraints. No bones, blood or exposed anatomy.'),
 ('470-witch-death-ash','One cartoon ash collapse.','Use smaller scale. Darken intact body and clothes to soot black by 1.3s, pause briefly, then crumble straight down into compact gray ash by 3.1s. Hat and flask settle on top. Hold still after 3.4s. Transformation overrides body-shape constraints. No flames, smoke or airborne ash.'),
 ('471-witch-beam-channel','Sustained empty-palm beam-channel pose.','Flask remains lowered in its original hand. By 0.8s extend the OTHER empty hand toward screen-right at shoulder height, palm open, fingers naturally spread. Hold this exact outstretched casting pose from 1.0 through 4.0s with only small breathing and hair sway; feet planted and wrist stable. Lower the empty hand by 4.7s. No beam, glow, mist, runes, object in palm or repeated thrust. Godot draws the tracking PURPLE BEAM and rotates its aim independently from the body.'),
]
def main():
 refs=OUT/'references';refs.mkdir(parents=True,exist_ok=True)
 source=refs/'witch-neutral-alpha.png'
 if not source.exists():raise SystemExit('Missing cleaned neutral reference')
 image=Image.open(source).convert('RGBA')
 # Technical conditioning only: retain original alpha asset, composite for H3.
 matte=Image.new('RGBA',image.size,(22,29,40,255));matte.alpha_composite(image)
 matte.convert('RGB').save(refs/'witch-on-backdrop.png')
 reference(refs/'witch-on-backdrop.png',refs/'witch.png',460,680)
 reference(refs/'witch-on-backdrop.png',refs/'witch-small.png',300,640)
 shutil.copy2(BASE/'references/proxy-grip.png',refs/'proxy-grip.png')
 api=queue.read_json(BASE/'queue-api-template.json');queue.one_node(api,'BasicScheduler')[1]['inputs']['steps']=16
 queue.atomic_json(OUT/'queue-api-template.json',api)
 shutil.copy2(BASE/'queue-workflow-template.json',OUT/'queue-workflow-template.json')
 rows=[]
 for ident,summary,action in SHOTS:
  prompt=f'''subject_definitions:
<Subject 1> is the ONE poison witch-scientist from <Picture 1>.
<Picture 2> is a calibration swatch only; never render its object.

summary:
[reference generation] {summary}

retention_analysis:
<Picture 1>: fully_preserved initially - exact older woman's face and cheek beauty mark, purple eyes behind black glasses, swept white/lavender hair, purple witch hat with gold band and green skull medallion, goggles, gold hoops, purple/gold collar and skull clasp, white torn lab coat over purple dress, belt and colored vials, skull-screen device and tubes, purple gloves and buckled boots, ONE corked round flask of green liquid in original screen-right hand. Preserve chunky pixel clusters, proportions, outlines and palette. The other hand is empty. Follow explicit release or death transformations when specified.
<Picture 2>: not_preserved - no calibration object.

detailed_description:
One full-body woman in original three-quarter SCREEN-RIGHT view, two arms and two legs. Original face, outfit, hat, goggles and belt gear throughout. Hand ownership never swaps. Root and scale fixed, except explicit death transformations. Flask stays corked; no floating vapor.
{action}
Keep entire hat, hair, fingers, flask, boots and fallen body within generous margins. Uniform flat dark blue-gray backdrop. No scenery, floor shadow, bubbles leaving flask, floating smoke, noxious cloud, magical projectile, beams, rays, flash, sparks, lightning, particles, runes, floating symbols, words, new weapon, second person, extra limb, blood, bones, wounds or gore. The GAME supplies thrown bottles, poison clouds, magic blasts and purple entrance smoke separately. Locked camera, no zoom, pan, orbit or cuts. Crisp pixel frames with no blur, smoothing or ghosting.

overall_soundscape:
Silent. No voice, music or sound effects.

non_diegetic_music:
N/A'''
  (OUT/(ident+'-prompt.txt')).write_text(prompt+'\n',encoding='utf-8')
  rows.append({'id':ident,'seconds':5,'fps':24,'subject_reference':'witch-small.png' if '-death-' in ident else 'witch.png','item_reference':'proxy-grip.png','motion_reference':None,'prompt':prompt})
 queue.atomic_json(OUT/'animation-queue-manifest.json',rows)
 plan=queue.read_json(OUT/'behavior-plan.json');plan['animation_count']=21;plan['steps']=16;plan['arrival']='Burst of purple smoke, then reveal her body as it clears.';plan['next']='Review generated clips, MoGe accepted frames, import and implement ranged boss controller; wave assignment remains unspecified.';queue.atomic_json(OUT/'behavior-plan.json',plan)
 print('Prepared 21 witch-scientist body clips at 16 steps. No jobs submitted.')
if __name__=='__main__':main()

"""Build missing eight-view baton attacks and damage-specific deaths.

Generation never approves artwork or starts MoGe. Review the frozen source first.
"""
from pathlib import Path
import argparse
import shutil
import av
from PIL import Image
import queue_h3_animations as q
from build_noir_base_cop import ROOT, VIEWS
from comfy_persistent_client import PersistentClient
from build_noir_motion_orbits import frame as guide_frame, NAMES
import noir_cop_profile as profile

PACK = profile.pack('-combat')
STATE = profile.state('-combat')
ACTIONS = {
    'baton-hit': '''One short decisive anatomical RIGHT-hand baton strike. Hold the ready pose until 0.35 seconds. Raise the right elbow and rigid baton beside the right shoulder from 0.35 to 0.70. Swing the baton sharply DOWN AND FORWARD in his facing direction from 0.70 to 0.90, with a small waist twist and planted feet. The tip reaches the imagined close target in front of his chest at 0.90. Clear follow-through until 1.10, then recover smoothly to the EXACT initial ready stance by 1.70. Hold still to the end. One swing only. The empty LEFT hand stays defensively near his chest, never grabs the baton. Never throw the baton, switch hands, shoot, spin around or attack the camera unless his actual facing points toward it.''',
    'death-collapse': '''One non-projectile collapse from exhaustion. Shoulders sag at 0.3 seconds, knees buckle from 0.6, then his upper body tips FORWARD in his facing direction. Lower onto knees and then settle onto his front/near side by 2.1. Stay completely limp and motionless from 2.3 through the end. No airborne recoil, backward launch or recovery. Keep original grayscale appearance.''',
    'death-poison': '''One exhausted defeat, body movement only. Keep the original grayscale appearance. Starting at 0.3 seconds, shoulders droop, the empty left hand presses against the abdomen, and his whole body gives two small weary shudders. Knees weaken and fold, then he collapses forward onto the near side by 2.2. Hold the limp corpse still from 2.4 to the end. His lips stay CLOSED throughout. Every costume piece stays solid and unchanged. The game supplies the status color.''',
    'death-radiation': '''One unmistakable GREEN MELT death. At 0.3 seconds the whole officer turns sickly luminous-looking green, including broad green planes on his clothing. From 0.6 his body softens like wax: shoulders sag, torso sinks vertically, arms soften, legs shorten as his entire attached figure melts down into a flat GREEN puddle at his feet by 2.3. The rigid grayscale cap and baton settle on top/beside the puddle. Hold the final green puddle still from 2.5 to the end. No ordinary kneeling corpse, no skeleton, no re-forming or recovery. Green is flat painted color, NOT bloom or light.''',
    'death-fire': '''One monochrome silhouette-to-heap transformation. From 0.3 to 0.9 the officer changes into a large flat BLACK silhouette with a few broad charcoal-gray planes, keeping the original outline; two simple pale eyes briefly remain visible where anatomically visible. At 1.2 knees buckle and his body crumbles straight down into a compact dark-gray heap by 2.3. The cap and rigid black baton settle on the heap/beside it. Hold completely still from 2.5. Surfaces remain flat and solid, without fine texture. Empty background remains unchanged throughout.''',
    'death-electric': '''One stiff full-body shudder followed by a limp collapse. From 0.3 to 1.1 his shoulders jerk upward, elbows and knees lock, and the whole attached body gives three short sharp muscular twitches with boots on the ground. At 1.2 the tension releases and his knees fold, collapsing onto the near side by 2.3. Hold the limp corpse still from 2.5 through the end. Keep the original grayscale appearance and solid attached anatomy. Empty background remains unchanged throughout.''',
}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--views', nargs='+', choices=VIEWS, default=VIEWS)
    parser.add_argument('--actions', nargs='+', choices=list(ACTIONS), default=list(ACTIONS))
    parser.add_argument('--submit', action='store_true')
    parser.add_argument('--priority', action='store_true')
    args = parser.parse_args()
    refs = PACK / 'references'
    refs.mkdir(parents=True, exist_ok=True)
    STATE.mkdir(parents=True, exist_ok=True)
    for name in ['queue-api-template.json', 'queue-workflow-template.json']:
        shutil.copy2(ROOT / 'export/comfyui/noir-pipeline/isolated-arms' / name, PACK / name)
    Image.new('RGB', (64, 64), (22, 29, 40)).save(refs / 'calibration.png')
    rows = []
    for action in args.actions:
        for view in args.views:
            attack = action == 'baton-hit'
            reference_height = 500 if attack else 380
            ground = 690 if attack else 650
            source = Image.open(profile.pack() / 'references' / (view + '-master.png')).convert('RGBA')
            scale = reference_height / 680
            small = source.resize((round(768 * scale), round(768 * scale)), Image.Resampling.LANCZOS)
            canvas = Image.new('RGBA', (768, 768), (22, 29, 40, 255))
            canvas.alpha_composite(small, (round(384 - 384 * scale), round(ground - 730 * scale)))
            reference = f'{view}-{reference_height}.png'
            canvas.convert('RGB').save(refs / reference)
            rear = view in ['northwest', 'north', 'northeast']
            palette = ('Use the green body transformation described above, with rigid grayscale equipment.' if action == 'death-radiation'
                       else 'STRICTLY ACHROMATIC: every character and prop pixel is black, white or neutral gray. Empty background stays completely uniform and unobstructed throughout the action and after recovery.')
            dry_baton = 'The baton is an ordinary solid dry police stick. Nothing is released from it, nothing appears under it, and the ground remains empty.' if attack else 'No additional animation beyond the single defeat explicitly described above.'
            description={'death-fire':'monochrome silhouette-to-heap transformation','death-electric':'stiff shudder and limp collapse','death-poison':'exhausted collapse'}.get(action,action)
            motion_name=view+'-baton-hit-guide.mp4'
            if attack:
                with av.open(str(refs/motion_name),'w') as output:
                    stream=output.add_stream('libx264',rate=24);stream.width=stream.height=768;stream.pix_fmt='yuv420p';stream.options={'crf':'12'}
                    for tick in range(72):
                        diagram,_=guide_frame(tick/24,'baton-hit',NAMES.index(view))
                        for packet in stream.encode(av.VideoFrame.from_image(diagram)):output.mux(packet)
                    for packet in stream.encode():output.mux(packet)
            prompt = f'''subject_definitions:
<Subject 1> is the exact small grayscale police officer in <Picture 1>, fixed {view} {'REAR' if rear else ''} view. <Picture 2> is only a background calibration swatch.
{'<Video 1> is a joint-motion diagram for the single right-arm baton swing. Transfer timing and joint articulation only; ignore its colors and mannequin anatomy.' if attack else ''}

summary:
[reference generation] One {description} action in a fixed {view} view.

retention_analysis:
<Picture 1>: fully_preserved - identity, stocky compact anatomy, square jaw, cap, radio, rolled sleeves, belt, black gloves, boots and the SAME rigid anatomical RIGHT-hand baton until any explicitly described final transformation.

detailed_description:
{ACTIONS[action]}
Fixed camera and exact initial {view} viewing angle throughout; no orbit, zoom or body turn into a different facing. Start from the actual reference pose. Keep the SAME SMALL scale and constant root location throughout, even when fallen or melted. Full cap, arms, boots, baton, swing and final corpse/puddle always stay inside the generous canvas margins. Natural attached hands with constant limb lengths, one head, two arms and two legs. Preserve the original right/left hand assignment and physically correct overlap of near/far limbs. The rigid black baton never bends, grows or duplicates.
{'Only the BACK of the cap, hair and shirt initially face the camera. No face, eyes or chest badge on his back. In rear-left/northwest view the near LEFT arm is EMPTY and the far RIGHT hand holds the partially occluded baton. A physically moving arm may become visible without turning the torso.' if rear else 'Keep his exact face, cap and uniform identity.'}
Broad flat grayscale ink shapes, large BLACK negative-space cuts, bold contours and few simple gray planes. {palette} No anime detail, pixel art, fine texture, gradients or photorealism. Uniform flat dark blue-gray background. No scenery, floor plane, cast shadow, blood, wounds, gore, text, weapon trails, impact star, speed lines, flashes or particles. Body articulation only; the game supplies all lighting and effects. {dry_baton}

overall_soundscape:
Silent.

non_diegetic_music:
N/A'''
            if attack:
                prompt=prompt.replace('No scenery, floor plane, cast shadow, blood, wounds, gore, text, weapon trails, impact star, speed lines, flashes or particles. Body articulation only; the game supplies all lighting and effects.', 'Only the solid officer and rigid baton move. The empty backdrop remains unchanged and completely clear in every frame, including at contact and during recovery. Follow the anatomical right-arm joint timing in <Video 1>.')
            number = 900 + list(ACTIONS).index(action) * 8 + VIEWS.index(view)
            rows.append({'id': f'{number}-noir-base-cop-{view}-{action}', 'seconds': 3, 'fps': 24,
                         'subject_reference': reference, 'item_reference': 'calibration.png',
                         'prompt': prompt, 'view': view, 'gait': action,
                         'reference_height': reference_height, 'ground': ground})
            if attack:rows[-1]['motion_reference']=motion_name
    rows = profile.adapt_rows(rows)
    old = q.read_json(PACK / 'animation-queue-manifest.json') if (PACK / 'animation-queue-manifest.json').exists() else []
    ids = {row['id'] for row in rows}
    q.atomic_json(PACK / 'animation-queue-manifest.json', [row for row in old if row['id'] not in ids] + rows)
    jobs = q.prepare_jobs(PACK, rows, q.read_json(PACK / 'queue-api-template.json'), q.read_json(PACK / 'queue-workflow-template.json'), 12, None, None, None, None)
    if args.submit:
        class CombatClient(PersistentClient):
            def post(self, path, value):
                return super().post(path, {**value, 'front': True} if path == '/prompt' and args.priority else value)
        client = CombatClient('http://127.0.0.1:8188')
        q.check_server(client, jobs)
        q.submit_jobs(client, list(reversed(jobs)) if args.priority else jobs, STATE)
    print(f'Prepared {len(jobs)} combat clips; review required before MoGe or installation.', flush=True)


if __name__ == '__main__':
    main()

"""Prepare the Sandra Sinclair hero body set (clips 880-899); powers' effects remain game-owned.

Mirrors build_h3_witch_scientist.py: the supplied transparent reference is composited on the H3 backdrop,
conditioned to a standard (460 px) and a smaller death-scale (300 px) reference, and every clip gets a full
prompt. Her powers are body-only clips: the GAME draws invisibility fading, mirror-image duplicates and the
force-blast shockwave, so the footage never fades, duplicates her or shows energy. The launch death copies the
roster's approved launch motion (approved_motion.py registry, state 'death-launch'), like the other heroes.

  python tools/pixelstudio/build_h3_sandra_sinclair.py      # writes the pack; submits nothing
Queue with:
  python tools/pixelstudio/queue_h3_animations.py --pack export/comfyui/new-hero-sandra-sinclair \
      --state-dir .local/h3-sandra-sinclair-queue --steps 16 --submit
"""
import shutil
from pathlib import Path
from PIL import Image
from build_h3_female_cop import reference
import approved_motion as am
import queue_h3_animations as queue

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / 'export/comfyui/new-hero-sandra-sinclair'
BASE = ROOT / 'export/comfyui/scientist-modular'

SHOTS = [
 ('880-sandra-idle', 'Quiet idle loop.', 'Small breathing, slight hair sway and a gentle coat-tail drift. Both gloved hands stay relaxed and empty at her sides. Match first and last pose.'),
 ('881-sandra-walk', 'Walking loop in place.', 'Confident alternating steps with relaxed arm counter-swing; coat tails swing naturally behind her. Root fixed; match gait phase.'),
 ('882-sandra-backpedal', 'Retreating walk loop.', 'Remain facing screen-right, take alternating backward steps in place, shoulders alert, both empty hands raised a little for balance. No turn or power. Match loop phase.'),
 ('883-sandra-flee', 'Fast retreat gait loop.', 'Quick backward steps in place while facing screen-right; knees lift naturally, body leans away slightly, coat flares and arms balance. Root fixed; match loop phase.'),
 ('884-sandra-cornered', 'Cornered low guard.', 'Neutral to 0.4s, bend both knees and raise both open empty palms defensively in front of her chest by 1.0s. Hold through 2.5s, return to neutral by 3.7s. No attack and no power effect.'),
 ('885-sandra-vanish', 'Body pose for turning invisible.', 'One full, fully opaque body visible throughout; the GAME fades her out separately. Neutral to 0.4s, touch two gloved fingertips to her temple and draw the coat collar in with the other hand by 1.1s, eyes narrowing in focus; hold that concentrating pose to 3.0s, then lower both hands to neutral by 4.0s and hold. Never transparent, faded, blurred, flickering or partially missing; no shimmer or outline effect.'),
 ('886-sandra-reveal', 'Body pose for reappearing.', 'One full, fully opaque body visible throughout; the GAME fades her in separately. Start crouched slightly with one hand on her temple, rise into a confident stance by 1.0s, flick that hand outward to her side with a smirk by 1.4s, hold to 2.6s and settle to neutral by 3.6s. Never transparent, faded, blurred or flickering; no shimmer or sparkles.'),
 ('887-sandra-duplicate-cast', 'One mirror-image projection gesture.', 'Exactly ONE woman in the frame at all times; the GAME draws her duplicates separately. Neutral to 0.4s, bring both empty hands together in front of her chest by 0.9s, then sweep both arms outward to the sides with open palms by 1.4s as if splitting apart; hold the spread pose to 2.4s, lower to neutral by 3.4s. No second figure, reflection, afterimage, ghost copy, mirror, glow or particles.'),
 ('888-sandra-blast-windup', 'Force blast preparation.', 'From 0.5 to 1.2s draw both empty hands back beside her hip with fingers spread and bend her knees, torso turned slightly, coat swinging; hold the coiled pose to 2.4s and relax to neutral by 3.4s. Nothing forms between her hands.'),
 ('889-sandra-blast', 'One forceful two-handed force blast.', 'Bring both empty hands beside her hip by 0.5s, thrust both open palms together toward screen-right at chest height by 0.9s with a strong forward lean, briefly hold the extension, coat and hair blown back slightly; draw back by 1.6s and settle by 2.3s. No shockwave, beam, orb, ring, glow or projectile; the GAME supplies the blast.'),
 ('890-sandra-blast-recovery', 'Recover from a force blast.', 'Start with both open palms extended screen-right at chest height, lower them slowly to her sides by 1.4s, roll her shoulders and settle into neutral by 2.2s, hold. No second blast.'),
 ('891-sandra-hurt', 'One compact flinch.', 'Feet planted and mouth closed. Head and shoulders pull back slightly at 0.6s, knees flex, then recover by 1.6s and hold. No incoming object or effect.'),
 ('892-sandra-stagger', 'One heavy balance correction.', 'At 0.6s bend knees and lean back, arms balance, take one small corrective step in place and regain her stance by 2.2s. Hold to 5.0s.'),
 ('893-sandra-stunned', 'Dazed standing loop.', 'Feet planted, shoulders slack, head droops and gently sways; arms hang loosely. No stars, symbols or expelled material. Match loop phase.'),
 ('894-sandra-frozen', 'Completely still held pose.', 'Remain in original neutral stance and stop all movement by 0.6s. Hold exact same pose from 1.0 to 5.0s. No ice, shards or tint; game supplies frost.'),
 ('895-sandra-death-side', 'One knees-first side collapse.', 'Use smaller reference scale. Neutral to 0.4s, knees weaken, kneel by 1.4s, settle fully on her near side by 2.7s with the coat spread naturally. Hold entirely motionless after 3.2s. No standing back up.'),
 ('896-sandra-death-poison', 'One exhausted poison collapse.', 'Use smaller scale. Hunch and shudder slightly, lower to knees by 1.5s, collapse on near side by 2.7s. Hold entirely still after 3.2s. Game supplies poison tint. No vomiting or floating cloud.'),
 ('897-sandra-death-melt', 'One cartoon radiation melt.', 'Use smaller scale. At 0.5s look down; body softens like colored warm wax and sags straight down into one low purple-gold-blonde puddle by 2.8s, coat collapsing on top. Hold completely motionless puddle after 3.2s. Silhouette transformation overrides body-shape constraints. No bones, blood or exposed anatomy.'),
 ('898-sandra-death-ash', 'One cartoon ash collapse.', 'Use smaller scale. Darken intact body and clothes to soot black by 1.3s, pause briefly, then crumble straight down into compact gray ash by 3.1s. Hold still after 3.4s. Transformation overrides body-shape constraints. No flames, smoke or airborne ash.'),
 ('899-sandra-death-launch', 'Knockback launch death.', 'Use smaller scale. Recoil upward and backward from an impact, land and settle on her back. Leave room above and beside her. No impact object, fist, beam or effect enters the frame.'),
]
LAUNCH = '899-sandra-death-launch'


def prompt_for(summary, action):
    return f'''subject_definitions:
<Subject 1> is the ONE caped heroine Sandra Sinclair from <Picture 1>.
<Picture 2> is a calibration swatch only; never render its object.

summary:
[reference generation] {summary}

retention_analysis:
<Picture 1>: fully_preserved initially - exact young woman's face with brown eyes, freckles, cheek beauty mark and dark lipstick, one gold hoop earring, wavy platinum-blonde hair with one shaved side, dark red scarf, long purple coat with gold-trimmed collar and dark-red/purple lining, purple bodysuit with gold stripes, brown pouch belt with a round gold buckle, thigh holster pouch, round brown knee pads, brown gloves with gold cuffs and brown buckled boots. Both hands are EMPTY: she carries no weapon or object. Preserve chunky pixel clusters, proportions, outlines and palette. Follow explicit death transformations when specified.
<Picture 2>: not_preserved - no calibration object.

detailed_description:
One full-body woman in original three-quarter SCREEN-RIGHT view, two arms and two legs. Original face, hair and outfit throughout; coat tails may swing but stay attached. Hand ownership never swaps. Root and scale fixed, except explicit death transformations.
{action}
Keep entire hair, coat tails, fingers, boots and fallen body within generous margins. Uniform flat dark blue-gray backdrop, the same in every frame, never black. No scenery, floor shadow, transparency, fading, flicker, afterimage, duplicate or mirror image of her, second person, energy, shockwave, beam, glow, sparks, particles, runes, floating symbols, words, weapon, held object, extra limb, blood, bones, wounds or gore. The GAME supplies invisibility fading, mirror-image duplicates and force blasts separately. Locked camera, no zoom, pan, orbit or cuts. Crisp pixel frames with no blur, smoothing or ghosting.

overall_soundscape:
Silent. No voice, music or sound effects.

non_diegetic_music:
N/A'''


def main():
    refs = OUT / 'references'; refs.mkdir(parents=True, exist_ok=True)
    source = OUT / 'reference.png'
    if not source.exists(): raise SystemExit('Missing ' + str(source))
    image = Image.open(source).convert('RGBA')
    shutil.copy2(source, refs / 'sandra-neutral-alpha.png')
    # Technical conditioning only: keep the original alpha asset, composite for H3.
    matte = Image.new('RGBA', image.size, (22, 29, 40, 255)); matte.alpha_composite(image)
    matte.convert('RGB').save(refs / 'sandra-on-backdrop.png')
    reference(refs / 'sandra-on-backdrop.png', refs / 'sandra.png', 460, 680)
    reference(refs / 'sandra-on-backdrop.png', refs / 'sandra-small.png', 300, 640)
    shutil.copy2(BASE / 'references/proxy-grip.png', refs / 'proxy-grip.png')
    api = queue.read_json(BASE / 'queue-api-template.json'); queue.one_node(api, 'BasicScheduler')[1]['inputs']['steps'] = 16
    queue.atomic_json(OUT / 'queue-api-template.json', api)
    shutil.copy2(BASE / 'queue-workflow-template.json', OUT / 'queue-workflow-template.json')
    launch = am.load_registry().get('death-launch')
    rows = []
    for ident, summary, action in SHOTS:
        prompt = prompt_for(summary, action)
        row = {'id': ident, 'state': ident.split('-', 2)[2], 'kind': 'hero_sandra', 'seconds': 5, 'fps': 24,
               'subject_reference': 'sandra-small.png' if '-death-' in ident else 'sandra.png',
               'item_reference': 'proxy-grip.png', 'motion_reference': None, 'prompt': prompt}
        if ident == LAUNCH and launch:
            row = am.with_motion(row, launch)
            shutil.copy2(am.LIBRARY / launch['file'], refs / launch['file'])
        (OUT / (ident + '-prompt.txt')).write_text(row['prompt'] + '\n', encoding='utf-8')
        rows.append(row)
    queue.atomic_json(OUT / 'animation-queue-manifest.json', rows)
    print('Prepared %d Sandra Sinclair body clips (880-899) at 16 steps. No jobs submitted.' % len(rows))


if __name__ == '__main__':
    main()

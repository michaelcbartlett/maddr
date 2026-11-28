"""Prepare missing organic radiation deaths; mechanical drone is immune."""
import shutil
from pathlib import Path
import queue_h3_animations as queue

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / 'export/comfyui/radiation-deaths'
SPECS = [
    ('421-female-cop-death-melt', 'female-cop', 'female-cop-small.png', '240', 'human'),
    ('422-k9-death-melt', 'attack-dog', 'dog-small.png', '220', 'dog'),
    ('423-brute-cop-death-melt', 'brute-cop', 'brute-cop-small.png', '260', 'human'),
    ('424-female-brute-death-melt', 'female-brute-cop', 'female-brute-small.png', '290', 'human'),
    ('425-undercover-death-melt', 'undercover-cop', 'undercover-small.png', '403', 'human'),
    ('427-ironclad-death-melt', 'captain-ironclad', 'ironclad-small.png', '335', 'boss'),
]


def main():
    refs = OUT / 'references'
    refs.mkdir(parents=True, exist_ok=True)
    base = ROOT / 'export/comfyui/cop'
    for name in ('queue-api-template.json', 'queue-workflow-template.json'):
        shutil.copy2(base / name, OUT / name)
    api = queue.read_json(OUT / 'queue-api-template.json')
    queue.one_node(api, 'BasicScheduler')[1]['inputs']['steps'] = 8
    queue.atomic_json(OUT / 'queue-api-template.json', api)
    shutil.copy2(base / 'references/proxy-grip.png', refs / 'proxy-grip.png')
    rows = []
    for ident, pack, image, prefix, kind in SPECS:
        source_pack = ROOT / 'export/comfyui' / pack
        source_row = next(r for r in queue.read_json(source_pack / 'animation-queue-manifest.json') if r['id'].startswith(prefix + '-'))
        fields = queue.prompt_fields(source_row['prompt'])
        fields['subject_definitions'] = '\n'.join(line for line in fields['subject_definitions'].splitlines() if '<Video' not in line)
        shutil.copy2(source_pack / 'references' / image, refs / image)
        retention = fields['retention_analysis'].split('<Picture 2>')[0].strip()
        if kind == 'dog':
            action = ('Start as the one recognizable four-legged dog with its fitted blank harness. '
                      'At 0.5s the legs soften and fold; ears droop and the head lowers. From 0.8 to 2.8s '
                      'the entire dog gently sags straight downward like warm colored wax into one low rounded puddle. '
                      'Fur colors remain recognizable as swirls. The empty harness settles flat on the puddle. '
                      'No human posture, extra paws, exposed anatomy or getting back up.')
        elif kind == 'drone':
            action = ('Start with the complete four-rotor drone at the supplied small scale, facing screen-left. '
                      'At 0.5s its red lens dims and all four rotors stop. Lower gently to the ground by 1.2s. '
                      'From 1.2 to 2.8s the metal central shell and four rotor guards soften like cartoon warm wax, '
                      'sagging straight down into one low metallic purple-gray puddle with yellow swirls. '
                      'The lens and antenna settle on top, both barrels rest beside it. Mechanical meltdown only: '
                      'no flesh, human face, organic limbs, explosion or flying components.')
        elif kind == 'boss':
            action = ('Start with the one recognizable armored Captain Ironclad. At 0.5s shoulders slump; '
                      'both knees lower to the ground by 1.2s. Briefly hold kneeling, then from 1.5 to 3.0s '
                      'his complete silhouette and armor soften like cartoon warm wax and sag straight down into '
                      'one low silver-gray and gold puddle. The red cape settles across its rear edge; '
                      'the gold chest star remains readable on top. No second collapse, loose armor explosion or recovery.')
        else:
            action = ('Start with the one recognizable character. Empty free hand; any reference weapon is '
                      'held completely lowered, never aimed or fired. At 0.5s glance down and bend both knees. '
                      'From 0.8 to 2.8s shoulders, torso and legs soften like cartoon warm wax and slump '
                      'straight down into one low rounded puddle, original clothing colors forming swirls. '
                      'The hat or closed-visored helmet settles gently on top; the held baton or pistol rests '
                      'beside the puddle without firing. Keep the helmet visor closed until it rests. '
                      'No extra face, mustache added to women, detached body parts or recovery.')
        prompt = f'''subject_definitions:
{fields['subject_definitions']}

summary:
[reference generation] One cartoon radiation meltdown into a still puddle.

retention_analysis:
{retention}
Preserve the reference identity at the start; the silhouette deliberately changes ONLY during the wax-like transformation described below. This transformation overrides any constant-body-shape constraint. Preserve the original palette as puddle swirls; game supplies radiation tint.
<Picture 2>: not_preserved - calibration only, never render it.

detailed_description:
One full subject, drawn SMALL at the reference scale, with generous room around and below it for the complete puddle. Same original three-quarter view and fixed ground line. Neutral from 0.0 to 0.4 seconds.
{action}
From 3.2 through 5.0 seconds hold ONLY the completely motionless puddle and settled original accessories. The subject never reforms or disappears. No additional character or object.
Family-cartoon wax transformation: no blood, bones, skeleton, wounds, exposed anatomy or gore. No vomiting, smoke, vapor, bubbles, sparks, particles, incoming hits, bullets, shell casings, muzzle flashes, fire, explosions, floor rings, lettering, NYPD or MTA. Blank equipment panels stay blank. The game adds external radiation effects. Entire subject and puddle remain inside the frame throughout. Uniform flat dark blue-gray backdrop, no scenery or floor shadow. Fixed camera, no zoom, pan, cuts or scale changes before transformation. Crisp chunky pixel art without blur, smoothing or ghosting.

overall_soundscape:
Silent. No speech, music or sound effects.

non_diegetic_music:
N/A'''
        (OUT / (ident + '-prompt.txt')).write_text(prompt + '\n', encoding='utf-8')
        rows.append({'id': ident, 'seconds': 5, 'fps': 24, 'subject_reference': image,
                     'item_reference': 'proxy-grip.png', 'motion_reference': None, 'prompt': prompt})
    queue.atomic_json(OUT / 'animation-queue-manifest.json', rows)
    queue.atomic_json(OUT / 'import-plan.json', {
        'runtime_state': 'death_melt', 'ready': False,
        'clips': [{'id': s[0], 'pack': s[1], 'steps': 16 if s[4] == 'boss' else 8} for s in SPECS],
        'next': 'Review full transformation and held puddle, remake defects, MoGe exact accepted frames, then import. Existing fallbacks remain until approved.'})
    print('Prepared six radiation deaths: five at 8 steps, Ironclad at 16 via launcher. Drone is immune.')


if __name__ == '__main__':
    main()

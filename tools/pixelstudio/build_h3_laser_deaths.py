"""Prepare the laser-through-the-chest death pilot (base cop first).

ComfyUI only draws the body's reaction. The hole, its glowing rim, the beam and the smoke are added
by the game (enemies/beam_hole.gdshader), positioned on the chest anchor that track_chest.py writes
into the imported clip. So the prompt asks for an unmarked chest that stays visible the whole time.
"""
import shutil
from pathlib import Path
import queue_h3_animations as queue

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / 'export/comfyui/laser-deaths'
SOURCE = ROOT / 'export/comfyui/special-deaths'
# (shot id, subject reference in special-deaths/references, source shot whose identity text is reused)
SPECS = [
    ('994-cop-death-laser', 'cop-small.png', '153-cop-burnt'),
]
IMPACT_SECONDS = 0.4


def main():
    refs = OUT / 'references'
    refs.mkdir(parents=True, exist_ok=True)
    for name in ('queue-api-template.json', 'queue-workflow-template.json'):
        shutil.copy2(SOURCE / name, OUT / name)
    api = queue.read_json(OUT / 'queue-api-template.json')
    queue.one_node(api, 'BasicScheduler')[1]['inputs']['steps'] = 16
    queue.atomic_json(OUT / 'queue-api-template.json', api)
    shutil.copy2(SOURCE / 'references/proxy-grip.png', refs / 'proxy-grip.png')
    source_rows = queue.read_json(SOURCE / 'animation-queue-manifest.json')
    rows = []
    for ident, image, source_id in SPECS:
        fields = queue.prompt_fields(next(r for r in source_rows if r['id'] == source_id)['prompt'])
        shutil.copy2(SOURCE / 'references' / image, refs / image)
        prompt = f'''subject_definitions:
{fields['subject_definitions']}

summary:
[reference generation] A single cartoon collapse after an unseen hit squarely in the middle of the chest.

retention_analysis:
{fields['retention_analysis']}

detailed_description:
One police officer, full body, three-quarter SCREEN-RIGHT-facing view in every frame. He holds the one wooden baton in the same hand: his far hand, on the right side of the screen. The near hand stays an empty fist.

He is drawn small with wide empty space around him and stays that size and in the same area of the frame. Neutral until {IMPACT_SECONDS}. At {IMPACT_SECONDS} his chest is jolted straight backward as if poked hard by an invisible rod: shoulders snap back, chin tucks, arms fling OUT to the sides away from the body, the peaked cap pops up a little and lands back on his head. He freezes stiff for a beat, then slowly looks down at the middle of his own chest with wide surprised eyes and raised eyebrows, mustache drooping. Both arms stay out to the sides, well clear of the chest; the baton slips from his far hand and drops beside his feet at 1.4. At 1.6 his knees wobble and he tips stiffly backward like a falling plank toward screen-left, landing flat on his back by 2.4 with the chest facing up and the arms spread out on the ground. One small bounce on landing, the cap rolls off beside his head. From 3.0 completely still, fully inside the frame.

The front of the chest and the star badge stay clearly visible in every frame: never covered by the arms, hands, baton or cap. The chest is drawn unmarked and unchanged; the game adds the hit effect. Keep the torso its normal width and shape the whole time.

Clean family-cartoon slapstick: no blood, bones, gore, holes or open wounds. No beam, laser, smoke, scorch marks, sparks, glow, stars or other particles; the game adds effects. Nothing else is in the picture.

Keep the same face, expression style, costume details, baton length, limb lengths, head size and body scale. One baton only. No gun, radio or extra objects. No extra limbs or fingers. No turning to face the camera.

Locked orthographic-style camera, identical position, zoom and framing. Full body, cap and baton always inside the frame with margin. No pan, orbit, cuts, crossfades or reframing. Flat uniform dark blue-gray background. Sharp individual frames with crisp chunky pixel edges and stable colors. No motion blur, ghost trails, frame blending, added texture, text or logos.

overall_soundscape:
Silent. No speech, sound effects or music.

non_diegetic_music:
N/A'''
        (OUT / (ident + '-prompt.txt')).write_text(prompt + '\n', encoding='utf-8')
        rows.append({'id': ident, 'seconds': 5, 'fps': 24, 'subject_reference': image,
                     'item_reference': 'proxy-grip.png', 'motion_reference': None, 'prompt': prompt})
    queue.atomic_json(OUT / 'animation-queue-manifest.json', rows)
    queue.atomic_json(OUT / 'import-plan.json', {
        'runtime_state': 'death_laser', 'ready': False, 'pilot': 'cop',
        'clips': [{'id': s[0], 'steps': 16} for s in SPECS],
        'impact_seconds': IMPACT_SECONDS,
        'next': ('Review: chest visible and unoccluded in every frame, falls onto back. Then MoGe and import as '
                 'death_laser, then run track_chest.py on the imported clip with --impact at the jolt frame. '
                 'Until then laser deaths use the ordinary death clip with the tracked hole.')})
    print(f'Prepared {len(rows)} laser death pilot shot(s) in {OUT}')


if __name__ == '__main__':
    main()

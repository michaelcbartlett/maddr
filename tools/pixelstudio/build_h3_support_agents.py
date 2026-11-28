"""Prepare revised megaphone captain and suited FBI animation packs; never submit."""
import shutil
from pathlib import Path
from PIL import Image

from build_h3_female_cop import reference
import queue_h3_animations as q

ROOT = Path(__file__).resolve().parents[2]
COMMON = [
    ('idle', 'Feet planted, closed mouth, small breathing loop. Accessories stay still.'),
    ('walk', 'Ordinary alternating walking steps in place, restrained arm movement, level shoulders. Match first and last gait phase.'),
    ('run', 'Quick alternating running strides in place with a small forward lean and restrained arm counter-swing. Match gait phase.'),
    ('backpedal', 'Keep facing right. Alternate backward steps in place, level shoulders, modest knee lift. Match gait phase.'),
    ('flee', 'Keep the original three-quarter right-facing view. Quick backward escape steps in place, slight backward lean. Match gait phase.'),
    ('hurt', 'At 0.6 seconds pull head and shoulders backward slightly, bend knees, return to neutral by 1.5 seconds and hold.'),
    ('stagger', 'At 0.6 seconds lean backward, bend knees deeply and take one small balance-correcting step. Recover by 2.2 seconds and hold.'),
    ('stunned', 'Both feet planted, shoulders slack, head lowered and gently swaying. A small body-only dazed loop.'),
    ('frozen', 'Hold the supplied neutral standing pose completely still for the entire clip.'),
    ('sick', 'Feet planted, shoulders droop, torso hunches slightly and head dips once, then return slowly to the initial pose. Original skin and clothing colors.'),
    ('hypnotized', 'Stiff short alternating walking steps in place, vacant expression, level torso. Match gait phase.'),
    ('tazed', 'Feet planted, tense shoulders and bent elbows. Brief small body tremors, then settle to neutral by 3 seconds. Original opaque skin and clothing.'),
    ('burning', 'Alarmed quick alternating steps in place, tense shoulders and worried expression. Intact original skin and clothes. Match gait phase.'),
    ('search', 'Feet planted, small head glance to each side, one restrained shrug, return to neutral by 3.5 seconds and hold.'),
    ('death-back', 'Neutral until 0.4 seconds. Knees buckle, lower into a seated position, then roll onto the back by 2.5 seconds. Hold the fallen body completely still from 3 to 5 seconds.'),
    ('death-front', 'Neutral until 0.4 seconds. Kneel, lean forward, then settle onto the near side by 2.5 seconds. Hold the fallen body completely still from 3 to 5 seconds.'),
    ('death-poison', 'Shoulders droop, knees fold, exhausted body settles onto its side by 2.7 seconds. Original clothing colors. Hold completely still from 3 to 5 seconds.'),
    ('death-melt', 'Body turns bright sickly green, knees buckle, body softens downward and melts into a compact green puddle by 3 seconds. Original hat and held accessory settle with the body. Hold the puddle still through 5 seconds.'),
    ('death-ash', 'Skin and clothes darken into charcoal, knees fold and the body collapses vertically into a compact low ash pile by 3 seconds. Accessories settle on the pile. Hold completely still through 5 seconds.'),
]
PACKS = {
    'police-captain': {
        'start': 501,
        'source': 'neutral-alpha.png',
        'appearance': 'Peaked cap with gold laurels, gray-streaked hair and beard, cheek scar, cream rolled-sleeve shirt, maroon tie, hanging sunglasses, navy coat draped over shoulders with gold trim and maroon lining, badges, radio, charcoal cargo trousers, brown boots, one red-and-cream megaphone.',
        'carry': 'The megaphone stays attached to its original hand and is carried lowered except during the explicitly requested command movement. Other hand stays empty. Coat hangs from the shoulders and follows body movement.',
        'extra': [
            ('order-raise', 'Feet planted. Raise the megaphone in its original hand from the supplied lowered pose to mouth height by 1.2 seconds. Hold through 3 seconds, then lower by 4 seconds and hold neutral.'),
            ('command', 'Feet planted. Raise the megaphone to mouth height by 0.7 seconds, open and close the mouth while leaning forward slightly from 1 to 2.5 seconds, then lower the megaphone and return to closed-mouth neutral by 3.5 seconds.'),
            ('command-recover', 'Raise the megaphone to mouth height by 0.5 seconds, then lower it slowly to the supplied carried pose by 2 seconds. Settle shoulders, close mouth and hold neutral to 5 seconds.'),
        ],
        'role': {'role': 'buffer support enemy', 'first_wave_target': 16, 'behavior': 'Keeps distance and issues megaphone orders to strengthen nearby allies. Buff values require gameplay tuning.'},
    },
    'fbi-agent': {
        'start': 531,
        'source': 'source.png',
        'appearance': 'Clean-shaven square face, swept brown hair, black sunglasses, earpiece with coiled cable, charcoal business suit, white shirt, dark tie and tie bar, small flag pin, hanging FBI credential, black belt and thigh holster, black shoes, one compact dark semi-automatic pistol.',
        'carry': 'One pistol remains in its original hand with a closed natural grip. Carry the pistol lowered alongside the thigh during ordinary locomotion and idle. Other hand stays empty. Clothing, badge and earpiece remain attached.',
        'extra': [
            ('aim', 'Feet planted. Raise the pistol in its original hand from the thigh to a level right-facing aim by 1 second. Hold through 3 seconds, then lower to the original pose by 4 seconds and hold.'),
            ('shoot', 'Feet planted. Raise the pistol to level right-facing aim by 0.7 seconds. At 1.2 and 2.4 seconds make one short wrist-and-slide recoil movement, returning to the same aim. Lower to original carried pose by 3.7 seconds and hold. Motion is confined to body and attached pistol.'),
            ('strafe-shoot', 'Alternate small lateral steps in place while keeping the three-quarter right-facing torso. Raise the pistol to a right-facing aim and perform one brief wrist recoil at 1.2 and 2.6 seconds while the legs keep stepping. Stable head and shoulders; return to low carried stance by 4 seconds.'),
        ],
        'role': {'role': 'mobile circling ranged enemy', 'first_wave_target': 14, 'behavior': 'Circles the player and fires while repositioning. Distinct from the undercover three-shot burst and roundhouse enemy.'},
    },
}


def main():
    for name, spec in PACKS.items():
        out = ROOT / 'export/comfyui' / name
        refs = out / 'references'
        source = refs / spec['source']
        if not source.is_file():
            raise SystemExit(f'Missing reference: {source}')
        # Composite generated alpha on the established conditioning matte before
        # the existing framing helper reads RGB; retain the original alpha asset.
        rgba = Image.open(source).convert('RGBA')
        matte = Image.new('RGBA', rgba.size, (22, 29, 40, 255))
        matte.alpha_composite(rgba)
        matte.convert('RGB').save(refs / 'conditioning-source.png')
        reference(refs / 'conditioning-source.png', refs / 'body.png', 500, 690)
        reference(refs / 'conditioning-source.png', refs / 'body-small.png', 330, 650)
        shutil.copy2(ROOT / 'export/comfyui/cop/references/proxy-grip.png', refs / 'proxy-grip.png')
        base = ROOT / 'export/comfyui/detective'
        api = q.read_json(base / 'queue-api-template.json')
        q.one_node(api, 'BasicScheduler')[1]['inputs']['steps'] = 16
        q.atomic_json(out / 'queue-api-template.json', api)
        shutil.copy2(base / 'queue-workflow-template.json', out / 'queue-workflow-template.json')
        rows = []
        for number, (action, movement) in enumerate(COMMON + spec['extra'], spec['start']):
            ident = f'{number}-{name}-{action}'
            bounds = 'Generous clear margins around the entire fallen figure.' if action.startswith('death-') else 'The character remains standing on both feet, or alternates supported steps, throughout the full five seconds. End in the original upright stance. Generous clear margins around the entire upright figure.'
            prompt = f'''subject_definitions:
<Subject 1> is the single character in <Picture 1>.
<Picture 2> is a calibration swatch only.

summary:
[reference generation] Solo character joint-motion study: {action}.

retention_analysis:
<Picture 1>: fully_preserved - exact face, proportions, palette, clothing, accessories, thick black outlines and chunky pixel-art style. {spec['appearance']}
<Picture 2>: not_preserved - calibration only.

detailed_description:
One complete character in the supplied three-quarter screen-right view, centered on a uniform flat dark blue-gray background. {spec['carry']}
{movement}
The complete scene consists solely of this character and attached clothing and accessories. Empty surrounding canvas. All visible motion belongs to the body, clothing and held accessory. {bounds} Root stays centered and camera remains fixed at a constant scale and angle. Sharp individual pixel-art frames. Gameplay adds external effects separately.

overall_soundscape:
Silent.

non_diegetic_music:
N/A'''
            (out / f'{ident}-prompt.txt').write_text(prompt + '\n', encoding='utf-8')
            rows.append({'id': ident, 'seconds': 5, 'fps': 24, 'subject_reference': 'body-small.png' if action.startswith('death-') else 'body.png', 'item_reference': 'proxy-grip.png', 'motion_reference': None, 'prompt': prompt})
        q.atomic_json(out / 'animation-queue-manifest.json', rows)
        q.atomic_json(out / 'behavior-plan.json', dict(spec['role'], ready=False, note='Animation preparation only; gameplay and MoGe import follow review. Frozen can reuse a held idle frame; elemental effects depend on fatal damage type.'))
        print(f'Prepared {name}: {len(rows)} clips, 16 steps. Source: {source}', flush=True)


if __name__ == '__main__':
    main()

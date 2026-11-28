"""Prepare the negative-space rebuild and gated H3 packs. No implicit queue changes.

python tools/pixelstudio/noir_pipeline.py inventory
python tools/pixelstudio/noir_pipeline.py prepare scientist --reference PATH
python tools/pixelstudio/noir_pipeline.py queue scientist --check
python tools/pixelstudio/noir_pipeline.py queue scientist --submit
"""
import argparse
import hashlib
import json
import shutil
from pathlib import Path

from PIL import Image
import queue_h3_animations as queue
from build_h3_female_cop import reference as frame_reference

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / 'export/comfyui/noir-pipeline'
DEFAULT_ANIMATION_STEPS = 12
PACKS = ['cop', 'female-cop', 'attack-dog', 'detective', 'swat-shield',
         'brute-cop', 'female-brute-cop', 'pursuer-drone', 'undercover-cop',
         'paramedics', 'fbi-agent', 'police-captain', 'captain-ironclad',
         'surge', 'witch-scientist', 'scientist-disguises']
STYLE = ('Graphic noir negative-space illustration. Strict achromatic grayscale: pale-gray skin, '
         'brighter white hair and coat, black opaque goggles. Broad white planes, '
         'large near-black ink shadows, limited charcoal midtones, angular clean contours. '
         'Minimal interior linework. No pixel-art texture, gradients, hatching, tiny folds, '
         'or baked colored lighting. Clear gaps between arms and torso and between legs. '
         'Where goggles are present, keep them opaque black without baked reflections. Preserve the supplied identity '
         'and compact adult proportions exactly. Empty hands unless a shot explicitly requests a proxy.')
PILOT = [
    ('idle', 'Feet remain planted. Only an extremely slight chest breathing cycle. '
     'Both arms hang beside the torso exactly as the reference, both hands continuously visible '
     'outside the coat at the original hip height. Shoulders, elbows and wrists stay in the '
     'reference pose throughout. Never tuck hands behind the back, put hands in pockets, '
     'fold arms, raise arms or gesture. The final pose matches the first.'),
    ('walk', 'Alternating natural walking strides in place. Restrained arm counter-swing, level head. '
     'Match the first and last gait phase. No weapon or shooting.'),
    ('hurt', 'At one second recoil briefly through the shoulders, bend knees, then recover to neutral by three seconds. Hold.'),
]


def write(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, indent=2) + '\n', encoding='utf-8')


def read(path):
    return json.loads(path.read_text(encoding='utf-8-sig'))


def inventory():
    characters = []
    for name in PACKS:
        manifest = ROOT / 'export/comfyui' / name / 'animation-queue-manifest.json'
        rows = read(manifest) if manifest.exists() else []
        characters.append({'id': name, 'state': 'needs_style_reference',
                           'legacy_manifest': str(manifest.relative_to(ROOT)).replace('\\', '/'),
                           'required_shots': [r['id'] for r in rows],
                           'replacement_ready': False})
    characters.insert(0, {'id': 'scientist', 'state': 'pilot',
                          'required_shots': [x[0] for x in PILOT], 'replacement_ready': False})
    plan = {'version': 1, 'style_reference': 'references/style-master.png',
            'identity_reference': 'references/scientist-identity.png',
            'style_rules': STYLE, 'delivery': {'canvas': [256, 256], 'character_fps': 12,
                'source_fps': 24, 'effects_fps': 60, 'default_window': [1920, 1080]},
            'characters': characters,
            'scenery': [{'id': n, 'state': 'needs_style_reference'} for n in
                        ['street-surfaces', 'buildings-bank-facade', 'cars', 'streetlights',
                         'street-furniture', 'bank-interior-vault', 'gothic-lab', 'teleporter-clone-tanks']],
            'scientist_lighting': {'body': 'diffuse, low specularity', 'goggles': 'high specularity',
                'lens_mask_required': True, 'black_pixels_are_not_a_material_mask': True},
            'materials': ['ink-albedo', 'exact-frame-moge-normal', 'goggle-lens-mask',
                          'wetness-mask', 'roughness-mask'],
            'gates': ['reference_review', 'animation_review', 'selected_frame_hashes',
                      'moge_complete', 'anchors_and_modular_equipment', 'in_game_visual_review']}
    # Inventory is reproducible; progress/review records belong in separate files.
    write(OUT / 'rebuild-plan.json', plan)
    print(f'Inventoried {len(characters)} character groups, 8 scenery groups. No jobs queued.')


def prepare(name, source):
    if name != 'scientist':
        raise ValueError('Complete the scientist style pilot before compiling the rest of the roster.')
    source = source.resolve()
    with Image.open(source) as img:
        if min(img.size) < 512:
            raise ValueError('Use a high-resolution master, at least 512 pixels per side.')
        # Composite alpha only for H3 conditioning, retain the unchanged master too.
        rgba = img.convert('RGBA')
        matte = Image.new('RGBA', rgba.size, (22, 29, 40, 255))
        matte.alpha_composite(rgba)
    pack = OUT / name
    refs = pack / 'references'; refs.mkdir(parents=True, exist_ok=True)
    source_hash = hashlib.sha256(source.read_bytes()).hexdigest()
    receipt = pack / 'reference.json'
    if receipt.exists() and read(receipt)['sha256'] != source_hash:
        raise ValueError('Reference changed. Use a versioned pack rather than overwriting reviewed work.')
    shutil.copy2(source, refs / ('master' + source.suffix))
    matte.convert('RGB').save(refs / 'conditioning.png')
    frame_reference(refs / 'conditioning.png', refs / 'body.png', 500, 690)
    # A neutral calibration image has no weapon semantics in body-only pilot shots.
    Image.new('RGB', (64, 64), (22, 29, 40)).save(refs / 'calibration.png')
    base = ROOT / 'export/comfyui/detective'
    for filename in ['queue-api-template.json', 'queue-workflow-template.json']:
        shutil.copy2(base / filename, pack / filename)
    template = read(pack / 'queue-api-template.json')
    queue.one_node(template, 'BasicScheduler')[1]['inputs']['steps'] = DEFAULT_ANIMATION_STEPS
    write(pack / 'queue-api-template.json', template)
    rows = []
    for number, (action, motion) in enumerate(PILOT, 901):
        prompt = f'''subject_definitions:
<Subject 1> is the scientist in <Picture 1>. <Picture 2> is an empty calibration swatch, not an object.

summary:
[reference generation] Single scientist {action} animation for a graphic-noir game.

retention_analysis:
<Picture 1>: fully_preserved - identity, silhouette, wardrobe, opaque goggles and drawing style. {STYLE}
<Picture 2>: not_preserved - empty calibration swatch only.

detailed_description:
{motion}
Single complete scientist only. Empty hands. Fixed three-quarter screen-right camera, slightly elevated.
Root remains centered, constant scale, full hair and boots within generous margins, ground at 90 percent.
Uniform flat dark blue-gray background, no scenery, floor shadow, text, glow or particles.
Sharp separate drawings without blur, blending or ghosting. No additional limbs or floating parts.
External effects and modular equipment are rendered separately by the game.

overall_soundscape:
Silent.

non_diegetic_music:
N/A'''
        ident = f'{number}-noir-scientist-{action}'
        (pack / f'{ident}-prompt.txt').write_text(prompt + '\n', encoding='utf-8')
        rows.append({'id': ident, 'seconds': 5, 'fps': 24, 'subject_reference': 'body.png',
                     'item_reference': 'calibration.png', 'motion_reference': None, 'prompt': prompt})
    write(pack / 'animation-queue-manifest.json', rows)
    write(receipt, {'source': str(source), 'sha256': source_hash,
                    'role': 'style-pilot candidate', 'installed': False})
    print(f'Prepared {len(rows)} pilot clips at {pack}. No jobs queued.')


def reviewed_clips(pack, review_path):
    """Bind each selected frame range to the exact reviewed video."""
    known = {r['id'] for r in read(pack / 'animation-queue-manifest.json')}
    clips = read(review_path).get('clips', [])
    approved = [c for c in clips if c.get('status') == 'approved']
    if not approved:
        raise ValueError('No visually approved clips in the review.')
    for clip in approved:
        if clip['id'] not in known:
            raise ValueError('Review contains an unknown shot: ' + clip['id'])
        source = Path(clip['source'])
        if hashlib.sha256(source.read_bytes()).hexdigest() != clip['source_sha256']:
            raise ValueError('Reviewed source changed: ' + clip['id'])
        selected = clip.get('selected_frames', [])
        if not selected or any(type(i) != int or i < 0 for i in selected):
            raise ValueError('Explicit source-frame selection required: ' + clip['id'])
        if any(b - a != 2 for a, b in zip(selected, selected[1:])):
            raise ValueError('12 fps delivery requires consecutive alternate 24 fps source frames.')
        if not clip.get('reason'):
            raise ValueError('Record the visual review reason: ' + clip['id'])
    return approved


def moge(name, review_path, mode):
    import queue_h3_moge as maps
    pack = OUT / name
    approved = reviewed_clips(pack, review_path)
    # Use only exact reviewed files. A newer unreviewed output in the source batch
    # will be rejected by queue_h3_moge's SHA check rather than silently substituted.
    framing = {'version': 1, 'clips': {c['id']: {
        'source_sha256': c['source_sha256'], 'selected_frames': c['selected_frames'],
        'allowed_frames': [], 'reason': c['reason']} for c in approved}}
    state = ROOT / '.local/noir-moge' / name
    write(state / 'framing-review.json', framing)
    args = ['--pack', str(pack), '--state-dir', str(state), '--shots',
            ','.join(c['id'] for c in approved), '--framing-review', str(state / 'framing-review.json')]
    if mode: args.append(mode)
    return maps.main(args)


def export(name, review_path):
    """Stage full-canvas 256px atlases only when every selected MoGe map exists."""
    import av
    import numpy as np
    from review_h3_modular_batch import matte
    from noir_normal_filter import smooth_regions
    pack = OUT / name
    approved = reviewed_clips(pack, review_path)
    index = read(ROOT / '.local/noir-moge' / name / 'normal-frame-index.json')
    indexed = {c['id']: c for c in index['clips']}
    staging = ROOT / '.local/noir-staged' / name
    for review in approved:
        clip = indexed[review['id']]
        if clip['source_sha256'] != review['source_sha256']:
            raise ValueError('MoGe belongs to an older source: ' + clip['id'])
        frames = clip['frames']
        if [f['frame'] for f in frames] != review['selected_frames']:
            raise ValueError('MoGe selection differs from visual review: ' + clip['id'])
        if any(not Path(f['normal']).is_file() for f in frames):
            raise ValueError('Complete and collect all exact-frame MoGe maps before export.')
        lookup = {f['frame']: f for f in frames}; rendered = []
        with av.open(review['source']) as video:
            for i, decoded in enumerate(video.decode(video=0)):
                if i not in lookup: continue
                record = lookup[i]; image = decoded.to_image().convert('RGB')
                key = hashlib.sha256(np.asarray(image).tobytes()).hexdigest()[:24]
                if key != record['key']:
                    raise ValueError('Decoded source-frame hash mismatch.')
                alpha = matte(image)
                # Whole source canvas scales identically in every frame, preventing
                # per-frame trim/resize from producing size pumping or foot jitter.
                gray = image.convert('L').convert('RGBA'); gray.putalpha(alpha)
                source_rgba = gray.copy()
                gray = gray.resize((256, 256), Image.Resampling.LANCZOS)
                with Image.open(record['normal']) as normal:
                    if normal.size != image.size:
                        raise ValueError('Normal map size differs from source frame.')
                    filtered = smooth_regions(normal, source_rgba)
                    vectors = np.asarray(filtered.resize((256, 256), Image.Resampling.BILINEAR)).astype(float) / 127.5 - 1
                vectors /= np.maximum(np.linalg.norm(vectors, axis=2, keepdims=True), 1e-6)
                normal = Image.fromarray(np.uint8(np.clip((vectors + 1) * 127.5, 0, 255))).convert('RGBA')
                normal.putalpha(gray.getchannel('A')); rendered.append((gray, normal))
        if len(rendered) != len(frames):
            raise ValueError('Missing selected video frames during export.')
        staging.mkdir(parents=True, exist_ok=True)
        size = (256 * 8, 256 * ((len(rendered) + 7) // 8))
        for channel, suffix in [(0, ''), (1, '_n')]:
            sheet = Image.new('RGBA', size)
            for i, pair in enumerate(rendered): sheet.paste(pair[channel], ((i % 8) * 256, (i // 8) * 256))
            sheet.save(staging / (clip['id'] + suffix + '.png'))
        write(staging / (clip['id'] + '.json'), {'frame_count': len(frames), 'fps': 12,
            'canvas': [256, 256], 'origin': [128, 230], 'source_sha256': review['source_sha256'],
            'source_frames': [f['frame'] for f in frames], 'normal_keys': [f['key'] for f in frames],
            'normal_filter': 'connected-ink-region, sigma=14, flatten=0.18; raw source cache retained',
            'installed': False, 'needs': ['per-frame lens masks', 'modular arm and equipment sockets', 'in-game review']})
        print('Staged:', staging / clip['id'])
    return 0


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('command', choices=['inventory', 'prepare', 'queue', 'moge', 'export'])
    parser.add_argument('character', nargs='?', default='scientist')
    parser.add_argument('--reference', type=Path)
    parser.add_argument('--review', type=Path)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument('--check', action='store_true')
    mode.add_argument('--submit', action='store_true')
    mode.add_argument('--collect', action='store_true')
    args = parser.parse_args()
    try:
        if args.command == 'inventory': inventory()
        elif args.command == 'prepare':
            if not args.reference: parser.error('prepare requires --reference')
            prepare(args.character, args.reference)
        elif args.command in ('moge', 'export'):
            if not args.review: parser.error('moge/export requires --review')
            if args.character != 'scientist': raise ValueError('Scientist pilot only until reviewed.')
            if args.command == 'export': return export(args.character, args.review)
            return moge(args.character, args.review, '--submit' if args.submit else '--collect' if args.collect else '--check' if args.check else None)
        else:
            if args.character != 'scientist':
                raise ValueError('Only the scientist pilot is enabled until its visual review passes.')
            params = ['--pack', str(OUT / args.character), '--steps', str(DEFAULT_ANIMATION_STEPS),
                      '--state-dir', str(ROOT / '.local/noir-h3' / args.character)]
            if args.check: params.append('--check')
            if args.submit: params.append('--submit')
            return queue.main(params)
        return 0
    except (ValueError, OSError) as exc:
        parser.exit(1, f'ERROR: {exc}\n')


if __name__ == '__main__':
    raise SystemExit(main())

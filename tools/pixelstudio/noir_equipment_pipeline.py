"""Audit all modules and prepare Scientist-bound equipment pilots, without queueing by default.

The three installed blaster upgrades use the existing 3D weapon ink rig. Legacy
body equipment needs illustrated layers, exact-frame normals and new sockets;
legacy weapon modules need their own geometry and gameplay ports.
"""
import argparse
import hashlib
import json
import shutil
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PACK = ROOT / 'export/comfyui/noir-pipeline/equipment'
DOCTOR = ROOT / 'godot/art/noir-ready-doctor'
STATE = ROOT / '.local/noir-equipment'
PILOTS = ['magnet', 'tesla_helmet', 'bionic_arm']
PILOT_VIEWS = ['southeast', 'east', 'northwest']
BODY_WORDS = ('belt', 'palm', 'wrist', 'glove', 'collar', 'coat', 'shoulder', 'head',
              'helmet', 'hair', 'arm', 'fist', 'forearm', 'elbow', 'knuckle', 'boots',
              'ankle', 'backpack', 'back', 'chest', 'skin', 'eye', 'neck', 'cape',
              'goggles', 'monocle', 'temple', 'pocket', 'hat', 'moustache', 'satchel')
WEAPON_WORDS = ('gun', 'blaster', 'barrel', 'muzzle', 'emitter', 'nozzle', 'breech',
                'stock', 'magazine', 'hopper', 'bayonet', 'sight')


def read(path):
    return json.loads(path.read_text(encoding='utf-8-sig'))


def write(path, data):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(data, indent=2) + '\n', encoding='utf-8')


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def routes(item):
    """Routing suggestions only; the item's exact look is retained for review."""
    look = item.get('look', '').lower()
    body = any(word in look for word in BODY_WORDS)
    weapon = any(word in look for word in WEAPON_WORDS)
    return (['illustrated_scientist_layer'] if body else []) + (
        ['ink_weapon_geometry'] if weapon else []) or ['prop_or_effect_review']


def audit():
    doctor = read(DOCTOR / 'directions.json')
    installed = read(ROOT / 'godot/noir/depot_catalog.json')['modules']
    items = read(ROOT / 'godot/data/items.json')
    result = {
        'version': 1,
        'scientist_rig': 'godot/noir/ready_doctor_rig.gd',
        'scientist_pose_index_sha256': sha(DOCTOR / 'directions.json'),
        'views': [v['name'] for v in doctor['views']],
        'installed_prototype_modules': installed,
        'routing_is_provisional': True,
        'legacy_items': [{
            'id': item['id'], 'name': item['name'], 'look': item.get('look', ''),
            'routes': routes(item), 'shop_ready': False,
            'state': 'needs_noir_port',
            'required_gates': ['design_and_slot_review', 'gameplay_port',
                               'illustrated_layers_or_weapon_geometry',
                               'exact_source_normals', 'per_pose_sockets_and_occlusion',
                               'walk_run_push_dash_turn_test', 'in_game_review'],
            'first_pilot': item['id'] in PILOTS,
        } for item in items],
        'rules': [
            'Never use rejected geometric body limbs or turn on body_kit as finished equipment.',
            'Weapon geometry reuses the grip and muzzle contract; it does not need new Scientist drawings.',
            'Body layers must follow each current Scientist pose, with explicit front/back masks and anchors.',
            'Animation normals must match the exact visually reviewed source and frame selection.',
            'Pilot approval precedes the other facings and walk/run/push/dash/turn batches.',
            'Prepared prompts and legacy art do not imply installed or visually approved assets.',
        ],
    }
    write(PACK / 'readiness.json', result)
    print(f"{len(installed)} blaster modules installed; {len(items)} legacy items need a noir port.")
    return result


def prepare(item_ids, view_names):
    from PIL import Image
    import queue_h3_animations as queue
    inventory = audit()
    doctor = read(DOCTOR / 'directions.json')
    views = {v['name']: v for v in doctor['views']}
    items = {item['id']: item for item in inventory['legacy_items']}
    for item_id in item_ids:
        if item_id not in items:
            raise ValueError('Unknown equipment: ' + item_id)
        if 'illustrated_scientist_layer' not in items[item_id]['routes']:
            raise ValueError(item_id + ': build weapon geometry or review prop routing first.')
    if any(view not in views for view in view_names):
        raise ValueError('Unknown Scientist facing.')
    refs = PACK / 'references'
    refs.mkdir(parents=True, exist_ok=True)
    template = ROOT / 'export/comfyui/noir-pipeline/isolated-arms'
    for filename in ['queue-api-template.json', 'queue-workflow-template.json']:
        shutil.copy2(template / filename, PACK / filename)
    api = queue.read_json(PACK / 'queue-api-template.json')
    queue.one_node(api, 'BasicScheduler')[1]['inputs']['steps'] = 12
    write(PACK / 'queue-api-template.json', api)
    Image.new('RGB', (64, 64), (22, 29, 40)).save(refs / 'calibration.png')
    rows = []
    for item_id in item_ids:
        item = items[item_id]
        for view_name in view_names:
            source = DOCTOR / views[view_name]['folder'] / 'body.png'
            image = Image.open(source).convert('RGBA')
            matte = Image.new('RGBA', image.size, (22, 29, 40, 255))
            matte.alpha_composite(image)
            reference = view_name + '-scientist.png'
            matte.convert('RGB').save(refs / reference)
            # Stable shot IDs survive filtering or adding more pilot items.
            number = next(i for i, entry in enumerate(inventory['legacy_items']) if entry['id'] == item_id)
            ident = f'{100 + number:03d}-{item_id.replace("_", "-")}-{view_name}'
            prompt = f'''subject_definitions:
<Subject 1> is the exact Scientist in <Picture 1>. <Picture 2> is an empty swatch, not a prop.

summary:
[reference generation] {item['name']} fitted to the Scientist, {view_name} equipment integration pilot.

retention_analysis:
<Picture 1>: fully_preserved - the exact face, opaque black goggles, hair, coat, hands, body proportions, pose, framing and grayscale graphic noir illustration. Do not redraw the character or move the joints.
<Picture 2>: not_preserved - neutral swatch only.

detailed_description:
Fit exactly one module: {item['look']}. Interpret colors as distinct grayscale material values; no baked colored glow or lighting. Broad white planes, large black ink shadows, minimal interior lines. Only the specified module is added. Preserve the existing illustrated organic hands and arms unless the module explicitly replaces one. Fixed {view_name} camera, feet planted, identical full-body framing. Hold still for five seconds with no camera motion, firing, gesture or particles. Preserve readable gaps, coat silhouette and grip-hand position. Do not add a weapon or fill hidden fingers with invented geometry. Plain uniform dark blue-gray background. This is an integration reference for subsequent isolated equipment layers, not a whole-character replacement.

overall_soundscape:
Silent.

non_diegetic_music:
N/A'''
            (PACK / (ident + '-prompt.txt')).write_text(prompt + '\n', encoding='utf-8')
            rows.append({'id': ident, 'seconds': 5, 'fps': 24,
                         'subject_reference': reference, 'item_reference': 'calibration.png',
                         'motion_reference': None, 'prompt': prompt, 'equipment_id': item_id,
                         'facing': view_name, 'scientist_body_sha256': sha(source),
                         'scientist_pose_sha256': views[view_name]['source_sha256']})
    write(PACK / 'animation-queue-manifest.json', rows)
    write(PACK / 'review-template.json', {'clips': [{
        'id': row['id'], 'status': 'pending', 'source': '', 'source_sha256': '',
        'selected_frames': [], 'reason': '',
        'scientist_body_sha256': row['scientist_body_sha256'],
        'needs': ['isolated equipment alpha', 'exact-frame normals', 'attachment socket',
                  'front/back occlusion masks', 'all current animation poses', 'in-game review'],
    } for row in rows]})
    print(f'Prepared {len(rows)} static integration pilots at 12 steps. No jobs queued.')


def validate_references():
    views = {v['name']: v for v in read(DOCTOR / 'directions.json')['views']}
    for row in read(PACK / 'animation-queue-manifest.json'):
        view = views[row['facing']]
        if row['scientist_body_sha256'] != sha(DOCTOR / view['folder'] / 'body.png') or row['scientist_pose_sha256'] != view['source_sha256']:
            raise ValueError('Scientist reference changed; prepare a fresh pilot: ' + row['id'])


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest='command', required=True)
    sub.add_parser('audit')
    prep = sub.add_parser('prepare')
    prep.add_argument('--items', default=','.join(PILOTS))
    prep.add_argument('--views', default=','.join(PILOT_VIEWS))
    enqueue = sub.add_parser('queue')
    enqueue.add_argument('--shots')
    enqueue.add_argument('--limit', type=int, default=1)
    mode = enqueue.add_mutually_exclusive_group()
    mode.add_argument('--check', action='store_true')
    mode.add_argument('--submit', action='store_true')
    normals = sub.add_parser('moge')
    normals.add_argument('--review', type=Path, required=True)
    mode = normals.add_mutually_exclusive_group()
    mode.add_argument('--check', action='store_true')
    mode.add_argument('--submit', action='store_true')
    mode.add_argument('--collect', action='store_true')
    args = parser.parse_args(argv)
    try:
        if args.command == 'audit':
            audit()
        elif args.command == 'prepare':
            prepare(args.items.split(','), args.views.split(','))
        elif args.command == 'queue':
            import queue_h3_animations as queue
            validate_references()
            options = ['--pack', str(PACK), '--state-dir', str(STATE / 'h3'), '--limit', str(args.limit)]
            if args.shots:
                options += ['--shots', args.shots]
            if args.check:
                options.append('--check')
            if args.submit:
                options.append('--submit')
            return queue.main(options)
        else:
            import noir_pipeline as pipeline
            validate_references()
            mode = '--submit' if args.submit else '--collect' if args.collect else '--check' if args.check else None
            return pipeline.moge('equipment', args.review, mode)
        return 0
    except (ValueError, OSError, KeyError) as exc:
        parser.exit(1, 'ERROR: ' + str(exc) + '\n')


if __name__ == '__main__':
    raise SystemExit(main())

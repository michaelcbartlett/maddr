"""Audit installed cop art against its reviewed pixels and exact-frame MoGe.

Use --complete before enabling the full combat scene. Without it, report the
remaining clips while still rejecting corrupt or mismatched installed assets.
"""
import argparse
import hashlib
import json
from pathlib import Path

from PIL import Image
import noir_cop_profile as profile

ROOT = Path(__file__).resolve().parents[2]
ART = ROOT / 'godot/art' / ('noir-' + profile.SLUG)
STATE = profile.state()
ACTIONS = ['walk', 'baton-hit', 'death-shot', 'death-collapse',
           'death-poison', 'death-radiation', 'death-fire', 'death-electric']
if profile.DETECTIVE:ACTIONS = ['walk','shoot','run','backpedal'] + ACTIONS[2:]


def read(path):
    return json.loads(path.read_text(encoding='utf-8-sig'))


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def audit(complete=False):
    errors, missing = [], []
    clips = frames = 0
    for view in read(ART / 'directions.json')['views']:
        name = view['name']
        for action in ACTIONS:
            path = ART / name / (action + '.json')
            if not path.exists():
                missing.append(name + '/' + action)
                continue
            clip = read(path)
            review = read(STATE / name / action / 'review.json')
            clips += 1
            def check(condition, message):
                if not condition:
                    errors.append(name + '/' + action + ': ' + message)
            check(clip['pose_sha256'] == view['source_sha256'], 'wrong pose revision')
            check(review.get('frames_reviewed'), 'unreviewed clean frames')
            check(clip['source_sha256'] == review['source_sha256'], 'wrong video revision')
            check(len(clip['frames']) == len(review['frames']), 'frame count mismatch')
            if action in ['baton-hit','shoot']:
                check(0 <= clip.get('impact_frame', -1) < len(clip['frames']), 'missing strike contact')
            for index, frame in enumerate(clip['frames']):
                frames += 1
                body_path, normal_path = [ART / name / frame[key] for key in ['body', 'normal']]
                source = Path(review['frames'][index]['folder'])
                body, normal = [Image.open(p).convert('RGBA') for p in [body_path, normal_path]]
                check(sha(body_path) == frame.get('body_sha256', sha(source / 'doctor.png')), f'{index}: albedo hash mismatch')
                check(sha(normal_path) == frame.get('normal_sha256', sha(source / 'doctor_n.png')), f'{index}: normal hash mismatch')
                check(body.size == normal.size == (768, 768), f'{index}: wrong dimensions')
                check(body.getchannel('A').tobytes() == normal.getchannel('A').tobytes(),
                      f'{index}: normal/albedo alpha mismatch')
                provenance = frame.get('normal_provenance') or read(source / 'doctor.json')
                check(provenance['normal_mode'] == 'moge-2', f'{index}: missing MoGe')
                check(sha(source / 'doctor.png') == sha(body_path),
                      f'{index}: installed pixels differ from reviewed pixels')
                check(sha(source / 'doctor-conditioning.png') == provenance['conditioning_sha256'],
                      f'{index}: normal belongs to different conditioning')
                if action not in ['walk','run','backpedal']:
                    bounds = body.getchannel('A').getbbox()
                    check(bounds is not None and bounds[3] == review['ground'],
                          f'{index}: frame is not on the authored ground line')
    if complete:
        errors.extend('Missing clip: ' + name for name in missing)
    print(f'Cop art audit: {clips}/{len(ACTIONS)*8} clips, {frames} frames, {len(errors)} errors')
    if missing:
        print('Remaining: ' + ', '.join(missing))
    for error in errors:
        print('ERROR: ' + error)
    return bool(errors)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--complete', action='store_true')
    raise SystemExit(audit(parser.parse_args().complete))

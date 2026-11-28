"""Build the static lighting lab with exact-source MoGe maps; no animations."""
import argparse
import hashlib
import io
import json
import time
import urllib.parse
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
import queue_h3_animations as q
from comfy_persistent_client import PersistentClient
from queue_h3_moge import graph
from moge_normals import CACHE
from noir_normal_filter import smooth_regions

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / 'godot/art/noir-light-lab'
STATE = ROOT / '.local/noir-light-lab'


def prepare(doctor, scenery=None):
    OUT.mkdir(parents=True, exist_ok=True); STATE.mkdir(parents=True, exist_ok=True)
    source = Image.open(doctor).convert('RGBA')
    source = source.resize((768, 768), Image.Resampling.LANCZOS)
    source.save(OUT / 'doctor.png')
    matte = Image.new('RGBA', source.size, (22, 29, 40, 255)); matte.alpha_composite(source)
    matte.convert('RGB').save(STATE / 'doctor-conditioning.png')
    # Semantic material shapes are explicitly authored for this one approved pose.
    # They are NOT inferred from black pixels and must not be reused on animation.
    mask = Image.new('L', (1280, 1280))
    draw = ImageDraw.Draw(mask)
    lenses = [(699, 350, 43, 45), (806, 327, 32, 38)]
    lens_normals = np.zeros((1280, 1280, 3), dtype=np.float32)
    lens_normals[:] = (0, 0, 1)
    yy, xx = np.mgrid[:1280, :1280]
    for cx, cy, rx, ry in lenses:
        draw.ellipse((cx-rx, cy-ry, cx+rx, cy+ry), fill=255)
        x = (xx-cx)/rx; y = (yy-cy)/ry; inside = x*x+y*y <= 1
        # Convex glass lens, in OpenGL convention. Godot converts its Y direction.
        z = np.sqrt(np.maximum(0.01, 1 - 0.70*(x*x+y*y)))
        vec = np.stack((x*0.84, -y*0.84, z), axis=-1)
        vec /= np.maximum(np.linalg.norm(vec, axis=-1, keepdims=True), 1e-6)
        lens_normals[inside] = vec[inside]
    mask.resize((768, 768), Image.Resampling.LANCZOS).save(OUT / 'doctor_lenses.png')
    Image.fromarray(np.uint8(np.clip((lens_normals+1)*127.5, 0, 255))).resize((768, 768), Image.Resampling.BILINEAR).save(OUT / 'doctor_lens_normals.png')
    if scenery:
        Image.open(scenery).convert('RGB').save(OUT / 'scenery.png')
    print('Prepared static albedo and pose-specific lens material maps.', flush=True)


def normals(name, client):
    source = STATE / 'doctor-conditioning.png' if name == 'doctor' else OUT / 'scenery.png'
    frame = Image.open(source).convert('RGB')
    key = hashlib.sha256(np.asarray(frame).tobytes()).hexdigest()[:24]
    cached = CACHE / (key + '.png')
    state_path = STATE / (name + '-moge.json')
    state = q.read_json(state_path) if state_path.exists() else {}
    if not cached.exists():
        if state.get('key') != key:
            asset = {'source': str(source), 'server_path': 'MadVillain_Normals/'+key+'.png'}
            client.upload(asset)
            state = {'key': key, 'source': str(source), 'prompt_id': str(__import__('uuid').uuid4())}
            # Persist the request ID before POST; uncertain submissions are not retried.
            q.atomic_json(state_path, state)
            client.post('/prompt', {'prompt_id': state['prompt_id'], 'prompt': graph(key, asset['server_path'])})
            print('Queued static MoGe:', name, state['prompt_id'], flush=True)
        deadline = time.monotonic() + 900
        while time.monotonic() < deadline:
            result = client.get('/history/'+state['prompt_id']).get(state['prompt_id'])
            if result:
                if result['status']['status_str'] != 'success': raise RuntimeError(str(result['status'])[:500])
                item = result['outputs']['5']['images'][0]
                payload = client.request('/view?' + urllib.parse.urlencode(item))
                normal = Image.open(io.BytesIO(payload)).convert('RGB')
                if normal.size != frame.size: raise RuntimeError('MoGe dimensions differ from source')
                CACHE.mkdir(parents=True, exist_ok=True); normal.save(cached)
                break
            time.sleep(3)
        else: raise TimeoutError('MoGe remains queued; rerun to collect without duplication.')
    normal = Image.open(cached).convert('RGBA')
    if normal.size != frame.size: raise RuntimeError('Cached MoGe dimensions differ from source')
    if name == 'doctor':
        albedo = Image.open(OUT/'doctor.png').convert('RGBA')
        normal = smooth_regions(normal,albedo).convert('RGBA')
        normal.putalpha(albedo.getchannel('A'))
    normal.save(OUT / (name+'_n.png'))
    q.atomic_json(OUT / (name+'.json'), {'normal_mode': 'moge-2', 'cache_key': key,
        'conditioning_sha256': hashlib.sha256(source.read_bytes()).hexdigest(),
        'size': list(frame.size), 'animated': False,
        'normal_filter': {'type': 'connected-ink-region', 'sigma': 14.0, 'flatten': 0.18} if name == 'doctor' else None})
    print('Installed exact-source static normals:', name, flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--doctor', type=Path, default=ROOT/'export/comfyui/noir-pipeline/references/scientist-gray-v1.png')
    parser.add_argument('--scenery', type=Path)
    parser.add_argument('--normals', nargs='+', choices=['doctor', 'scenery'])
    args = parser.parse_args()
    prepare(args.doctor, args.scenery)
    if args.normals:
        client = PersistentClient('http://127.0.0.1:8188')
        for name in args.normals: normals(name, client)


if __name__ == '__main__': main()

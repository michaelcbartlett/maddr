"""Generate raw sound-effect takes with the locally installed MiniMax H3 model.

Usage: python generate_sfx.py <recipes.json> <output folder> [--server http://127.0.0.1:8188] [cue ...]
Needs a running local ComfyUI. Each recipe is {"look": what the camera sees, "sound": what is heard,
"seeds": [..], "frames": 124}. Only the audio is decoded; takes land as <cue>-<seed>.flac.
master_sfx.py cuts, cleans and levels them.
"""
from pathlib import Path
import argparse
import json
import time
import urllib.request

UNET = 'dasiwa_minimax_h3_ref2va_v5xs_pruned_graviton_int8_row-wise_convrot_runtime_mixed.safetensors'
CLIP = 'qwen3vl_32b_heretic_minimax_h3_nvfp4.safetensors'
DRY = ('Close-miked in a silent, acoustically dry studio. Complete silence between sounds. No room ambience, '
       'no speech, no voices, no background noise.')


def graph(prompt, seed, frames, prefix, steps):
    return {
        'unet': {'class_type': 'UNETLoader', 'inputs': {'unet_name': UNET, 'weight_dtype': 'default'}},
        'clip': {'class_type': 'CLIPLoader', 'inputs': {'clip_name': CLIP, 'type': 'minimax', 'device': 'default'}},
        'vvae': {'class_type': 'VAELoader', 'inputs': {'vae_name': 'minimax_h3_video_vae_fp16.safetensors'}},
        'avae': {'class_type': 'VAELoader', 'inputs': {'vae_name': 'minimax_h3_audio_vae_fp32.safetensors'}},
        'shift': {'class_type': 'MiniMaxH3SigmaShift', 'inputs': {'model': ['unet', 0], 'shift_video': 10.0, 'shift_audio': 3.0}},
        'cond': {'class_type': 'MiniMaxH3ImageToVideo', 'inputs': {'clip': ['clip', 0], 'vae': ['vvae', 0], 'prompt': prompt,
                 'width': 448, 'height': 256, 'length': frames}},
        'guide': {'class_type': 'BasicGuider', 'inputs': {'model': ['shift', 0], 'conditioning': ['cond', 0]}},
        'sampler': {'class_type': 'KSamplerSelect', 'inputs': {'sampler_name': 'euler'}},
        'sigmas': {'class_type': 'BasicScheduler', 'inputs': {'model': ['shift', 0], 'scheduler': 'simple', 'steps': steps, 'denoise': 1.0}},
        'noise': {'class_type': 'RandomNoise', 'inputs': {'noise_seed': seed}},
        'sample': {'class_type': 'SamplerCustomAdvanced', 'inputs': {'noise': ['noise', 0], 'guider': ['guide', 0], 'sampler': ['sampler', 0],
                   'sigmas': ['sigmas', 0], 'latent_image': ['cond', 1]}},
        'audio': {'class_type': 'VAEDecodeAudio', 'inputs': {'samples': ['sample', 0], 'vae': ['avae', 0]}},
        'save': {'class_type': 'SaveAudio', 'inputs': {'audio': ['audio', 0], 'filename_prefix': prefix}},
    }


def call(url, body=None):
    data = json.dumps(body).encode() if body is not None else None
    request = urllib.request.Request(url, data, {'Content-Type': 'application/json'})
    try:
        return json.load(urllib.request.urlopen(request, timeout=60))
    except urllib.error.HTTPError as error:
        raise SystemExit(error.read().decode()[:3000])


def main():
    parser = argparse.ArgumentParser(); parser.add_argument('recipes'); parser.add_argument('out'); parser.add_argument('cues', nargs='*')
    parser.add_argument('--server', default='http://127.0.0.1:8188'); parser.add_argument('--steps', type=int, default=16)
    args = parser.parse_args()
    out = Path(args.out); out.mkdir(parents=True, exist_ok=True)
    recipes = json.loads(Path(args.recipes).read_text(encoding='utf-8')); jobs = {}
    for cue, r in recipes.items():
        if args.cues and cue not in args.cues: continue
        prompt = (f"integrated_multimodal_description: [Shot 1] {r['look']} Locked static camera, single continuous shot.\n\n"
                  f"overall_soundscape: {r['sound']} {r.get('space', DRY)}\n\nnon_diegetic_music: {r.get('music', 'N/A')}")
        for seed in r.get('seeds', [1]):
            if (out / f'{cue}-{seed}.flac').exists(): continue
            reply = call(args.server + '/prompt', {'prompt': graph(prompt, seed, r.get('frames', 124), f'sfx/{cue}-{seed}', args.steps)})
            jobs[reply['prompt_id']] = f'{cue}-{seed}'
    print(len(jobs), 'takes queued', flush=True); started = time.time()
    while jobs:
        time.sleep(2)
        for pid, name in list(jobs.items()):
            entry = call(f'{args.server}/history/{pid}').get(pid)
            if not entry: continue
            del jobs[pid]
            clips = entry['outputs'].get('save', {}).get('audio', [])
            if not clips:
                print('FAILED', name, json.dumps(entry['status'])[-600:], flush=True); continue
            c = clips[0]
            url = f"{args.server}/view?filename={c['filename']}&subfolder={c['subfolder']}&type={c['type']}"
            (out / f'{name}.flac').write_bytes(urllib.request.urlopen(url, timeout=60).read())
            print(f'{time.time() - started:6.0f}s {name}', flush=True)


if __name__ == '__main__': main()

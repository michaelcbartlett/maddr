"""Build the civilians pack (export/comfyui/civilians): reference stills cut from the approved design clips (901-904)
and one row per animation. States with an approved motion copy it; the panic run is prompted, as no roster clip has it.

  python tools/pixelstudio/add_civilians.py            # write references and rows
Queue with queue_h3_animations.py --pack export/comfyui/civilians --state-dir .local/civilians.
"""
import json, shutil, subprocess, sys
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage
sys.path.insert(0, str(Path(__file__).parent))
import approved_motion as am, queue_h3_animations as q

ROOT = am.ROOT; PACK = ROOT / 'export/comfyui/civilians'
BATCH = ROOT / '.local/comfy-civilians/output/video/mad-villain-sprite/batch'
MOTIONS = ROOT / 'export/comfyui/illustrated-officers/references'
PEOPLE = {
    'suit': (911, '901-design-suit', 'man', 'slicked dark hair graying at the temples, round wire glasses, thick black moustache, plum three-piece suit, mustard tie, gold watch chain, white cuffs and polished black shoes', 'Both hands are EMPTY.'),
    'tourist': (931, '902-design-tourist', 'man', 'wide straw sun hat, messy blond hair, teal shirt with orange flowers, khaki shorts, a black camera hanging on its neck strap at the chest, white socks and brown sandals', 'Both hands are EMPTY; the camera stays on its strap.'),
    'granny': (951, '903-design-granny', 'elderly woman', 'silver hair in a round bun, glasses on a chain, lavender cardigan, cream blouse, long moss-green pleated skirt, brown shoes and ONE brown handbag hanging from her forearm', 'She carries only the brown handbag.'),
    'jogger': (971, '904-design-jogger', 'woman', 'short black afro, orange headband, white earbuds, zipped coral running jacket, charcoal track trousers with a white side stripe, wristwatch and white-and-orange trainers', 'Both hands are EMPTY.'),
    # The inmate freed in the prison finale only stands, walks and runs.
    'prisoner': (991, '905-design-prisoner', 'man', 'shaved head with dark stubble, thick eyebrows, plain bright orange prison jumpsuit with rolled sleeves, white undershirt collar and plain white slip-on shoes', 'Both hands are EMPTY.'),
}
PRISONER = {'idle', 'walk', 'run'}
# Loops only use source frames 30-62, so 3 seconds is enough; one-shot actions need longer.
SECONDS = {'hurt': 4, 'death': 5, 'death-launch': 5}
PILOTS = {912, 913, 952}   # rendered at 5 seconds before the loops were shortened
# (offset, state, approved motion or None, action)
STATES = [
    (0, 'idle', None, 'Stand still in a loop with slow quiet breathing and one blink. Match the first and last pose.'),
    (1, 'walk', 'walk--724-illustrated-medic-walk', 'Walk in place through two relaxed alternating strides, arms swinging gently.'),
    (2, 'run', 'run--725-illustrated-medic-run', 'Run in place with strong alternating strides, arms pumping.'),
    (2, 'flee', None, 'Run in place in terror, facing screen-right: fast alternating knee lifts, BOTH arms thrown up and waving beside the head, mouth wide open, eyes wide. A continuous looping sprint with a steady rhythm; the body stays centred.'),
    (3, 'hurt', 'hurt--730-illustrated-medic-hurt', 'Flinch once, shoulders recoiling, and recover quickly.'),
    (4, 'stunned', 'stunned--732-illustrated-medic-stunned', 'Sway dizzily on planted feet in a loop.'),
    (5, 'sick', 'sick--734-illustrated-medic-sick', 'Hunch and cough weakly, then remain unsteady.'),
    (6, 'burning', 'burning--737-illustrated-medic-burning', 'Panic and pat at the clothing in place. No flames, smoke or glow are drawn.'),
    (7, 'death', 'death--738-illustrated-medic-death', 'Lose balance, fall backward and hold the final lying pose. No blood.'),
    (8, 'death-launch', 'death-launch--743-illustrated-medic-death-launch', 'Recoil upward and backward from an impact, land, and settle lying down. No blood. Leave room above and beside the character.'),
]

def still(kind, clip):
    """The design clip's middle frame with its flat backdrop and floor shadow removed."""
    import imageio_ffmpeg
    video = sorted((BATCH / clip).glob('*.mp4'))[-1]
    raw = subprocess.run([imageio_ffmpeg.get_ffmpeg_exe(), '-v', 'error', '-i', str(video), '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-'], capture_output=True).stdout
    frames = np.frombuffer(raw, np.uint8).reshape(-1, 768, 768, 3); a = frames[len(frames) // 2].astype(int)
    bg = np.median(np.concatenate([a[:20].reshape(-1, 3), a[-20:].reshape(-1, 3)]), axis=0)
    lab, _ = ndimage.label(np.abs(a - bg).max(axis=2) < 16)
    edge = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))) - {0}
    mask = ~np.isin(lab, list(edge)); lab, n = ndimage.label(mask)
    mask = lab == 1 + int(np.argmax(ndimage.sum(mask, lab, range(1, n + 1))))
    feet = np.where(mask.any(axis=1))[0].max()
    for y in range(feet - 14, feet + 1):          # thin all-black slivers either side of the shoes are shadow
        row = mask[y] & (a[y].max(axis=1) < 26); run, k = ndimage.label(row)
        body = np.where(mask[y] & (a[y].max(axis=1) >= 40))[0]
        if len(body):
            row[max(0, body.min() - 6):body.max() + 7] = False; mask[y] &= ~row
    out = np.dstack([a.astype(np.uint8), (mask * 255).astype(np.uint8)])
    Image.fromarray(out).save(PACK / 'references' / f'{kind}.png')

def main():
    rows = []
    for kind, (base, clip, noun, look, hands) in PEOPLE.items():
        still(kind, clip)
        for off, state, motion, action in STATES:
            if (state in PRISONER) if kind == 'prisoner' else (state != 'run'): pass
            else: continue
            fields = {
                'subject_definitions': f'<Subject 1> is the ONE {noun} in <Picture 1>, an unarmed member of the public. <Picture 2> is a calibration swatch only; never render its object.',
                'summary': f'[reference generation] Solo full-body game animation: {state}.',
                'retention_analysis': f'<Picture 1>: fully preserved appearance: {look}, exact reference proportions, outline weight and crisp pixel-art shading with hard-stepped tones. <Picture 2>: not preserved.',
                'detailed_description': f'{action} {hands} No medical case, bag strap, backpack, baton, weapon, uniform or cap badge ever appears. Maintain original three-quarter screen-right view. Fixed orthographic camera, consistent scale, generous margins around all poses, flat solid dark blue-gray background, the same in every frame, never black. No other characters, letters, floor shadows, shout lines, motion arcs, effects or camera movement. Exactly two arms and two legs.',
                'overall_soundscape': 'Silent.', 'non_diegetic_music': 'N/A'}
            row = dict(id=f'{base + off}-civ-{kind}-{state}', state=state, kind='civ_' + kind, seconds=SECONDS.get(state, 3), fps=24, subject_reference=kind + '.png',
                       item_reference='proxy-grip.png', motion_reference=None, prompt='\n\n'.join(h + ':\n' + fields[h] for h in q.HEADINGS))
            if motion:
                shutil.copy2(MOTIONS / (motion + '.mp4'), PACK / 'references')
                row = am.with_motion(row, {'file': motion + '.mp4', 'clip': motion.split('--')[1], 'seconds': SECONDS.get(state, 3)})
                row['prompt'] = row['prompt'].replace('This character keeps its own original held items in its own original hands throughout.', 'The items the other character carries are NOT copied: ' + hands)
            if base + off in PILOTS: row['seconds'] = 5
            rows.append(row)
    design = [r for r in json.loads((PACK / 'animation-queue-manifest.json').read_text(encoding='utf-8')) if '-design-' in r['id']]
    (PACK / 'animation-queue-manifest.json').write_text(json.dumps(design + rows, indent=2), encoding='utf-8')
    print(len(rows), 'rows')

main()

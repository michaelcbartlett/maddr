"""Cut the finished scenery renders out of their flat backdrop and install them, with MoGe normals, as
godot/art/scenery/<name>.png and <name>_n.png at the widths in levels/scenery_prop.gd.

  python tools/scenery/import_scenery.py --placeholder     # flat blocks for layout work, only where art is missing
  python tools/scenery/import_scenery.py                   # every finished render (normals when collected)
MoGe normals come from .local/scenery-moge (queue_h3_moge.py --pack export/comfyui/scenery --stride 12)."""
import argparse, json, re, subprocess
from pathlib import Path
from PIL import Image, ImageDraw
ROOT = Path(__file__).resolve().parents[2]; OUT = ROOT / 'godot/art/scenery'
BATCH = ROOT / '.local/comfy-civilians/output/video/mad-villain-sprite/batch'
WIDTHS = dict(re.findall(r'"(\w+)": \{"width": (\d+)', (ROOT / 'godot/levels/scenery_prop.gd').read_text(encoding='utf-8')))
FRAME = 12
def hull(mask, top=0):
    """Fill the convex outline below row `top`: near-black furniture blends into the dark backdrop."""
    import cv2, numpy as np
    low = mask.copy(); low[:top] = False
    ys, xs = np.where(low); out = np.zeros(mask.shape, np.uint8)
    cv2.fillConvexPoly(out, cv2.convexHull(np.column_stack([xs, ys]).astype(np.int32)), 1)
    return mask | (out > 0)

def clip_glow(mask):
    mask = mask.copy(); mask[165:515, :326] = False; mask[165:515, 442:] = False   # the haze either side of the glass tube
    return mask

# name -> callable(rgb array, mask) for a render that needs help
MASK_FIX = {'lockers': lambda a, m: hull(m), 'server_rack': lambda a, m: hull(m), 'holo_table': lambda a, m: hull(m, 345),
            'data_core': lambda a, m: clip_glow(m), 'spy_console': lambda a, m: hull(m), 'gadget_case': lambda a, m: hull(m)}

def cut(frame):
    import numpy as np
    from scipy import ndimage
    a = np.asarray(frame.convert('RGB')).astype(int)
    bg = np.median(np.concatenate([a[:14].reshape(-1, 3), a[-14:].reshape(-1, 3), a[:, :10].reshape(-1, 3), a[:, -10:].reshape(-1, 3)]), axis=0)
    lab, _ = ndimage.label(np.abs(a - bg).max(axis=2) < 15)
    edge = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))) - {0}
    mask = ~np.isin(lab, list(edge))
    sizes = ndimage.sum(mask, *(lambda l: (l[0], range(1, l[1] + 1)))(ndimage.label(mask))); lab, n = ndimage.label(mask)
    mask = np.isin(lab, [i + 1 for i in range(n) if sizes[i] > 0.02 * sizes.max()])
    # Enclosed gaps in the exact backdrop colour (between legs, under rotors) are see-through too.
    hole, m = ndimage.label(mask & (np.abs(a - bg).max(axis=2) < 7))
    for i, area in enumerate(ndimage.sum(mask, hole, range(1, m + 1))):
        if area > 260: mask &= hole != i + 1
    return mask

def main():
    p = argparse.ArgumentParser(); p.add_argument('--placeholder', action='store_true'); p.add_argument('names', nargs='*'); args = p.parse_args()
    OUT.mkdir(parents=True, exist_ok=True)
    rows = json.loads((ROOT / 'export/comfyui/scenery/animation-queue-manifest.json').read_text(encoding='utf-8'))
    index_path = ROOT / '.local/scenery-moge/normal-frame-index.json'
    index = {c['id']: c for c in json.loads(index_path.read_text())['clips']} if index_path.exists() else {}
    for row in rows:
        name = row['kind']; width = int(WIDTHS[name]); path = OUT / (name + '.png')
        if args.names and name not in args.names: continue
        if args.placeholder:
            if path.exists(): continue
            tall = {'tree': 1.2, 'water_tower': 1.6, 'data_core': 1.8, 'server_rack': 1.1, 'stairwell': .9, 'market_stall': .9}.get(name, .5)
            im = Image.new('RGBA', (width, round(width * tall)), (120, 120, 140, 255)); ImageDraw.Draw(im).rectangle((0, 0, im.width - 1, im.height - 1), outline=(20, 20, 20, 255), width=3)
            im.save(path); continue
        import numpy as np, imageio_ffmpeg
        clips = sorted((BATCH / row['id']).glob('*.mp4'))
        if not clips: print('NOT READY', name); continue
        raw = subprocess.run([imageio_ffmpeg.get_ffmpeg_exe(), '-v', 'error', '-i', str(clips[-1]), '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-'], capture_output=True).stdout
        rgb = np.frombuffer(raw, np.uint8).reshape(-1, 768, 768, 3)[FRAME]
        mask = cut(Image.fromarray(rgb))
        if name in MASK_FIX: mask = MASK_FIX[name](rgb.astype(int), mask)
        ys, xs = np.where(mask); box = (int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1)
        size = (width, round((box[3] - box[1]) * width / (box[2] - box[0])))
        def fit(array, resample):   # weight colour by coverage so the backdrop never bleeds into the outline
            cover = Image.fromarray((mask * 255).astype(np.uint8)).crop(box).resize(size, Image.BOX)
            weight = np.maximum(np.asarray(cover).astype(float) / 255.0, 1e-3)[..., None]
            chans = [Image.fromarray((array[..., k] * mask).astype(np.float32)).crop(box).resize(size, resample) for k in range(3)]
            return np.clip(np.dstack([np.asarray(c) for c in chans]) / weight, 0, 255), np.asarray(cover) >= 128
        color, solid = fit(rgb.astype(float), Image.BOX)
        Image.fromarray(np.dstack([color, solid * 255]).astype(np.uint8), 'RGBA').save(path)
        frames = {f['frame']: f['normal'] for f in index.get(row['id'], {}).get('frames', [])}
        done = FRAME in frames and Path(frames[FRAME]).exists()
        if done:
            normal, _ = fit(np.asarray(Image.open(frames[FRAME]).convert('RGB')).astype(float), Image.BOX)
            v = normal / 127.5 - 1.0; v /= np.maximum(np.linalg.norm(v, axis=2, keepdims=True), 1e-3)
            Image.fromarray(np.dstack([(v + 1) * 127.5, solid * 255]).astype(np.uint8), 'RGBA').save(OUT / (name + '_n.png'))
        print(name, size, 'normals' if done else 'NO NORMALS')
if __name__ == '__main__': main()

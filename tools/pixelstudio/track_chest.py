"""Track the chest through an imported enemy clip and write a per-frame `chest` anchor.

The laser-death hole (godot/enemies/beam_hole.gdshader) is drawn on this anchor, so it has to follow the
torso as the body twists and falls. Importers only write a fixed chest guess; this replaces it.

    python track_chest.py godot/art/enemies/cop/cop_death_laser.json --impact 10
    python track_chest.py clip.json --start 52,58 --preview chest.png --out tracked.json

The start point is the chest at the impact frame, in frame pixels. Without --start it is the middle of
the opaque pixels, 45% of the way down (the runtime's own fallback). Tracking matches a small patch
frame to frame in both directions from the impact frame. Adds metadata `chest_tracked` and `impact_frame`.
"""
import argparse
import json
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

PATCH = 6      # patch half-size, frame pixels
SEARCH = 9     # largest move between neighbouring frames


def frames_of(clip, art):
    w, h = clip['frame_width'], clip['frame_height']
    data = np.asarray(art.convert('RGBA'), dtype=np.float32) / 255.0
    return [data[:h, i * w:(i + 1) * w] for i in range(clip['frame_count'])]


def default_start(frame):
    ys, xs = np.nonzero(frame[..., 3] > 0.5)
    if xs.size == 0:
        raise SystemExit('impact frame is empty')
    x0, x1, y0, y1 = xs.min(), xs.max() + 1, ys.min(), ys.max() + 1
    return np.array([x0 + (x1 - x0) * 0.5, y0 + (y1 - y0) * 0.45])


def padded(frame, r):
    return np.pad(frame, ((r, r), (r, r), (0, 0)))


def patch(frame_p, point, r):
    x, y = int(round(point[0])) + r, int(round(point[1])) + r
    return frame_p[y - PATCH:y + PATCH + 1, x - PATCH:x + PATCH + 1]


def axis_frame(frame, prev_u):
    """Body centroid, head-ward main axis (kept continuous with prev_u), its normal and extent."""
    ys, xs = np.nonzero(frame[..., 3] > 0.5)
    pts = np.stack([xs, ys], 1).astype(np.float64) + 0.5
    c = pts.mean(0)
    vals, vecs = np.linalg.eigh(np.cov((pts - c).T))
    u = vecs[:, np.argmax(vals)]
    if u @ prev_u < 0:
        u = -u
    s = (pts - c) @ u
    return c, u, np.array([-u[1], u[0]]), s.min(), s.max()


def step(prev_p, cur_p, guess, r, prev_point, search):
    """Refine `guess` in `cur` against the patch around `prev_point` in `prev`. Premultiplied colour + alpha SSD."""
    ref = patch(prev_p, prev_point, r)
    ref = np.concatenate([ref[..., :3] * ref[..., 3:], ref[..., 3:] * 2.0], axis=2)
    best, best_cost = guess, None
    for dy in range(-search, search + 1):
        for dx in range(-search, search + 1):
            cand = guess + (dx, dy)
            cx, cy = int(round(cand[0])) + r, int(round(cand[1])) + r
            if cur_p[cy, cx, 3] < 0.5:
                continue  # the chest is always on the body
            c = patch(cur_p, cand, r)
            c = np.concatenate([c[..., :3] * c[..., 3:], c[..., 3:] * 2.0], axis=2)
            cost = float(((c - ref) ** 2).sum()) + 0.15 * (dx * dx + dy * dy)
            if best_cost is None or cost < best_cost:
                best, best_cost = cand, cost
    return best


def track(frames, impact, start):
    """Predict the chest from the body's main axis (no drift through fast falls), then refine by patch match."""
    r = PATCH + SEARCH + 1
    pads = [padded(f, r) for f in frames]
    up = np.array([0.0, -1.0])
    c0, u0, v0, lo0, hi0 = axis_frame(frames[impact], up)
    rel = start - c0
    along = (rel @ u0 - lo0) / max(hi0 - lo0, 1.0)
    across = (rel @ v0) / max(hi0 - lo0, 1.0)
    points = [None] * len(frames)
    points[impact] = start.astype(np.float64)
    for order in (range(impact + 1, len(frames)), range(impact - 1, -1, -1)):
        u_prev, last = u0, impact
        for i in order:
            c, u, v, lo, hi = axis_frame(frames[i], u_prev)
            guess = c + u * (lo + along * (hi - lo)) + v * across * (hi - lo)
            points[i] = step(pads[last], pads[i], np.round(guess), r, points[last], 3)
            u_prev, last = u, i
    return points


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument('clip', type=Path, help='edited clip JSON; its PNG sits beside it')
    p.add_argument('--impact', type=int, default=0, help='frame where the beam hits')
    p.add_argument('--start', help='chest at the impact frame, "x,y" in frame pixels')
    p.add_argument('--out', type=Path, help='write here instead of over the clip JSON')
    p.add_argument('--preview', type=Path, help='save the strip with the tracked chest marked')
    a = p.parse_args()

    clip = json.loads(a.clip.read_text(encoding='utf-8'))
    art = Image.open(a.clip.with_suffix('.png'))
    frames = frames_of(clip, art)
    if not 0 <= a.impact < len(frames):
        raise SystemExit(f'--impact must be 0..{len(frames) - 1}')
    start = np.array([float(v) for v in a.start.split(',')]) if a.start else default_start(frames[a.impact])
    points = track(frames, a.impact, start)

    ox, oy = clip['origin']
    density = float(clip.get('density', 1))
    for anchors, pt in zip(clip['anchors'], points):
        anchors['chest'] = [round((pt[0] - ox) / density, 2), round((pt[1] - oy) / density, 2)]
    clip['chest_tracked'] = True
    clip['impact_frame'] = a.impact
    out = a.out or a.clip
    out.write_text(json.dumps(clip, indent=2) + '\n', encoding='utf-8')
    print(f'Tracked chest over {len(points)} frames from impact frame {a.impact}; wrote {out}')

    if a.preview:
        sheet = art.convert('RGBA').copy()
        bg = Image.new('RGBA', sheet.size, (40, 44, 58, 255))
        bg.alpha_composite(sheet)
        draw = ImageDraw.Draw(bg)
        for i, pt in enumerate(points):
            x, y = pt[0] + i * clip['frame_width'], pt[1]
            colour = (255, 80, 20, 255) if i >= a.impact else (120, 120, 120, 255)
            draw.ellipse([x - 3, y - 3, x + 3, y + 3], outline=colour)
        bg.resize((bg.width * 2, bg.height * 2), Image.NEAREST).save(a.preview)
        print(f'Preview: {a.preview}')


if __name__ == '__main__':
    main()

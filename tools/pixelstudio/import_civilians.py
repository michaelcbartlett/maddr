"""Install the civilians (clips 911-979) and the prison inmate (991-993) from their exact-frame MoGe normals.

  queue_h3_moge.py --pack export/comfyui/civilians --batch .local/comfy-civilians/output/video/mad-villain-sprite/batch
                   --state-dir .local/civilians-moge --allow-partial --submit   (then --collect --wait)
  import_civilians.py [suit tourist granny jogger prisoner]
"""
import sys
import cv2
import numpy as np
import import_ready_roster as ready
import import_launch_deaths as launch
import import_h3_enemies as core
from import_illustrated_officers import loop, action, still

# The medic whose knockback these copy carries a red case that leaks into frames 14-28 and 75-92: skip them.
RECOIL = [8, 10, 12, 13, 30, 34, 38, 42, 46]
LAND = [70, 71, 72, 73, 74] + list(range(94, 118, 2))
# The plain death clips are unusable (918 and 958 turn into the medic, 938 and 978 fall out of the frame), so
# everyone dies with their knockback clip.
FALL = [8, 10, 12, 13, 30, 34, 38, 42, 47, 53, 60, 66, 69, 71, 73, 74] + list(range(94, 121, 3))

HEIGHTS = {'suit': (911, 82), 'tourist': (931, 84), 'granny': (951, 72), 'jogger': (971, 86), 'prisoner': (991, 86)}

plain_silhouette = ready.silhouette
def silhouette(frame, pockets=False):
    """Drop the thin near-black floor shadow: dark runs at the foot of a column with nothing of the body on top."""
    rgb = np.asarray(frame).astype(int); mask = plain_silhouette(frame, pockets).copy()
    back = np.median(np.concatenate([rgb[:12, :12].reshape(-1, 3), rgb[:12, -12:].reshape(-1, 3)]), axis=0)
    away = np.abs(rgb - back).max(axis=2)
    ys = np.where(mask.any(axis=1))[0]; low = int(ys.max()) - int((ys.max() - ys.min()) * 0.4)
    # Backdrop shut in between the legs by the shadow below them.
    count, labels, stats, _ = cv2.connectedComponentsWithStats((mask & (away <= 7)).astype(np.uint8), 4)
    for i in range(1, count):
        if stats[i, cv2.CC_STAT_AREA] >= 120 and stats[i, cv2.CC_STAT_TOP] + stats[i, cv2.CC_STAT_HEIGHT] > low: mask[labels == i] = False
    dark = (rgb.max(axis=2) < 40) | (away <= 16)
    for x in np.where(mask.any(axis=0))[0]:
        y = int(np.where(mask[:, x])[0].max()); top = y
        while top >= 0 and mask[top, x] and dark[top, x]: top -= 1
        if y - top <= 22 and (top < 0 or not mask[top, x]): mask[top + 1:y + 1, x] = False
    thick = cv2.morphologyEx(mask.astype(np.uint8), cv2.MORPH_OPEN, np.ones((9, 1), np.uint8)) > 0
    floor = int(ys.max()) - 26; mask[floor:] &= thick[floor:]   # what is left of the shadow is only a few pixels tall
    count, labels, stats, _ = cv2.connectedComponentsWithStats(mask.astype(np.uint8), 8)
    return labels == max(range(1, count), key=lambda i: stats[i, cv2.CC_STAT_AREA])
ready.silhouette = silhouette

def spec(kind):
    base, height = HEIGHTS[kind]
    if kind == 'prisoner': clips = {'idle': loop(991), 'walk': loop(992), 'run': loop(993)}
    else:
        clips = {'idle': loop(base), 'walk': loop(base + 1), 'flee': loop(base + 2), 'hurt': action(base + 3), 'stunned': loop(base + 4),
                 'frozen': still(base, 40), 'sick': loop(base + 5), 'burning': loop(base + 6), 'death': (str(base + 8), FALL, 14, False, 500)}
    return {'height': height, 'source_height': 500, 'auto_scale': True, 'pockets': True, 'notes': {}, 'indexes': ['civilians-moge'], 'clips': clips}

if __name__ == '__main__':
    kinds = sys.argv[1:] or list(HEIGHTS)
    for kind in kinds:
        ready.SPECS['civ_' + kind] = spec(kind)
        core.CELL = (240, 164); core.ORIGIN = (120, 150); core.WIDE = ((320, 220), (160, 198))
        ready.build('civ_' + kind)
        if kind != 'prisoner':
            number = HEIGHTS[kind][0] + 8
            launch.KINDS[number] = ('civ_' + kind, HEIGHTS[kind][1]); launch.RECOIL[number] = RECOIL; launch.LAND[number] = LAND
    launch.install(launch.ROOT / '.local/civilians-moge')

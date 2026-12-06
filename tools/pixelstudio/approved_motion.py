"""Reuse an approved animation as the motion reference for other characters.

Once one character's clip for a state (attack, heal, death-melt, ...) is approved,
every other character's clip for that state should copy its motion and timing, so
the roster matches and only the character differs.

  approve <clip-id> [--state S] [--video FILE]
      Copy the clip's newest ComfyUI render (or FILE) into the shared library
      export/comfyui/approved-motion/ and record it in approved-motion.json.
  apply <pack> [--shots 720,741] [--write]
      For each manifest row whose state has an approved clip (any clip other
      than that row itself), set it as <Video 1>, match its length and add motion-only
      wording to the prompt. Dry run unless --write. Queue afterwards with
      queue_h3_animations.py as usual.
  list
      Show approved motions.

Caution: a source with a very distinctive look can override the target's reference
(a medic burning source turned the captain into the medic). Check the first retargeted
render of each state before reusing it widely.

Standard library only (plus the imageio-ffmpeg binary, when present, to read
clip lengths).
"""
import argparse
import hashlib
import json
import re
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
LIBRARY = ROOT / 'export/comfyui/approved-motion'
REGISTRY = LIBRARY / 'approved-motion.json'
BATCH = Path.home() / 'AppData/Local/Comfy-Desktop/ComfyUI-Shared/output/video/mad-villain-sprite/batch'
sys.path.insert(0, str(Path(__file__).parent))
import queue_h3_animations as q  # noqa: E402

SUBJECT_LINE = ('<Video 1> is an approved animation of a DIFFERENT character. Copy only its body motion, '
                'timing, pose sequence, root position and scale. Never copy its appearance: face, hair, '
                'body shape, clothing, colors or held items all come from <Picture 1>.')
RETENTION_LINE = '<Video 1>: partially preserved - motion, timing and framing only; appearance not preserved.'
MOTION_LEAD = ('Follow <Video 1> beat for beat: same poses at the same moments, same start and end pose, '
               'same amount of movement. This character keeps its own original held items in its own '
               'original hands throughout.')


def load_registry():
    return json.loads(REGISTRY.read_text()) if REGISTRY.exists() else {}


def save_registry(reg):
    LIBRARY.mkdir(parents=True, exist_ok=True)
    REGISTRY.write_text(json.dumps(reg, indent=2) + '\n')


def shown(path):
    try:
        return Path(path).resolve().relative_to(ROOT)
    except ValueError:
        return path


def video_seconds(path):
    try:
        import imageio_ffmpeg
        exe = imageio_ffmpeg.get_ffmpeg_exe()
    except Exception:
        return None
    out = subprocess.run([exe, '-i', str(path)], capture_output=True, text=True).stderr
    m = re.search(r'Duration: (\d+):(\d+):([\d.]+)', out)
    return round(int(m[1]) * 3600 + int(m[2]) * 60 + float(m[3]), 2) if m else None


def find_row(clip_id):
    for manifest in (ROOT / 'export/comfyui').rglob('animation-queue-manifest.json'):
        try:
            rows = json.loads(manifest.read_text())
        except Exception:
            continue
        for row in rows if isinstance(rows, list) else []:
            if row.get('id') == clip_id:
                return row
    return None


def backdrop(path):
    """Median colour of the first frame's corners, or None when ffmpeg is unavailable."""
    try:
        import imageio_ffmpeg
        raw = subprocess.run([imageio_ffmpeg.get_ffmpeg_exe(), '-v', 'error', '-i', str(path), '-frames:v', '1',
                              '-vf', 'scale=64:64', '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-'], capture_output=True).stdout
    except Exception:
        return None
    if len(raw) < 64 * 64 * 3:
        return None
    px = lambda x, y: raw[(y * 64 + x) * 3:(y * 64 + x) * 3 + 3]
    corners = [px(x, y) for x in (1, 62) for y in (1, 62)]
    return tuple(sorted(c[i] for c in corners)[1] for i in range(3))


def approve(args):
    row = find_row(args.clip) or {}
    state = args.state or row.get('state')
    if not state:
        raise SystemExit(f'No state known for {args.clip}; pass --state')
    if args.video:
        video = Path(args.video)
    else:
        renders = sorted((BATCH / args.clip).glob('*.mp4'), key=lambda p: p.stat().st_mtime)
        if not renders:
            raise SystemExit(f'No render found in {BATCH / args.clip}')
        video = renders[-1]
    # The source's backdrop carries over into retargeted clips, and the importer can only key the
    # standard dark blue-gray. A near-black source (e.g. 247-female-cop-burning) gave black backdrops.
    bg = backdrop(video)
    if bg and not args.force and not (bg[2] >= bg[1] + 3 and bg[2] >= 28):
        raise SystemExit(f'{args.clip}: backdrop {bg} is not the standard dark blue-gray; its background would '
                         'carry over and break the importer key. Pick another clip, or --force after checking.')
    LIBRARY.mkdir(parents=True, exist_ok=True)
    dest = LIBRARY / f'{state}--{args.clip}.mp4'
    shutil.copy2(video, dest)
    reg = load_registry()
    reg[state] = {'clip': args.clip, 'kind': row.get('kind'), 'file': dest.name, 'source_video': str(video),
                  'seconds': video_seconds(dest) or row.get('seconds'),
                  'sha256': hashlib.sha256(dest.read_bytes()).hexdigest()}
    save_registry(reg)
    print(f'APPROVED {state}: {args.clip} -> {shown(dest)} ({reg[state]["seconds"]}s)')


def with_motion(row, entry):
    """Return the row with the approved clip as <Video 1>; prompt text is rebuilt, never stacked."""
    fields = q.prompt_fields(row['prompt'])
    strip = lambda text, line: '\n'.join(l for l in text.splitlines() if '<Video' not in l).strip()
    fields['subject_definitions'] = strip(fields['subject_definitions'], SUBJECT_LINE) + '\n' + SUBJECT_LINE
    fields['retention_analysis'] = strip(fields['retention_analysis'], RETENTION_LINE) + '\n' + RETENTION_LINE
    desc = fields['detailed_description']
    if desc.startswith('Follow <Video 1>'):
        desc = desc.split('\n\n', 1)[1] if '\n\n' in desc else ''
    fields['detailed_description'] = MOTION_LEAD + '\n\n' + desc
    out = dict(row)
    out['prompt'] = '\n\n'.join(h + ':\n' + fields[h] for h in q.HEADINGS)
    out['motion_reference'] = entry['file']
    out['motion_source'] = entry['clip']
    if entry.get('seconds'):
        out['seconds'] = min(5, float(entry['seconds']))
    return out


def apply(args):
    pack = Path(args.pack)
    manifest = pack / 'animation-queue-manifest.json'
    rows = json.loads(manifest.read_text())
    reg = load_registry()
    wanted = {s.strip() for s in args.shots.split(',')} if args.shots else None
    changed = 0
    for i, row in enumerate(rows):
        if wanted and row['id'] not in wanted and row['id'].split('-')[0] not in wanted:
            continue
        entry = reg.get(row.get('state'))
        # Only the source clip itself is skipped: an older approved take of the same kind
        # (e.g. the previous captain art) is a valid motion source for its redraw.
        if not entry or entry['clip'] == row['id']:
            continue
        new = with_motion(row, entry)
        print(f'{row["id"]}: motion from {entry["clip"]} ({new["seconds"]}s)')
        rows[i] = new
        changed += 1
        if args.write:
            (pack / 'references').mkdir(exist_ok=True)
            shutil.copy2(LIBRARY / entry['file'], pack / 'references' / entry['file'])
    if not changed:
        print('No rows have an approved motion from another character.')
    elif args.write:
        backup = manifest.with_suffix('.before-motion.json')
        if not backup.exists():
            shutil.copy2(manifest, backup)
        manifest.write_text(json.dumps(rows, indent=2))
        print(f'Updated {changed} rows in {shown(manifest)}; queue them with queue_h3_animations.py.')
    else:
        print(f'DRY RUN: {changed} rows would change. Add --write to update the manifest.')


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = p.add_subparsers(dest='cmd', required=True)
    a = sub.add_parser('approve'); a.add_argument('clip'); a.add_argument('--state'); a.add_argument('--video'); a.add_argument('--force', action='store_true')
    b = sub.add_parser('apply'); b.add_argument('pack'); b.add_argument('--shots'); b.add_argument('--write', action='store_true')
    sub.add_parser('list')
    args = p.parse_args()
    if args.cmd == 'approve':
        approve(args)
    elif args.cmd == 'apply':
        apply(args)
    else:
        for state, e in sorted(load_registry().items()):
            print(f'{state:16s} {e["clip"]}  {e["seconds"]}s')


if __name__ == '__main__':
    main()

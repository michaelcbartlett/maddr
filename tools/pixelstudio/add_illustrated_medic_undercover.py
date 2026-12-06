"""Add the illustrated male paramedic (801-818) and undercover cop (821-841) to the illustrated-officers pack.

Every row copies the motion of an already-rendered clip (the take installed in the game when there is one),
so the new characters animate like the rest of the roster:
  male medic  <- the illustrated female medic's clip for the same state (burning too: the cop's
                 burning video hands over its baton, so each burning copies a source holding the right item)
  undercover  <- the illustrated base cop's clip for shared states; his own older renders (385-391) for the
                 moves only he has (aim, three-shot, backpedal, flee, cornered, roundhouse kick)
A source whose backdrop is not the standard dark blue-gray (most 38x undercover renders are near-black) is not
used as a video; that row renders from its prompt alone.
The motion videos are copied into the pack's references/ as '<state>--<source clip>.mp4'. The shared
approved-motion registry is not touched. Rows are replaced if they already exist, so this can be re-run.

  python tools/pixelstudio/add_illustrated_medic_undercover.py          # dry run
  python tools/pixelstudio/add_illustrated_medic_undercover.py --write
Then queue with queue_h3_animations.py --pack export/comfyui/illustrated-officers --state-dir .local/illustrated-officers.
"""
import argparse
import glob
import json
import shutil
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import approved_motion as am  # noqa: E402
import queue_h3_animations as q  # noqa: E402

ROOT = am.ROOT
PACK = ROOT / 'export/comfyui/illustrated-officers'
GAME = ROOT / 'godot/art/enemies'

MEDIC_LOOK = ('red-and-cream baseball cap with a red cross and navy back panel, short messy brown hair, light stubble, '
              'bandaged cheek, stethoscope around the neck, cream short-sleeved shirt with red trim and name tag, '
              'red backpack straps, dark fingerless gloves, brown belt with pouches, red cargo trousers with white '
              'reflective stripes, brown boots, a red medical backpack with white crosses and ONE handheld red medical '
              'case with a white cross')
MEDIC_SUBJECT = ('<Subject 1> is the single MALE paramedic in <Picture 1>. <Picture 2> is a calibration swatch only.\n'
                 'He is a man with short messy brown hair and stubble; long or tied-back hair and a female face never appear.')
UC_LOOK = ('backwards dark purple baseball cap, curly brown hair, white coiled earpiece, bandaged cheek, stubble, '
           'gold bead chain with a gold police-badge pendant, oversized navy jersey number 23 with red-and-cream '
           'sleeve stripes and hem, wristwatch, black track pants with white side stripes, chunky white sneakers with '
           'red and purple panels, and ONE compact dark semi-automatic pistol held low in the foreground hand')
UC_SUBJECT = ('<Subject 1> is the ONE undercover officer in <Picture 1>, exactly as drawn: a heavyset man in a '
              'number-23 sports jersey and backwards cap. <Picture 2> is a calibration swatch only.\n'
              'He never wears a police uniform, peaked cap or duty belt and never holds a baton; his only held item is the pistol.')
STYLE = 'exact reference proportions, outline weight and crisp pixel-art shading with hard-stepped tones'

# (new id, state, source clip). States match the game's animation names.
MEDIC = [(801, 'idle', '723-illustrated-medic-idle'), (802, 'walk', '724-illustrated-medic-walk'),
         (803, 'run', '725-illustrated-medic-run'), (804, 'backpedal', '726-illustrated-medic-backpedal'),
         (805, 'flee', '727-illustrated-medic-flee'), (806, 'heal', '728-illustrated-medic-heal'),
         (807, 'hurt', '730-illustrated-medic-hurt'), (808, 'stagger', '731-illustrated-medic-stagger'),
         (809, 'stunned', '732-illustrated-medic-stunned'), (810, 'frozen', '733-illustrated-medic-frozen'),
         (811, 'sick', '734-illustrated-medic-sick'), (812, 'hypnotized', '735-illustrated-medic-hypnotized'),
         (813, 'burning', '737-illustrated-medic-burning'), (814, 'death', '738-illustrated-medic-death'),
         (815, 'death-poison', '740-illustrated-medic-death-poison'), (816, 'death-melt', '741-illustrated-medic-death-melt'),
         (817, 'death-burnt', '742-illustrated-medic-death-burnt'), (818, 'death-launch', '743-illustrated-medic-death-launch')]
UNDERCOVER = [(821, 'idle', '701-illustrated-cop-idle'), (822, 'walk', '702-illustrated-cop-walk'),
              (823, 'run', '703-illustrated-cop-run'), (824, 'aim', '385-undercover-aim'),
              (825, 'three-shot', '386-undercover-three-shot'), (826, 'backpedal', '387-undercover-backpedal'),
              (827, 'flee', '388-undercover-flee'), (828, 'cornered', '389-undercover-cornered'),
              (829, 'roundhouse', '391-undercover-roundhouse'), (830, 'hurt', '709-illustrated-cop-hurt'),
              (831, 'stagger', '710-illustrated-cop-stagger'), (832, 'stunned', '711-illustrated-cop-stunned'),
              (833, 'frozen', '712-illustrated-cop-frozen'), (834, 'sick', '713-illustrated-cop-sick'),
              (835, 'hypnotized', '714-illustrated-cop-hypnotized'), (836, 'burning', '399-undercover-burning'),
              (837, 'death', '402-undercover-death-front'), (838, 'death-poison', '403-undercover-death-poison'),
              (839, 'death-melt', '425-undercover-death-melt'), (840, 'death-burnt', '721-illustrated-cop-death-burnt'),
              (841, 'death-launch', '722-illustrated-cop-death-launch')]


# Sources on a near-black (not pure black) backdrop that the importer already keyed for those characters
# (737 female medic; 399/402/403/425 old undercover). The reference video passes on its held item whatever the
# prompt says: the base cop's burning and deaths put his baton in the undercover cop's hand.
DARK_OK = {813, 836, 837, 838, 839}
BACKDROP = 'The background is the same flat solid dark blue-gray in every frame, never black.'


def installed_takes():
    """source clip id -> the render the game currently uses (newest wins if a clip feeds several sheets)."""
    out = {}
    for f in GAME.glob('*/*.json'):
        try:
            d = json.loads(f.read_text())
        except Exception:
            continue
        if isinstance(d, dict) and d.get('source_clip') and d.get('source_video') and Path(d['source_video']).exists():
            prev = out.get(d['source_clip'])
            if prev is None or Path(d['source_video']).stat().st_mtime > Path(prev).stat().st_mtime:
                out[d['source_clip']] = d['source_video']
    return out


def source_video(clip, installed):
    if clip in installed: return Path(installed[clip])
    renders = sorted(glob.glob(str(am.BATCH / clip / '*.mp4')), key=lambda p: Path(p).stat().st_mtime)
    if not renders: raise SystemExit('No render for motion source ' + clip)
    return Path(renders[-1])


def retarget(base, ident, kind, subject, look, picture, state):
    fields = q.prompt_fields(base['prompt'])
    fields['subject_definitions'] = subject
    # The base row may itself have been retargeted: drop its <Video 1> wording (with_motion re-adds it when used).
    lines = [l for l in fields['retention_analysis'].splitlines() if not l.startswith('<Picture 1>') and '<Video' not in l]
    desc = fields['detailed_description']
    if desc.startswith('Follow <Video 1>'): desc = desc.split('\n\n', 1)[1] if '\n\n' in desc else ''
    fields['detailed_description'] = (desc.replace(BACKDROP, '').strip() + '\n' + BACKDROP).strip()
    fields['retention_analysis'] = '\n'.join(['<Picture 1>: fully preserved appearance: ' + look + ', ' + STYLE + '.'] + lines)
    fields['summary'] = '[reference generation] Solo full-body game animation: %s.' % state
    row = dict(base)
    row.update(id=ident, state=state, kind=kind, subject_reference=picture, prompt='\n\n'.join(h + ':\n' + fields[h] for h in q.HEADINGS))
    row.pop('motion_source', None); row['motion_reference'] = None
    return row


def build(write):
    rows = json.loads((PACK / 'animation-queue-manifest.json').read_text())
    by_id = {r['id']: r for r in rows}
    installed = installed_takes(); new = []
    for kind, plan, subject, look, picture, label in (
            ('medic_male', MEDIC, MEDIC_SUBJECT, MEDIC_LOOK, 'medic-male.png', 'illustrated-medic-male'),
            ('undercover', UNDERCOVER, UC_SUBJECT, UC_LOOK, 'undercover.png', 'illustrated-undercover')):
        for number, state, clip in plan:
            base = by_id.get(clip) or am.find_row(clip)
            if not base: raise SystemExit('No manifest row for ' + clip)
            video = source_video(clip, installed)
            ident = '%d-%s-%s' % (number, label, state)
            row = retarget(base, ident, kind, subject, look, picture, state)
            bg = am.backdrop(video)
            if bg and number not in DARK_OK and not (bg[2] >= bg[1] + 3 and bg[2] >= 28):
                # A near-black source backdrop carries into the render and breaks the importer's key
                # (see approved_motion.approve), so these render from the prompt alone.
                new.append(row)
                print('%s: prompt only (%s backdrop %s is not the standard dark blue-gray)' % (ident, clip, bg))
                continue
            entry = {'file': '%s--%s.mp4' % (state, clip), 'clip': clip, 'seconds': am.video_seconds(video) or base.get('seconds')}
            row = am.with_motion(row, entry)
            new.append(row)
            print('%s <- %s (%s, %ss)' % (ident, clip, video.name, row['seconds']))
            if write: shutil.copy2(video, PACK / 'references' / entry['file'])
    for p in ('medic-male.png', 'undercover.png'):
        if not (PACK / 'references' / p).exists(): raise SystemExit('Missing reference ' + p)
    ids = {r['id'] for r in new}
    rows = [r for r in rows if r['id'] not in ids] + new
    if write:
        (PACK / 'animation-queue-manifest.json').write_text(json.dumps(rows, indent=2))
        print('Wrote %d rows to %s' % (len(new), PACK / 'animation-queue-manifest.json'))
    else:
        print('DRY RUN: %d rows. Add --write.' % len(new))


if __name__ == '__main__':
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument('--write', action='store_true')
    build(p.parse_args().write)

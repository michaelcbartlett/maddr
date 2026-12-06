"""Install the redrawn male base cop, female paramedic and police captain (clips 701-767), plus the male
paramedic (801-818) and undercover cop (821-841).

Uses only exact-frame MoGe normals from .local/illustrated-officers-moge; never estimates
normals. Run after queue_h3_moge.py has collected every selected frame:

  python tools/pixelstudio/import_illustrated_officers.py            # all three
  python tools/pixelstudio/import_illustrated_officers.py cop        # one kind

The previous art for each kind is backed up by import_ready_roster.build() before replacement.
Launch deaths (722, 743, 767) are installed afterwards through import_launch_deaths.install().
"""
import argparse
import shutil
from pathlib import Path
import import_ready_roster as ready
import import_launch_deaths as launch
import import_h3_enemies as core

R = lambda a, b, s=1: list(range(a, b, s))
def loop(n): return (str(n), R(30, 62, 2), 12, True, 500)
def action(n): return (str(n), R(16, 88, 2), 24, False, 500)
def short(n): return (str(n), R(8, 58, 2), 24, False, 500)   # the 3-second attack and heal clips
def death(n): return (str(n), R(8, 122, 3), 14, False, 500)
def still(n, frame=50): return (str(n), [frame], 1, False, 500)

INDEX = 'illustrated-officers-moge'
# The two burning clips were re-rendered with the medic's approved burning as motion source;
# their normals live in a separate MoGe run so neither index overwrites the other.
# The medic's backpedal/flee (726, 727) were added later in their own MoGe run (queue_h3_moge.py --shots 726,727
# --state-dir .local/illustrated-officers-extra-moge) so that run did not replace the main index.
INDEXES = [INDEX, 'illustrated-officers-burning-moge', 'illustrated-officers-extra-moge', 'illustrated-medic-undercover-moge']
SPECS = {
    'cop': {'height': 80, 'clips': {
        'idle': loop(701), 'walk': loop(702), 'run': loop(703), 'attack': short(706),
        'hurt': action(709), 'stagger': action(710), 'stunned': loop(711), 'frozen': still(712),
        'sick': loop(713), 'hypnotized': loop(714), 'burning': loop(716),
        'death': death(717), 'death_poison': death(719), 'death_melt': death(720), 'death_burnt': death(721)},
        # One swing: wind-up 0.4-0.9s, strike 0.9-1.2s. Slot 9 = source frame 26, the bottom of the swing.
        'hit_frames': [9]},
    'medic_female': {'height': 86, 'clips': {
        'idle': loop(723), 'walk': loop(724), 'run': loop(725), 'backpedal': loop(726), 'flee': loop(727), 'heal': short(728), 'attack': short(728),
        'hurt': action(730), 'stagger': action(731), 'stunned': loop(732), 'frozen': still(733),
        'sick': loop(734), 'hypnotized': loop(735), 'burning': loop(737),
        'death': death(738), 'death_poison': death(740), 'death_melt': death(741), 'death_burnt': death(742)}},
    'police_captain': {'height': 90, 'clips': {
        'idle': loop(744), 'walk': loop(745), 'run': loop(746), 'backpedal': loop(747), 'flee': loop(748),
        'command': action(751), 'hurt': action(754), 'stagger': action(755), 'stunned': loop(756),
        'frozen': still(757), 'sick': loop(758), 'hypnotized': loop(759), 'burning': loop(761),
        'death': death(762), 'death_poison': death(764), 'death_melt': death(765), 'death_burnt': death(766)}},
    # Male paramedic and undercover cop (801-841, add_illustrated_medic_undercover.py): same frame picks as the
    # illustrated officers; the undercover's shoot/kick keep the old roster's game timing (import_expanded_roster.py).
    'medic': {'height': 86, 'clips': {
        'idle': loop(801), 'walk': loop(802), 'run': loop(803), 'backpedal': loop(804), 'flee': loop(805),
        'heal': short(806), 'attack': short(806), 'hurt': action(807), 'stagger': action(808), 'stunned': loop(809),
        'frozen': still(810), 'sick': loop(811), 'hypnotized': loop(812), 'burning': loop(813),
        'death': death(814), 'death_poison': death(815), 'death_melt': death(816), 'death_burnt': death(817)}},
    # (the medic's mask_edits are attached below, after erase_edge_hair is defined)
    'undercover': {'height': 88, 'ranged': True, 'clips': {
        'idle': loop(821), 'walk': loop(822), 'run': loop(823), 'attack': still(824),
        'shoot': ('825', R(20, 51), 32, False, 500), 'backpedal': loop(826), 'flee': loop(827), 'cornered': action(828),
        'kick': ('829', R(16, 66, 2), 40, False, 500), 'hurt': action(830), 'stagger': action(831), 'stunned': loop(832),
        'frozen': still(833), 'sick': loop(834), 'hypnotized': loop(835), 'burning': loop(836),
        'death': death(837), 'death_poison': death(838), 'death_melt': death(839), 'death_burnt': death(840)}},
}


def erase_edge_hair(frame, mask):
    """Remove brown hair that runs off the canvas's left edge, keeping the cap (white crown, red brim).

    The male medic's death (814) lies with the back of his head at the left edge; the cut-off hair strip
    reads worse than letting the cap end the silhouette. Only brown regions that reach the edge are removed.
    """
    import numpy as np
    from scipy import ndimage
    a = np.asarray(frame).astype(int); r, g, b = a[..., 0], a[..., 1], a[..., 2]
    brown = mask & (r > g + 12) & (g > b) & (r < 190) & (r > 45)
    near = np.zeros_like(mask); near[:, :70] = True
    lab, n = ndimage.label(brown & near)
    hair = np.zeros_like(mask)
    for k in range(1, n + 1):
        region = lab == k
        if region[:, :4].any(): hair |= region
    hair = ndimage.binary_dilation(hair, iterations=2) & mask & ~((r > 200) & (g > 200)) & ~((r > 150) & (g < 70))
    return mask & ~hair


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument('kinds', nargs='*', choices=list(SPECS))
    args = parser.parse_args(argv)
    for kind in args.kinds or SPECS:
        # import_ready_roster only backs a kind up the first time it is ever replaced, so keep
        # this art's own copy (the captain and medic already have older backups).
        target = Path(launch.ROOT) / 'godot/art/enemies' / kind
        backup = Path(launch.ROOT) / 'export/pixelstudio' / ('before-illustrated-' + kind)
        if target.exists() and not backup.exists(): shutil.copytree(target, backup)
        spec = dict(SPECS[kind], source_height=500, auto_scale=True, notes={}, indexes=INDEXES)
        ready.SPECS[kind] = spec
        core.CELL = (240, 164); core.ORIGIN = (120, 150); core.WIDE = ((320, 220), (160, 198))
        ready.build(kind)
    if not args.kinds or set(args.kinds) & {'medic_female', 'police_captain'}:
        launch.install(Path(launch.ROOT) / '.local' / INDEX)
    if not args.kinds or 'cop' in args.kinds:
        launch.install(Path(launch.ROOT) / '.local' / 'illustrated-officers-extra-moge')   # cop launch death (722)
    if not args.kinds or set(args.kinds) & {'medic', 'undercover'}:
        launch.install(Path(launch.ROOT) / '.local' / 'illustrated-medic-undercover-moge')   # 818, 841


SPECS['medic']['mask_edits'] = {'death': erase_edge_hair}


if __name__ == '__main__':
    main()

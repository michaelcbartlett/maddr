"""Even out finished recordings without changing their character: one gain per file.

Usage: python level_recordings.py [cue ...]
Every take of a cue is brought to the loudness master_sfx.LEVELS asks for, after the engine's own
gain for that group, so a replacement dropped into godot/audio sits in the mix. Safe to rerun.
"""
import re
import sys
import wave
import numpy as np
from master_sfx import AUDIO, LEVELS, group_gains, loudness, target


def relevel(path, goal):
    with wave.open(str(path)) as f: p = f.getparams(); raw = f.readframes(p.nframes)
    if p.sampwidth == 2: x = np.frombuffer(raw, '<i2') / 32768
    elif p.sampwidth == 3:
        b = np.frombuffer(raw, np.uint8).reshape(-1, 3).astype(np.int32); x = ((b[:, 0] | b[:, 1] << 8 | b[:, 2] << 16) << 8 >> 8) / 8388608
        p = p._replace(sampwidth=2)
    else: print('skipped (unsupported depth)', path.name); return
    x = x.reshape(-1, p.nchannels); before = loudness(x.mean(1), p.framerate)
    if before < -100 or abs(before - goal) < .3: return
    for _ in range(12):
        x = x * 10 ** ((goal - loudness(x.mean(1), p.framerate)) / 20); size = np.abs(x)
        if size.max() <= .94: break
        x = np.where(size > .56, np.sign(x) * (.56 + .38 * np.tanh((size - .56) / .38)), x)
    x *= min(1, .94 / np.abs(x).max())
    with wave.open(str(path), 'wb') as f: f.setparams(p); f.writeframes((x * 32767).round().astype('<i2').tobytes())
    print(f'{path.stem:22s} {before:6.1f} -> {loudness(x.mean(1), p.framerate):6.1f} (wanted {goal:.1f}), peak {20 * np.log10(np.abs(x).max()):.1f}')


def main():
    gains = group_gains()
    for cue in sys.argv[1:] or LEVELS:
        if cue == 'beam_contact': continue
        for path in sorted(AUDIO.glob(f'*/{cue}*.wav')):
            if re.fullmatch(re.escape(cue) + r'(_\d+)?', path.stem): relevel(path, target(cue, gains))


if __name__ == '__main__': main()

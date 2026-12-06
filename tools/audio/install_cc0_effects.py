"""Replace the synthesized effect blips in godot/audio/effects with cut CC0 recordings.

Usage: python -I install_cc0_effects.py <folder holding the extracted packs> [audition folder]
Packs (all CC0): Kenney Sci-Fi Sounds, Interface Sounds, Impact Sounds, Digital Audio, RPG Audio,
Casino Audio and Music Jingles (kenney.nl); rubberduck's 100 CC0 SFX and 100 CC0 SFX #2 and
aquinn's Sirens and Alarm Noise (opengameart.org). Credits: godot/audio/effects/CREDITS.txt

Each cue is trimmed, faded and leveled so its loudest 20 ms matches the synth cue it replaces,
which keeps the mix balance in fx/sfx.gd. With an audition folder it also writes old-then-new
pairs for every cue into one WAV plus a cue sheet.
"""
from pathlib import Path
import sys
import wave
import av
import numpy as np

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / 'godot/audio/effects'
SR = 44100

# cue: (source files layered together, max seconds or None)
# None as the source writes a short silence: the cue plays alongside another that now carries the whole sting.
MAP = {
    'ui': (['click_002.ogg'], .15), 'select': (['select_002.ogg'], .3),
    'reroll': (['dice-throw-1.ogg'], .4), 'buy1': (['handleCoins.ogg'], .35), 'buy2': (['confirmation_001.ogg'], .4),
    'clear1': (['jingles_PIZZI10.ogg'], None), 'clear2': (None, None),
    'win': (['jingles_SAX02.ogg'], None), 'lose': (['jingles_SAX01.ogg'], None),
    'logo': (['jingles_HIT11.ogg'], None), 'logo2': (None, None),
    'key': (['jingles_HIT07.ogg'], None), 'gotkey': (['jingles_PIZZI15.ogg'], None),
    'siren': (['siren_0.mp3'], 1.3), 'mind': (['zapThreeToneUp.ogg'], .7),
    'charge': (['thrusterFire_001.ogg'], .45), 'leap': (['sfx100v2_air_02.ogg'], .5),
    'throw': (['sfx100v2_air_02.ogg'], .28), 'disguise_poof': (['sfx100v2_air_03.ogg'], .3),
    'shard': (['impactGlass_light_002.ogg'], .4), 'frz': (['impactGlass_medium_002.ogg'], .4),
    'kick': (['impactGlass_heavy_001.ogg'], .4), 'zap': (['zap1.ogg'], .3),
    'slam': (['lowFrequency_explosion_001.ogg', 'impactPunch_heavy_000.ogg'], .5),
    'boom': (['explosionCrunch_000.ogg'], .7), 'moon': (['explosionCrunch_003.ogg'], .9),
    'bosskill': (['lowFrequency_explosion_000.ogg', 'explosionCrunch_001.ogg'], 1.2),
    'vault': (['lowFrequency_explosion_000.ogg', 'doorOpen_001.ogg'], .9),
    'pick': (['drop_002.ogg'], .25), 'cash': (['handleCoins2.ogg'], .35), 'crate': (['powerUp2.ogg'], .3),
    'capclick': (['tick_002.ogg'], .1), 'capshot': (['laserLarge_001.ogg'], .45),
    'eyelaser': (['laserLarge_000.ogg', 'forceField_002.ogg'], .9),
    'ebul': (['shot_02.ogg'], .15), 'bul': (['impactMetal_light_000.ogg'], .2),
    'raz': (['drawKnife3.ogg'], .25), 'hum': (['metalLatch.ogg'], .12),
    'blink': (['phaseJump2.ogg'], .3), 'shrink': (['phaserDown3.ogg'], .4), 'nova': (['forceField_000.ogg'], .55),
    'punch': (['impactPunch_heavy_001.ogg'], .3), 'thud': (['impactPunch_medium_000.ogg'], .25),
    'hurt': (['impactPunch_medium_002.ogg'], .25), 'break': (['impactPlank_medium_000.ogg'], .35),
    'melt': (['slime_000.ogg'], .5), 'squish': (['slime_001.ogg'], .35),
}


def load(p):
    if p.suffix == '.wav':
        with wave.open(str(p)) as w:
            ch, sw, sr = w.getnchannels(), w.getsampwidth(), w.getframerate(); raw = w.readframes(w.getnframes())
        x = np.frombuffer(raw, '<i2') / 32768 if sw == 2 else np.frombuffer(raw, np.uint8) / 128 - 1
        x = x[:len(x) // ch * ch].reshape(-1, ch).mean(1)
    else:
        with av.open(str(p)) as c:
            sr = c.streams.audio[0].rate; r = av.AudioResampler(format='fltp', layout='mono', rate=sr); parts = []
            for frame in c.decode(audio=0):
                parts += [f.to_ndarray()[0] for f in r.resample(frame)]
        x = np.concatenate(parts)
    x = x.astype(float)
    if sr != SR: x = np.interp(np.arange(int(len(x) * SR / sr)) * sr / SR, np.arange(len(x)), x)
    return x


def trim(x, limit):
    on = np.where(np.abs(x) > np.abs(x).max() * .02)[0]
    x = x[on[0]:on[-1] + 1]
    if limit and len(x) > limit * SR: x = x[:int(limit * SR)]
    fi, fo = int(.003 * SR), min(len(x) // 3, int(.04 * SR))
    x[:fi] *= np.linspace(0, 1, fi); x[-fo:] *= np.linspace(1, 0, fo) ** 2
    return x


def loudest(x):
    n = int(.02 * SR); e = np.convolve(x * x, np.ones(n) / n, 'valid') if len(x) > n else [np.mean(x * x)]
    return float(np.sqrt(np.max(e)))


def write(p, x):
    with wave.open(str(p), 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((np.clip(x, -1, 1) * 32767).astype('<i2').tobytes())


def main():
    src = Path(sys.argv[1]); files = {p.name: p for p in src.rglob('*') if p.suffix in ('.ogg', '.wav', '.mp3')}
    reel, sheet, gap = [], [], np.zeros(int(.45 * SR))
    for cue, (names, limit) in MAP.items():
        dest = OUT / f'{cue}.wav'; old = load(dest)
        if names is None:
            new = np.zeros(int(.02 * SR))
        else:
            layers = [trim(load(files[n]), limit) for n in names]
            new = np.zeros(max(map(len, layers)))
            for layer in layers: new[:len(layer)] += layer / loudest(layer)
            new *= loudest(old) / loudest(new)
            if np.abs(new).max() > .95: new *= .95 / np.abs(new).max()
        write(dest, new)
        t = sum(map(len, reel)) / SR
        sheet.append(f'{t:6.1f}s  {cue:14s} old, then new: {" + ".join(names) if names else "(silent, sting moved to its partner cue)"}')
        reel += [old, gap[:len(gap) // 2], new, gap]
        print(sheet[-1])
    if len(sys.argv) > 2:
        out = Path(sys.argv[2]); out.mkdir(parents=True, exist_ok=True)
        write(out / 'effects-old-vs-new.wav', np.concatenate(reel)); (out / 'cue-sheet.txt').write_text('\n'.join(sheet) + '\n')


if __name__ == '__main__':
    main()

"""Cut, clean and level generated takes into game-ready sounds.

Usage: python master_sfx.py <raw folder> [--install] [cue ...]
Finds each isolated event in the raw clips, trims it to its attack, removes rumble and hiss, and
levels it to the loudness in LEVELS, which is the game's effect mix. Without --install it only
writes to <raw folder>/../cut for review. Needs numpy, scipy and av (ComfyUI's Python has them).
"""
from pathlib import Path
import argparse
import re
import wave
import av
import numpy as np
from scipy import signal

AUDIO = Path(__file__).resolve().parents[2] / 'godot/audio'
SR = 44100
MIX_DB = -4.0   # Sfx.MIX_DB

# Loudest 100 ms of each sound as it leaves the mixer, before the player's sliders. K-weighted dB.
LEVELS = {
    'bosskill': -15, 'vault': -18, 'slam': -18, 'moon': -18, 'boom': -19, 'nova': -20, 'eyelaser': -20, 'capshot': -20,
    'hurt': -20, 'win': -19, 'lose': -19, 'logo': -18, 'clear1': -21, 'gotkey': -22, 'key': -24, 'siren': -24,
    'arrival': -20, 'dash': -25, 'leap': -24, 'charge': -24, 'blink': -24, 'mind': -24, 'shrink': -24, 'melt': -24, 'squish': -24,
    'punch': -23, 'thud': -26, 'kick': -25, 'break': -25, 'frz': -25, 'shard': -26, 'zap': -26, 'disguise_poof': -27, 'throw': -29,
    'hum': -30, 'raz': -28, 'ebul': -27, 'bul': -28, 'whip': -24, 'las': -25,
    'crate': -25, 'buy1': -25, 'buy2': -27, 'cash': -30, 'pick': -33, 'reroll': -28, 'select': -29, 'capclick': -28, 'ui': -34,
    'beam_contact': -30,
    'gun_blunder': -20, 'gun_rifle': -21, 'gun_pistol': -23, 'gun_repeater': -27, 'heavy_laser': -20, 'heavy_shot': -23, 'laser_rifle': -25,
    'light_shot': -27, 'laser_repeater': -28, 'focused_laser': -26, 'beam_release': -30, 'microwave_impact': -20, 'ironclad_landing': -18,
    'blade': -27, 'blade_ping': -33, 'sword': -26, 'knife': -27, 'ricochet': -36,
    'bullet_hit': -30, 'laser_hit': -31, 'metal_hit': -31, 'crit_hit': -29, 'enemy_death': -26,
    'prop_break': -26, 'glass_break': -26, 'beaker_land': -26, 'chain_lightning': -26, 'tesla_coil': -29,
    'revolver_reload': -28, 'revolver_seat': -31,
}
WEAPONS = {'gun_pistol', 'gun_rifle', 'gun_blunder', 'gun_repeater', 'blade', 'knife', 'ricochet', 'bullet_hit', 'laser_hit', 'metal_hit', 'crit_hit'}

# cue: seconds to keep. A second value asks for a lead-in (swells and whooshes start before their peak).
CUT = {
    'zap': (.4,), 'bullet_hit': (.2,), 'metal_hit': (.3,), 'laser_hit': (.26,), 'crit_hit': (.25,), 'ricochet': (.5,), 'blade': (.3, .08), 'knife': (.2, .06),
    'whip': (.4, .12), 'gun_pistol': (.55,), 'gun_rifle': (.9,), 'gun_blunder': (.95,), 'gun_repeater': (.3,), 'ebul': (.4,), 'bul': (.22,), 'boom': (.85,),
    'capshot': (.9,), 'hurt': (.35,), 'punch': (.45, .05), 'thud': (.3,), 'kick': (.3,), 'slam': (1.1,), 'moon': (1.4,), 'break': (.5,), 'squish': (.4,),
    'melt': (1.0,), 'frz': (.5,), 'shard': (.5,), 'blink': (.45, .12), 'shrink': (.55, .1), 'mind': (1.0, .15), 'nova': (1.1, .1), 'charge': (.75, .4),
    'leap': (.6, .15), 'throw': (.3, .1), 'disguise_poof': (.5,), 'hum': (.25,), 'raz': (.4,), 'eyelaser': (1.0,), 'bosskill': (2.6,), 'vault': (2.2,),
    'siren': (1.2, .3), 'pick': (.14,), 'cash': (.3,), 'crate': (.45,), 'buy1': (.8,), 'reroll': (.5,), 'ui': (.05,), 'select': (.14,), 'capclick': (.06,),
    'clear1': (2.4,), 'win': (3.6,), 'lose': (3.6,), 'logo': (2.6,), 'key': (1.3,), 'gotkey': (1.8,),
}
STINGS = {'clear1', 'win', 'lose', 'logo', 'key', 'gotkey'}
WHOLE = STINGS | {'bosskill', 'vault'}      # one long event per clip
# Low thump under the big hits: (start Hz, end Hz, decay seconds, level against the recording's peak)
SUB = {'boom': (110, 42, .16, .55), 'slam': (90, 36, .2, .6), 'moon': (80, 32, .28, .6), 'bosskill': (85, 30, .4, .6), 'capshot': (120, 45, .12, .45),
       'nova': (75, 38, .3, .4), 'gun_blunder': (120, 48, .1, .35), 'gun_rifle': (130, 50, .08, .3), 'punch': (110, 48, .07, .4), 'hurt': (120, 55, .06, .3)}
MAX_TAKES = 5
# Chosen by review: only these seeds are used.
SEEDS = {'gun_pistol': {1}, 'knife': {1}, 'blade': {2}, 'whip': {1}, 'capclick': {2}, 'ui': {2}, 'hurt': {1}, 'hum': {1}, 'raz': {1}, 'frz': set(),
         'squish': {2}, 'melt': {1}, 'crate': {1}}
# Cut by hand where the clip is one long texture or phrase:
# cue -> [(cue the clip belongs to, seed, start s, length s, playback speed at start, at end, fade-out decay s or 0)]
WINDOWS = {
    'charge': [('charge', 1, .6, .75, .55, 1.7, 0), ('charge', 2, .7, .75, .5, 1.6, 0), ('charge', 1, 1.9, .75, .5, 1.8, 0)],
    'eyelaser': [('eyelaser', 1, 1.0, 1.0, .85, 1.0, 0), ('eyelaser', 2, 1.2, 1.0, .8, .95, 0)],
    'throw': [('leap', 2, 1.84, .28, 1.9, 1.5, 0), ('leap', 2, 3.64, .28, 1.8, 1.5, 0), ('leap', 1, .12, .28, 2.0, 1.6, 0)],
    'capshot': [('capshot', 2, .40, 1.0, 1.0, .8, .3), ('capshot', 2, 2.16, 1.0, 1.05, .85, .3)],
    'shrink': [('shrink', 2, .40, .6, 3.0, 2.6, 0)],
    'mind': [('mind', 1, .94, 1.1, 1.0, 1.0, 0), ('mind', 1, .94, 1.1, 1.12, 1.12, 0)],
    'blink': [('blink', 1, .99, .3, 1.0, 1.3, 0), ('blink', 1, 3.94, .3, 1.0, 1.3, 0)],
    'disguise_poof': [('disguise_poof', 1, .1, .5, 1.0, .9, 0)],
    'reroll': [('reroll', 2, .34, .6, 1.9, 1.5, 0), ('reroll', 2, 2.12, .6, 1.8, 1.5, 0)],
    'buy1': [('buy1', 2, .27, 1.45, 1.0, 1.0, 0), ('buy1', 2, 3.13, 1.5, 1.0, 1.0, 0)],
    'nova': [('nova', 2, 1.94, 1.2, 1.0, .85, 0), ('nova', 1, .02, 1.2, 1.0, .85, 0), ('nova', 1, 2.72, 1.2, 1.0, .85, 0)],
    'bosskill': [('bosskill', 1, .41, 3.4, 1.0, 1.0, 0)], 'vault': [('vault', 2, .14, 2.8, 1.0, 1.0, 0)],
    'clear1': [('clear1', 3, .85, 2.6, 1.0, 1.0, 0)], 'win': [('win', 2, .0, 4.2, 1.0, 1.0, 0)], 'lose': [('lose', 2, .0, 3.4, 1.0, 1.0, 0)],
    'logo': [('logo', 3, .0, 3.2, 1.0, 1.0, 0)], 'key': [('key', 1, .88, 1.6, 1.0, 1.0, 0)], 'gotkey': [('gotkey', 1, .87, 2.4, 1.0, 1.0, 0)],
}
KEPT = {'siren'}    # the installed recording beats the generated ones


def load(path):
    with av.open(str(path)) as c:
        rate = c.streams.audio[0].rate; r = av.AudioResampler(format='fltp', layout='mono', rate=rate)
        x = np.concatenate([g.to_ndarray()[0] for f in c.decode(audio=0) for g in r.resample(f)]).astype(float)
    if rate != SR:
        g = np.gcd(rate, SR); x = signal.resample_poly(x, SR // g, rate // g)
    return x


def kweight(x, rate=SR):
    """BS.1770's shape: rumble ignored, presence counted a little more."""
    x = signal.sosfilt(signal.butter(2, 60, 'hp', fs=rate, output='sos'), x)
    return x + .58 * signal.sosfilt(signal.butter(1, 1700, 'hp', fs=rate, output='sos'), x)


def loudness(x, rate=SR, window=.1):
    n = int(window * rate); y = kweight(np.concatenate([x, np.zeros(n)]), rate) ** 2
    c = np.cumsum(np.concatenate([[0], y])); return 10 * np.log10(max((c[n:] - c[:-n]).max() / n, 1e-12))


def envelope(x, seconds=.005):
    n = max(1, int(seconds * SR)); return np.sqrt(np.convolve(x * x, np.ones(n) / n, 'same') + 1e-12)


def events(x, cue):
    """(start, peak, end, score) of each separate sound, in samples."""
    keep = CUT[cue][0]; lead = CUT[cue][1] if len(CUT[cue]) > 1 else 0
    e = envelope(x); top = e.max(); floor = np.percentile(e, 8)
    if cue in WHOLE:
        loud = np.where(e > top * .03)[0]; start = loud[0]
        return [(start, start + int(np.argmax(e[start:])), min(len(x), start + int(keep * SR)), 0.)]
    gate = max(top * .06, floor * 3.5); on = e > gate; found = []
    edges = np.flatnonzero(np.diff(np.concatenate([[0], on.astype(int), [0]]))); spans = [list(p) for p in edges.reshape(-1, 2)]
    merged = []
    for s in spans:
        if merged and s[0] - merged[-1][1] < int(max(.09, min(keep, .5) * .35) * SR): merged[-1][1] = s[1]
        else: merged.append(s)
    for a, b in merged:
        peak = a + int(np.argmax(e[a:b])); level = e[peak]
        if level < top * .2 or a < int(.004 * SR): continue
        before = e[max(0, peak - int((lead or .03) * SR)):peak + 1]; start = peak - len(before) + 1
        rising = np.where(before > level * (.05 if lead else .12))[0]
        start = max(0, start + (rising[0] if len(rising) else 0) - int(.0015 * SR))
        end = min(len(x), start + int(keep * SR))
        cut_off = end >= len(x) - 1 and e[-int(.02 * SR):].mean() > level * .1
        tail = e[max(start, end - int(.03 * SR)):end].mean() / level
        score = 20 * np.log10(level / max(floor, 1e-6)) - 12 * tail - (40 if cut_off else 0) + 6 * np.log10(level / top + 1e-9)
        found.append((start, peak, end, score))
    return found


def finish(x, cue, rng):
    low = 28 if cue in SUB else 70 if cue in ('ui', 'pick', 'cash', 'capclick', 'metal_hit', 'crit_hit') else 40
    x = signal.sosfiltfilt(signal.butter(2, low, 'hp', fs=SR, output='sos'), x)
    x = x / max(np.abs(x).max(), 1e-9)
    if cue in SUB:
        f0, f1, decay, level = SUB[cue]; t = np.arange(len(x)) / SR
        f = f1 + (f0 * rng.uniform(.95, 1.05) - f1) * np.exp(-t / (decay * .35))
        at = max(0, int(np.argmax(np.abs(x))) - int(.004 * SR)); body = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / decay) * np.minimum(1, t / .002)
        x[at:] += (body * level)[:len(x) - at]
    # Fade by the envelope's end so nothing stops dead.
    e = envelope(x, .01); alive = np.where(e > e.max() * .006)[0]; x = x[:min(len(x), alive[-1] + int(.02 * SR))]
    out = max(int(.004 * SR), int(len(x) * (.35 if cue not in STINGS else .3))); x[-out:] *= np.cos(np.linspace(0, np.pi / 2, out)) ** 2
    into = max(1, int(.0008 * SR)); x[:into] *= np.linspace(0, 1, into)
    return x


def level(x, target, ceiling=.94):
    """Reach a loudness; tame the peaks with soft saturation only when they would clip."""
    for _ in range(12):
        x = x * 10 ** ((target - loudness(x)) / 20)
        if np.abs(x).max() <= ceiling: break
        knee = ceiling * .6; over = np.abs(x) > knee
        x = np.where(over, np.sign(x) * (knee + (ceiling - knee) * np.tanh((np.abs(x) - knee) / (ceiling - knee))), x)
        if abs(loudness(x) - target) < .3: break
    return x * min(1, ceiling / max(np.abs(x).max(), 1e-9))


def write(path, x):
    path.parent.mkdir(parents=True, exist_ok=True)
    noise = np.random.default_rng(7).triangular(-1, 0, 1, len(x)) / 32768
    with wave.open(str(path), 'wb') as f:
        f.setnchannels(1); f.setsampwidth(2); f.setframerate(SR); f.writeframes((np.clip(x + noise, -1, 1) * 32767).astype('<i2').tobytes())


def group_gains():
    text = (AUDIO.parent / 'fx/sfx.gd').read_text(encoding='utf-8')
    return {m[0]: float(m[1]) for m in re.findall(r'"(\w+)": \[(-?[\d.]+), \d+\]', text)}


def target(cue, gains):
    """The level a file must have so the cue lands on LEVELS after the engine's own gains."""
    return LEVELS[cue] - MIX_DB - gains.get(cue, 0.0)


def beam_loop(x):
    """A seamless one-second loop: crossfade the end of a steady stretch into its own start."""
    n = SR; fade = int(.25 * SR); e = envelope(x, .05); best = None
    for a in range(int(.5 * SR), len(x) - n - fade - int(.2 * SR), int(.1 * SR)):
        rough = e[a:a + n + fade].std() / e[a:a + n + fade].mean()
        if best is None or rough < best[0]: best = (rough, a)
    part = x[best[1]:best[1] + n + fade].copy(); k = np.linspace(0, np.pi / 2, fade)
    out = part[:n].copy(); out[:fade] = part[:fade] * np.sin(k) + part[n:n + fade] * np.cos(k)
    return out


def best(raw, cue, count):
    """The best-scoring cuts of a cue, for layering into another one."""
    pool = []
    for file in sorted(raw.glob(f'{cue}-*.flac')):
        x = load(file); pool += [(score, x[a:b]) for a, _, b, score in events(x, cue)]
    return [x / np.abs(x).max() for _, x in sorted(pool, key=lambda p: -p[0])[:count]]


def fit(x, n): return np.concatenate([x[:n], np.zeros(max(0, n - len(x)))])


def laser_hits(raw, rng):
    """A burn that lands: a flesh impact for weight, an arc for the snap, seared meat for the sizzle."""
    n = int(.26 * SR); t = np.arange(n) / SR; out = []
    meat = load(raw / 'beam_contact-2.flac'); meat = signal.sosfilt(signal.butter(2, 900, 'hp', fs=SR, output='sos'), meat)
    thumps = best(raw, 'bullet_hit', 5); arcs = best(raw, 'zap', 5)
    for i in range(5):
        a = int(rng.uniform(1.2, 4.4) * SR); sizzle = meat[a:a + n]; sizzle = sizzle / envelope(sizzle).max()
        out.append(fit(thumps[i % len(thumps)], n) * np.exp(-t / .05) * .6 + fit(arcs[i % len(arcs)], n) * np.exp(-t / .03) * .7
                   + np.clip(sizzle, -2, 2) * np.exp(-t / .075) * np.minimum(1, t / .003) * .45)
    return out


def ricochets(raw, rng):
    """A real steel strike, then the falling whine the model cannot sing."""
    n = int(.5 * SR); t = np.arange(n) / SR; out = []
    for i, strike in enumerate(best(raw, 'metal_hit', 4)):
        f0 = rng.uniform(2300, 3400); f = f0 * (.42 + .58 * np.exp(-t / .22)) * (1 + .012 * np.sin(2 * np.pi * rng.uniform(17, 26) * t))
        phase = 2 * np.pi * np.cumsum(f) / SR; air = signal.sosfilt(signal.butter(2, [1500, 6000], 'bp', fs=SR, output='sos'), rng.standard_normal(n))
        whine = (np.sin(phase) + .25 * np.sin(2.01 * phase) + .35 * air) * np.minimum(1, t / .02) * np.exp(-t / .13)
        out.append(fit(strike, n) * np.exp(-t / .05) * .8 + whine * .22)
    return out


def freezes(raw, rng):
    """Gas hiss closing down fast, with ice snapping through it."""
    n = int(.5 * SR); t = np.arange(n) / SR; out = []
    gas = load(raw / 'frz-1.flac')
    for i, ice in enumerate(best(raw, 'shard', 4)):
        a = int((.95 + .3 * i) * SR); hiss = gas[a:a + n] / np.abs(gas[a:a + n]).max()
        out.append(hiss * np.minimum(1, t / .012) * np.exp(-t / .16) + fit(ice, n) * np.exp(-t / .2) * .55)
    return out


def window(raw, source, seed, start, length, v0, v1, decay):
    x = load(raw / f'{source}-{seed}.flac'); n = int(length * SR)
    at = start * SR + np.cumsum(np.linspace(v0, v1, n)); x = np.interp(at, np.arange(len(x)), x, right=0.0)
    return x * np.exp(-np.arange(n) / SR / decay) if decay else x


LAYERED = {'frz': freezes, 'laser_hit': laser_hits, 'ricochet': ricochets}


def main():
    parser = argparse.ArgumentParser(); parser.add_argument('raw'); parser.add_argument('cues', nargs='*')
    parser.add_argument('--install', action='store_true'); args = parser.parse_args()
    raw = Path(args.raw); gains = group_gains(); review = raw.parent / 'cut'; report = {}
    for cue in args.cues or [c for c in list(CUT) + ['beam_contact']]:
        files = sorted(raw.glob(f'{cue}-*.flac'), key=lambda p: int(p.stem.rsplit('-', 1)[1]))
        if cue in KEPT or (not files and cue not in WINDOWS): continue
        rng = np.random.default_rng(sum(map(ord, cue)))
        if cue == 'beam_contact':
            x = load(raw / f'{cue}-2.flac')
            x = signal.sosfiltfilt(signal.butter(2, 200, 'hp', fs=SR, output='sos'), x)
            takes = [level(beam_loop(x), LEVELS[cue] + 13.0)]   # SustainedBeamAudio.CONTACT_DB
        elif cue in WINDOWS:
            takes = [level(finish(window(raw, *w), cue, rng), target(cue, gains)) for w in WINDOWS[cue]]
        elif cue in LAYERED:
            takes = [level(finish(x, cue, rng), target(cue, gains)) for x in LAYERED[cue](raw, rng)]
        else:
            pool = []
            for file in files:
                seed = int(file.stem.rsplit('-', 1)[1])
                if cue in SEEDS and seed not in SEEDS[cue]: continue
                x = load(file)
                pool += [(score, seed, n, x[a:b].copy()) for n, (a, _, b, score) in enumerate(events(x, cue))]
            chosen = [p for p in sorted(pool, key=lambda p: -p[0]) if p[0] > 0][:MAX_TAKES]
            report[cue] = [f'{p[1]}:{p[2]}' for p in chosen]
            takes = [level(finish(p[3], cue, rng), target(cue, gains)) for p in chosen]
        folder = 'weapons' if cue in WEAPONS else 'effects'; numbered = cue in WEAPONS
        for root in [review] + ([AUDIO] if args.install else []):
            for old in (root / folder).glob(f'{cue}*.wav'):
                if re.fullmatch(re.escape(cue) + r'(_\d+)?', old.stem): old.unlink()
            for n, x in enumerate(takes, 1): write(root / folder / (f'{cue}_{n}.wav' if numbered or n > 1 else f'{cue}.wav'), x)
        print(f'{cue:14s} {len(takes)} takes', report.get(cue, ''))


if __name__ == '__main__': main()

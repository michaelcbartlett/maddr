"""Build the enemy-hit stand-ins: laser_hit, metal_hit, crit_hit and the beam_contact loop.

laser_hit and metal_hit layer recordings already in godot/audio/weapons with a synthesized
body; crit_hit and beam_contact are synthesized. Deterministic. Needs numpy only.
To use bought recordings instead, replace the WAVs under the same names and don't rerun this.
"""
from pathlib import Path
import wave
import numpy as np
from build_weapon_sounds import OUT,SR,t_,band,decay,sweep,save

EFFECTS=OUT.parent/'effects'


def load(name):
    """Mono float samples at SR."""
    with wave.open(str(OUT/(name+'.wav'))) as f:
        assert f.getsampwidth()==2,name
        x=np.frombuffer(f.readframes(f.getnframes()),'<i2').reshape(-1,f.getnchannels()).mean(1)/32768
        rate=f.getframerate()
    x=np.interp(np.arange(0,len(x)/rate,1/SR),np.arange(len(x))/rate,x)
    return x/np.max(np.abs(x))


def from_peak(x,dur):
    """A slice that starts just before the loudest moment, so the hit lands at once."""
    at=max(0,int(np.argmax(np.abs(x)))-int(.002*SR));n=int(dur*SR)
    out=np.zeros(n);part=x[at:at+n];out[:len(part)]=part
    out[:int(.001*SR)]*=np.linspace(0,1,int(.001*SR))
    return out


def crackle(rng,n,rate):
    """Sparse random pops: the frying part of a burn."""
    x=np.zeros(n);at=rng.integers(0,n,int(rate*n/SR));x[at]=rng.uniform(-1,1,len(at))
    return x


def laser_hit(rng,recorded):
    dur=.15;t=t_(dur);n=len(t)
    x=from_peak(recorded,dur)*decay(t,.035)*.55
    x+=band(rng.standard_normal(n),1400,7000)*decay(t,.028)*.55
    pops=band(crackle(rng,n,900),1200,8000);x+=pops/np.max(np.abs(pops))*decay(t,.06)*.5
    x+=sweep(t,rng.uniform(420,520),130,.014)*decay(t,.024)*.7
    return np.tanh(x*1.2)


def metal_hit(rng,recorded):
    dur=.22;t=t_(dur)
    x=from_peak(recorded,dur)*decay(t,.06)*.9
    x+=sweep(t,rng.uniform(300,360),140,.012)*decay(t,.022)*.6
    return np.tanh(x*1.1)


def crit_hit(rng):
    dur=.16;t=t_(dur);base=rng.uniform(1500,1700);x=np.zeros(len(t))
    for ratio,level,length in [(1,.6,.045),(1.5,.4,.035),(2.76,.2,.018)]:
        x+=level*np.sin(2*np.pi*base*ratio*t)*decay(t,length)
    x+=band(rng.standard_normal(len(t)),3000,9000)*decay(t,.006)*.5
    x[:int(.001*SR)]*=np.linspace(0,1,int(.001*SR))
    return x


def beam_contact(rng):
    """Seamless one-second sizzle. FFT filtering is circular, so its ends already meet."""
    n=SR;t=np.arange(n)/SR
    hiss=band(rng.standard_normal(n),1800,6500);hiss/=np.std(hiss)
    pops=band(crackle(rng,n,420),900,7000);pops/=np.std(pops)
    flutter=1+.25*np.sin(2*np.pi*13*t)+.15*np.sin(2*np.pi*29*t)
    x=np.tanh((hiss*.12+pops*.14)*flutter)
    return x/np.max(np.abs(x))*.3


def main():
    for i in range(5):
        save(f'laser_hit_{i+1}',laser_hit(np.random.default_rng(6000+i),load(f'chain_lightning_{i%3+1}')),.4)
        save(f'metal_hit_{i+1}',metal_hit(np.random.default_rng(6100+i),load(f'blade_ping_{i+1}')),.4)
    for i in range(3):save(f'crit_hit_{i+1}',crit_hit(np.random.default_rng(6200+i)),.35)
    data=(beam_contact(np.random.default_rng(6300))*32767).astype('<i2')
    with wave.open(str(EFFECTS/'beam_contact.wav'),'wb') as f:
        f.setnchannels(1);f.setsampwidth(2);f.setframerate(SR);f.writeframes(data.tobytes())
    print('14 hit sounds written')


if __name__=='__main__':main()

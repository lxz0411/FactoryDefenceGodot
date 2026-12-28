"""Original oscillators and percussion patches. No samples or soundfont.

Each patch maps MIDI gate and velocity to an envelope. The fixed seeds and
time-based modulation allow exactly the same take after a score edit.
"""
import numpy as np
from scipy.signal import butter, sosfilt

RATE = 44100
TAU = 2 * np.pi


def timebase(length):
    return np.arange(round(length * RATE), dtype=np.float32) / RATE


def filter_tone(x, freq, shape="lowpass", poles=2):
    return sosfilt(butter(poles, freq, btype=shape, fs=RATE, output="sos"), x).astype(np.float32)


def ramp(t, seconds):
    x = np.clip(t / seconds, 0, 1)
    return x * x * (3.0 - 2.0 * x)


def edge(t, attack, gate, release):
    return ramp(t, attack) * np.exp((-6.0 / release) * np.maximum(0., t - gate)) * ramp(gate + release - t, .013)


def series(p, f, amplitudes, stretch=0.0):
    out = np.zeros_like(p)
    for i, a in enumerate(amplitudes, start=1):
        if a != 0 and f*i < 16400:
            out += a * np.sin(p * (i * (1 + stretch * i * i)))
    return out


def air(key, gate, rng):
    t = timebase(gate + .37)
    position = np.minimum(t / gate, 1.)
    x = rng.normal(size=t.size).astype(np.float32)
    lo = filter_tone(x, [110, 770], "bandpass")
    hi = filter_tone(x, [2200, 9000], "bandpass")
    sweep = np.sin(TAU * ((61 + key) * t + 36 * t * position)) * .046
    env = position**2.6 * edge(t, .3, gate, .37)
    return (1.54 * lo + .141 * hi + sweep) * env


def melodic(program, key, velocity, gate, rng):
    v = velocity / 127
    gain = (v * 1.31) ** 1.38
    f = 440 * 2 ** ((key - 69) / 12)
    release = {0: 1.13, 4: .62, 8: 1.55, 11: .32, 38: .135, 39: .083,
               43: .63, 45: .103, 46: .48, 48: .93, 49: .089, 60: .54,
               61: .184, 80: .37, 81: .109, 89: 1.62}
    if program == 96:
        return air(key, gate, rng) * gain * .68
    if program not in release:
        raise ValueError(f"Unsupported instrument {program} for MIDI key {key}")
    rel = release[program]
    t = timebase(gate + rel)
    p = t * (TAU*f)
    start = rng.uniform(-np.pi, np.pi)
    sin, exp = np.sin, np.exp
    high = min(1., (475/f)**.4)
    if program == 0:
        # Felt hammer, three slightly detuned strings with inharmonic partials.
        a = 1.25 + .84 * (f/370)**.52
        bend = .000039 * min(2.,f/370)
        body = (series(p, f, [1, .4, .17], bend) * .53
                + series(p*1.00151, f, [.34, .134, .08], bend)
                + series(p*.99809, f, [.24, .13, .04], bend)) * exp(-a * .58 * t)
        bite = series(p, f, [0, .15, .21, .13, .091, .035, .072, .031, .033], bend)
        hammer = filter_tone(rng.standard_normal(t.size).astype(np.float32), 2500)
        body += bite*exp(-4.7*t)*v + .17*hammer*exp(-52*t)
        return body * edge(t,.0045,gate,rel)*gain*.47*high
    if program == 4:
        index = (.43 + v*1.36) * exp(-5.8*t)
        x = sin(p + index*sin(p*2.002))*.81 + .19*sin(p*.997) + .044*sin(p*7)*exp(-14*t)
        return x * (.95+.05*sin(t*27.9)) * exp(-1.33*t) * edge(t,.004,gate,rel)*gain*.39
    if program in (8, 11, 46):
        if program == 8:  # struck metal
            x = (sin(p)*exp(-1.84*t) + .24*sin(2.01*p)*exp(-4.1*t)
                 + .15*sin(5.34*p)*exp(-8.4*t) + .1*sin(3.002*p)*exp(-3.86*t))
            trim = .34
        elif program == 11:  # wood block resonator
            x = (sin(p)*exp(-4.6*t) + .32*sin(p*3.98)*exp(-22*t)
                 + .14*sin(p*2.01)*exp(-6*t) + .13*sin(p*9.74)*exp(-31*t))
            trim = .55
        else:  # damped plucked string
            x = series(p, f, [1,.19,-.11],.000021)*exp(-3.46*t)
            x += series(p,f,[0,.14,.19,.28,.09,.073,.049])*exp(-12.4*t)*v
            trim = .37
        return x * edge(t,.0027,gate,rel)*gain*trim*high
    if program in (38, 39):
        # A short pitch dip and a closing resonant filter on the attack.
        p += .37*(1.-exp(-44*t))
        grit = 1. if program==39 else .54
        x = .81*sin(p)+.34*sin(2*p+.14)+.153*sin(3*p)*grit
        x += grit*(.25+.75*exp(-6.5*t))*series(p,f,[0,.11,0,.12,.11,.04,.067,.027,.042,.021])
        x = np.tanh(1.19*x)
        return x*(.80+.20*exp(-7*t))*edge(t,.007,gate,rel)*gain*.61
    if program in (43, 45, 48, 49):
        # Divisi bows. Detuning and vibrato evolve independently of the note grid.
        short = program in (45,49)
        attack = .016 if short else (.12 if program == 43 else .24)
        vibrato = (.012 if short else .092) * min(f / 320, 1.5)
        p += vibrato*ramp(t,.25)*sin(TAU*(4.7+.19*sin(start))*t+start)
        bank = [1,.59,.36,.27,.18,.221,.103,.115,.084,.062,.097,.077,.042,.05,.031]
        if program == 43:
            bank = [1,.48,.23,.24,.08,.12,.058,.051,.04,.028]
        elif program == 45:
            bank = [1,.51,.31,.35,.146,.147,.112,.085,.115,.051,.04]
        left = series(p*.9983+start, f, bank)
        middle = series(p*1.0021, f, bank[:11])
        right = series(p*.994+1.4*start, f, bank[:9]) if program in (48,49) else 0.
        x = .38*left+.52*middle+.27*right
        scrape = rng.standard_normal(t.size).astype(np.float32)
        x += filter_tone(scrape,[750,4800],"bandpass")*.061*(exp(-21*t)+.17)
        if short:
            x *= .6*exp(-12*t)+.48*exp(-1.9*t)
        else:
            x *= .85+.13*sin(2.4*t+start)+.08*exp(-8*t)
        return x * edge(t, attack, gate, rel) * gain * {43:.54,45:.55,48:.32,49:.38}[program]
    if program in (60,61):
        slow = program == 60
        p += .107 * sin(29.3*t+start)*ramp(t,.22) - .35*exp(-23*t)
        bloom = ramp(t,.23 if slow else .059) * (.44+.56*v)
        x = .76*sin(p)+.23*sin(p*1.003+1.7)
        x += bloom*(.81*series(p,f,[0,.62,.49,.34,.22,.08,.058])
                    +.36*series(p*.996,f,[0,.75,.5,.2,.08]))
        x = np.tanh(x*1.06)
        return x * edge(t,.072 if slow else .037,gate,rel) * gain * (.49 if slow else .52)
    if program == 80:
        vib = (.104*ramp(t,.186)*sin(31.2*t+start))
        p += vib-.206*exp(-25*t)
        x = (.64*sin(p)+.279*sin(p*1.003)+.092*sin(p*.993)
             + .10*sin(2*p)+.125*sin(3*p)+.042*sin(5*p)+.029*sin(7*p))
        x += series(p,f,[0,0,.15,.035,.071,0,.052,0,.034])*exp(-8*t)*v
        return x * edge(t,.026,gate,rel) * gain * .41 * high
    if program == 81:
        x = sin(p+.68*exp(-14*t)*sin(2*p))+.13*sin(p*2.003)
        x += exp(-13*t)*series(p,f,[0,0,.23,.104,.04,.021,.024])
        return x * exp(-6.4*t) * edge(t,.0035,gate,rel) * gain * .36 * high
    # Warm pad. Sparse harmonics and slow drift keep the foreground clear.
    sway = sin(.92*t+start)*.42
    x = (.41*sin(p+sway) + .36*sin(p*.995+start-sway)
         + .34*sin(p*1.0037-1.83*start) + .21*sin(p*2.002+sway)
         + .18*sin(p*1.999+start) + .084*sin(p*2.994) + .037*sin(p*4.012))
    return x*(.91+.09*sin(2.38*t+start))*edge(t,.31,gate,rel)*gain*.46


def percussion(key, velocity, rng):
    """GM drum map. Short MIDI gates trigger one-shots, including the cymbal tails."""
    length = {36:.57, 37:.135, 38:.346, 39:.31, 41:1.14, 42:.108, 45:.78, 46:.43,
              47:.55, 49:2.94, 75:.156}
    if key not in length:
        raise ValueError(f"Unmapped drum {key}")
    t = timebase(length[key])
    x = rng.standard_normal(t.size).astype(np.float32)
    exp,sin = np.exp, np.sin
    k = velocity / 100.
    if key == 36:
        phase = TAU*(46*t+.53*(1.-exp(-60*t))+1.29*(1.-exp(-23*t)))
        body = sin(phase) + .27*sin(2.*phase+.32)*exp(-17*t)
        sound = np.tanh(body*1.49)*exp(-7.75*t)*1.23+.35*filter_tone(x,4100)*exp(-240*t)
    elif key == 38:
        p = TAU*(174*t+.38*(1.-exp(-49*t)))
        drum = sin(p)*exp(-21.*t)+.48*sin(p*1.351)*exp(-26.*t)
        wires = filter_tone(x,[890,11700],"bandpass")*.68
        sound = drum*.71 + wires*(.44*exp(-123.*t)+.64*exp(-17*t))
    elif key in (41,45,47):
        f = {41:66.,45:97.,47:128.}[key]
        p = TAU*(f*t+.48*(1.-exp(-53.*t)))
        skin = (sin(p)+.31*sin(p*1.59)+.24*sin(p*2.12)+.10*sin(p*3.65))
        sound = .84*np.tanh(skin*1.14)*exp(-t*5.55/length[key])
        sound += (.27*filter_tone(x,[95,750],"bandpass")+.23*filter_tone(x,5800))*exp(-39.*t)
    elif key in (37,75):
        p = TAU*(476 if key==37 else 835)*t
        sound = (.54*sin(p)+.42*sin(p*1.83)+.17*sin(p*2.71))*exp(-57*t)
        sound += filter_tone(x,[820,4600],"bandpass")*.64*exp(-94*t)
    elif key == 39:
        clap = filter_tone(x,[660,6700],"bandpass")
        env = sum((t>=delay)*exp(-188.*np.maximum(0.,t-delay)) for delay in [0.,.008,.019])
        sound = clap*(env*.61+.31*exp(-14.*t))
    else:
        metal = sum(np.sign(sin(TAU*f*t)) for f in [346.,491.,587.,824.,1151.,1477.])*.067
        a = filter_tone(.82*x + metal,[5570,14300],"bandpass",3)
        b = filter_tone(x,[3190,9360],"bandpass",2)
        close = {42:63., 46:14., 49:2.2}[key]
        sound = (.24*a+.12*b)*exp(-close*t)+.23*a*exp(-156*t)
        if key == 49:
            sound = sound*.79*(.8+.2*sin(19*t))
    return sound * ramp(t,.00085) * ramp(length[key]-t,.02) * k**1.53

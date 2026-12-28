"""Render a supplied project MIDI to the game's looping stereo Vorbis asset.

    python render.py
    python render.py menu --stems

No calls to the composer. Each arrangement is an independently editable
standard MIDI file. The optional dry stems include fader/pan and tail wrap.
"""
from pathlib import Path
from argparse import ArgumentParser
import subprocess
import numpy as np
from scipy.signal import oaconvolve
from scipy.io.wavfile import write as write_wav
from midi import read, PERCUSSION
from voices import RATE, filter_tone, melodic, percussion, timebase

HERE = Path(__file__).resolve().parent
DEST = HERE.parents[1] / "assets" / "audio" / "music"
SOURCE = {"menu": 97, "briefing": 197, "battle": 307}
DRUM_PAN = {42:.21, 46:.22, 37:-.16, 41:-.11, 45:.18, 47:-.26, 49:-.34, 75:.31}
DRUM_SEND = {36:.10, 38:.72, 41:.74, 39:.58, 45:.87, 47:.69, 49:.77}
# The track balance can also be adjusted via MIDI controllers 7/10/91/93.
FADERS = {
    "menu": {0:1.13, 8:1.57, 43:.83, 46:1.10, 48:1.21, 60:.93, 89:.77},
    "briefing": {4:.9, 11:1.26, 38:.82, 80:1.34, 81:1.01, 89:.75},
    "battle": {39:.84, 45:1.22, 48:1.0, 49:1.21, 61:1.02, 80:1.53, 81:1.08},
}


def place(buf, start, signal, left, right):
    # Wrap envelopes to exactly the loop length in the MIDI conductor track.
    i = 0
    while i < signal.size:
        start %= len(buf)
        width = min(len(buf) - start, signal.size-i)
        buf[start:start+width,0] += signal[i:i+width]*left
        buf[start:start+width,1] += signal[i:i+width]*right
        i += width
        start += width


def periodic_filter(x, freq, shape="lowpass"):
    # Prime IIR state from the end of the cycle instead of initial silence.
    tail = min(16384,len(x))
    return filter_tone(np.concatenate((x[-tail:],x)),freq,shape)[tail:]


def diffusion(signal, channel, rng, seconds):
    """A short stereo chamber. The end of the linear convolution feeds bar 1."""
    t = timebase(seconds)
    ir = rng.normal(size=t.size).astype(np.float32)
    ir = filter_tone(ir, [190, 6050], "bandpass")
    ir *= ((1.-np.exp(-72*t)) * np.exp(-6.8*t/seconds))
    ir[:int(.016*RATE)] = 0
    ir *= .46/np.linalg.norm(ir)
    for a, gain in [(.028,.22), (.042,-.16), (.066,.145), (.081,.105)]:
        ir[int(RATE*a*(.972 if channel else 1.043))] += gain
    wet = oaconvolve(signal,ir,mode="full")
    out = wet[:len(signal)].copy()
    for i in range(len(signal),len(wet),len(signal)):
        piece = wet[i:i+len(signal)]
        out[:len(piece)] += piece
    return out


def space(dry, send, echo, beat, rng, piece):
    bars = {"menu":2.86, "briefing":1.49, "battle":1.86}
    for side in range(2):
        tone = periodic_filter(echo[:,side], [430,4850], "bandpass")
        for j, level in enumerate((.46, .29, .16, .081, .044)):
            taps = round((j+1)*beat*RATE*(.753 if side else .747))
            sound = np.roll(tone,taps)*level
            ch = (side+j+1)%2
            dry[:,ch] += sound
            send[:,ch] += sound*.42
    for side in range(2):
        feed = send[:,side]*.73 + send[:,1-side]*.27
        dry[:,side] += diffusion(feed, side, rng, bars[piece])*.66


def compressor(stereo):
    # A linked 10 ms RMS detector, gentle compression and a soft peak ceiling.
    # Repeating the envelope yields identical attack/release state on each loop.
    block_count = round(len(stereo)/(RATE*.01))
    breaks = np.linspace(0,len(stereo),block_count+1,dtype=int)
    energy = np.add.reduceat(np.mean(stereo**2,axis=1),breaks[:-1])
    rms = np.sqrt(energy/np.diff(breaks))
    relative = rms/max(np.sqrt(np.mean(rms**2)), .0001)
    gains = np.empty(block_count)
    gain = 1.
    for _ in range(2):
        for i, measure in enumerate(relative):
            target = 1./max(1.,measure/1.19)**.58
            gain += (.33 if target < gain else .035)*(target-gain)
            gains[i] = gain
    for i in range(block_count):
        a,b = breaks[i:i+2]
        stereo[a:b] *= np.linspace(gains[i], gains[(i+1)%block_count], b-a, endpoint=False, dtype=np.float32)[:,None]
    return stereo


def master(bus):
    for side in range(2):
        bus[:,side] = periodic_filter(bus[:,side],32,"highpass")
        bus[:,side] += periodic_filter(bus[:,side],3800,"highpass")*.076
    compressor(bus)
    bus *= .138/np.sqrt(np.mean(bus**2))
    return (.812*np.tanh(bus/.812)).astype("<f4")


def rms(x):
    return 10*np.log10(max(np.mean(x*x),1e-12))


def render(piece, stems=False):
    path = HERE / f"{piece}.mid"
    source = read(path)
    n = round(source.seconds*RATE)
    beat = source.tempo/1_000_000
    tick = beat / source.ppq
    bus = np.zeros((n,2),dtype=np.float32)
    room = np.zeros_like(bus)
    delay = np.zeros_like(bus)
    duck = np.ones(n,dtype=np.float32)
    prints = HERE.parent / "tmp" / "music" / piece
    if stems:
        prints.mkdir(parents=True,exist_ok=True)
    print(f"{piece}   {source.seconds:.4f}s   {len(source.parts)} parts   {n} stereo frames", flush=True)
    # A shallow kick envelope makes space for impacts, without pumping the lead.
    for part in source.parts:
        if part.channel != PERCUSSION:
            continue
        for note in part.notes:
            if note.key == 36:
                t = timebase(.31)
                i = round(note.start*tick*RATE)
                amp = (.135 if piece=="menu" else .287) * note.velocity / 110.
                idx = np.arange(i,i+len(t)) % n
                duck[idx] *= 1. - amp * np.exp(-16*t)*np.minimum(1.,t/.004)
    for part in source.parts:
        track = np.zeros_like(bus)
        kit = part.channel == PERCUSSION
        fader = part.volume / 100.
        if not kit:
            fader *= FADERS[piece].get(part.program,1.)
        for j,note in enumerate(part.notes):
            # A stable patch seed for each onset, even when the part order changes.
            rng = np.random.default_rng([SOURCE[piece],part.channel,note.key,note.start])
            if kit:
                mono = percussion(note.key,note.velocity,rng)
                if note.key == 36:
                    mono *= {"menu": .79, "briefing": .73, "battle": .51}[piece]
                elif note.key in (42,46,49):
                    mono *= 1.34
                pan = DRUM_PAN.get(note.key,0.)
            else:
                mono = melodic(part.program,note.key,note.velocity,note.duration*tick,rng)
                spread = .0 if part.program in (38,39,43,80,61,60) else .275
                pan = np.clip((note.key-60)/19.,-.86,.86)*spread
            pan = np.clip((part.pan-64)/64 + pan,-1.,1.)
            l,r = np.cos((pan+1)*np.pi*.25)*fader,np.sin((pan+1)*np.pi*.25)*fader
            start = round(note.start*tick*RATE)
            place(track,start,mono,l,r)
            if kit:
                wet = part.space/127*DRUM_SEND.get(note.key,.41)
                place(room,start,mono,l*wet,r*wet)
        if not kit:
            if part.program in (38,39,43,89,4,48,45,49):
                track *= duck[:,None]
            if part.program in (48, 49, 89):
                # A short high-passed stereo reflection cancels on mono fold-down.
                side = periodic_filter(track.mean(axis=1), 401., "highpass")
                side = np.roll(side, 547) * .175 - np.roll(side, 812) * .147
                track[:,0] += side
                track[:,1] -= side
            room += track*(part.space/127.)
            delay += track*(part.delay/127.)
        bus += track
        print(f"  {part.channel+1:2}  {rms(track):5.1f} dB  {part.name}", flush=True)
        if stems:
            write_wav(prints / f"{part.channel+1:02d} {part.name}.wav",RATE,track)
    del track,duck
    space(bus, room, delay, beat, np.random.default_rng(SOURCE[piece]), piece)
    del room,delay
    bus = master(bus)
    peak = 20*np.log10(np.max(np.abs(bus)))
    jump = np.max(np.abs(bus[0]-bus[-1]))
    ref = np.quantile(np.abs(np.diff(bus[:RATE*3],axis=0)),.999)
    if not np.all(np.isfinite(bus)) or jump > max(.041,ref*2):
        raise RuntimeError("Check signal and loop join")
    print(f"  Master {rms(bus):.2f} dB RMS   peak {peak:.2f} dB   join {jump:.5f}   ref {ref:.5f}")
    if stems:
        write_wav(prints / "Master.wav",RATE,bus)
    DEST.mkdir(parents=True,exist_ok=True)
    # Explicit stereo Vorbis, no delay padding at loop boundaries.
    cmd = ["ffmpeg","-hide_banner","-loglevel","error","-y","-f","f32le",
           "-ar",str(RATE),"-ac","2","-i","pipe:0","-c:a","libvorbis","-q:a","6",
           "-metadata",f"title={piece}","-metadata","album=Ashen Orbit",
           "-metadata",f"LOOPEND={n}","-metadata","LOOPSTART=0",
           "-fflags","+bitexact","-flags:a","+bitexact",str(DEST / (piece+".ogg"))]
    subprocess.run(cmd, input=bus.tobytes(), check=True)


if __name__ == "__main__":
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("pieces",nargs="*")
    parser.add_argument("--stems",action="store_true")
    args = parser.parse_args()
    for piece in args.pieces or SOURCE:
        if piece not in SOURCE:
            parser.error(f"Unknown piece {piece}")
        render(piece, args.stems)

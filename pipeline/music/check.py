"""Check MIDI note data and the decoded (post-encoder) game loops."""
import subprocess
from pathlib import Path
import numpy as np
from midi import read

HERE = Path(__file__).resolve().parent
ASSETS = HERE.parents[1] / "assets" / "audio" / "music"
RATE = 44100


def check(piece):
    timeline = read(HERE / (piece + ".mid"))
    track = ASSETS / (piece + ".ogg")
    raw = subprocess.check_output([
        "ffmpeg", "-loglevel", "error", "-i", str(track),
        "-f", "f32le", "-ac", "2", "-ar", str(RATE), "pipe:1"
    ])
    stereo = np.frombuffer(raw, "<f4").reshape((-1, 2))
    expected = round(timeline.seconds * RATE)
    assert len(stereo) == expected, (len(stereo), expected)
    assert len({p.channel for p in timeline.parts}) == len(timeline.parts)
    assert timeline.ticks % (4 * timeline.ppq) == 0
    for part in timeline.parts:
        assert all(n.duration > 0 and n.start+n.duration <= timeline.ticks for n in part.notes)
    peak = np.max(np.abs(stereo))
    rms = np.sqrt(np.mean(stereo**2))
    side = np.sqrt(np.mean((stereo[:, 0]-stereo[:, 1])**2))
    jump = np.max(np.abs(stereo[0]-stereo[-1]))
    # The wrapped frame must resemble an ordinary adjacent pair in the piece.
    ref = np.quantile(np.abs(np.diff(stereo[:RATE*4], axis=0)), .999)
    assert jump <= max(.04, ref*1.4), f"{piece} has a discontinuity at the seam"
    assert 0.01 < rms < .29 and side > .003 and peak < .95
    bars = timeline.ticks // (4 * timeline.ppq)
    notes = sum(len(p.notes) for p in timeline.parts)
    print(f"{piece:<10} {len(timeline.parts):2} parts   {bars} bars   {notes:4} notes   "
          f"{len(stereo)} frames   {20*np.log10(peak):.2f} dBFS   join {jump:.5f}")


if __name__ == "__main__":
    for name in ("menu", "briefing", "battle"):
        check(name)
    print("PASS 3 MIDI arrangements and stereo game loops")

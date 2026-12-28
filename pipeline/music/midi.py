"""Small format-1 MIDI score writer and reader for our three loop arrangements.

One named part per channel, 480 ticks per quarter note, fixed tempo. Renderers
consume the MIDI file, so note edits in a DAW don't need the Python composer.
"""
from __future__ import annotations
from collections import defaultdict, deque
from dataclasses import dataclass, field
from io import BytesIO
from pathlib import Path
from struct import pack, unpack

PPQ = 480
PERCUSSION = 9  # the tenth MIDI channel, zero-based


def vlq(n):
    if not 0 <= n <= 0x0FFFFFFF:
        raise ValueError(f"Invalid delta {n}")
    out = [n & 127]
    while n >> 7:
        n >>= 7
        out.insert(0, (n & 127) | 128)
    return bytes(out)


def read_vlq(stream):
    n = 0
    for _ in range(4):
        x = take(stream, 1)[0]
        n = (n << 7) | (x & 127)
        if x < 128:
            return n
    raise ValueError("Bad variable-length integer")


def take(stream, n):
    data = stream.read(n)
    if len(data) != n:
        raise ValueError("Incomplete MIDI event")
    return data


def meta(code, data=b""):
    if isinstance(data, str):
        data = data.encode("utf-8")
    return bytes([255, code]) + vlq(len(data)) + data


def track(events, length):
    body, tick = bytearray(), 0
    for pos, order, message in sorted(events):
        if pos > length:
            raise ValueError(f"Event past end of loop at {pos}")
        body.extend(vlq(pos - tick))
        body.extend(message)
        tick = pos
    body.extend(vlq(length - tick) + meta(47))
    return b"MTrk" + pack(">I", len(body)) + body


@dataclass(order=True, frozen=True)
class Note:
    start: int
    key: int
    duration: int
    velocity: int


@dataclass
class Part:
    name: str
    channel: int
    program: int = 0
    volume: int = 100
    pan: int = 64
    space: int = 32
    delay: int = 0
    notes: list[Note] = field(default_factory=list)

    def play(self, beat, key, gate, velocity):
        """Place a note by beat, rounding both endpoints to the MIDI grid."""
        start = round(beat * PPQ)
        duration = round((beat + gate) * PPQ) - start
        if duration <= 0 or not 0 <= key <= 127 or not 0 < velocity <= 127:
            raise ValueError((self.name, beat, key, gate, velocity))
        self.notes.append(Note(start, key, duration, round(velocity)))

    def encode(self, length):
        ch = self.channel
        data = [(0, 0, meta(3, self.name)), (0, 1, bytes([192 | ch, self.program]))]
        # Reverb and the stereo echo return share the corresponding GM sends.
        for cc, v in ((7, self.volume), (10, self.pan), (91, self.space), (93, self.delay)):
            data.append((0, 2, bytes([176 | ch, cc, v])))
        ends = {}
        for n in sorted(self.notes):
            if ends.get(n.key, 0) > n.start:
                raise ValueError(f"Overlapping {self.name} pitch {n.key} at {n.start/PPQ}")
            ends[n.key] = n.start + n.duration
            data.extend([
                (n.start, 4, bytes([144 | ch, n.key, n.velocity])),
                (n.start + n.duration, 3, bytes([128 | ch, n.key, 0])),
            ])
        return track(data, length)


class Song:
    def __init__(self, title, bpm, bars, fifths, sections):
        self.title = title
        self.tempo = round(60_000_000 / bpm)
        self.ticks = 4 * bars * PPQ
        self.fifths = fifths
        self.sections = sections
        self.parts = []

    def part(self, name, program, volume=100, pan=64, space=32, delay=0, *, drums=False):
        used = {p.channel for p in self.parts}
        channel = PERCUSSION if drums else next(c for c in range(16) if c != PERCUSSION and c not in used)
        if channel in used:
            raise ValueError("Use one percussion part")
        voice = Part(name, channel, program, volume, pan, space, delay)
        self.parts.append(voice)
        return voice

    def save(self, path):
        cues = [(0, 0, meta(3, self.title)),
                (0, 1, meta(81, self.tempo.to_bytes(3, "big"))),
                (0, 2, meta(88, bytes([4, 2, 24, 8]))),
                (0, 3, meta(89, pack("bb", self.fifths, 1)))]
        for bar, caption in self.sections:
            cues.append((4 * bar * PPQ, 4, meta(6, caption)))
        cues.append((self.ticks, 4, meta(6, "Loop end")))
        raw = pack(">4sIHHH", b"MThd", 6, 1, len(self.parts) + 1, PPQ)
        raw += track(cues, self.ticks)
        raw += b"".join(p.encode(self.ticks) for p in self.parts)
        Path(path).write_bytes(raw)
        parsed = read(path)
        assert parsed.ticks == self.ticks and parsed.tempo == self.tempo
        for before, after in zip(self.parts, parsed.parts, strict=True):
            before.notes.sort()
            assert before == after, f"Round-trip mismatch {before.name}"
        print(f"{path.name}   {len(self.parts)} parts   {len(raw)} bytes   "
              f"{sum(len(p.notes) for p in self.parts)} notes   {parsed.seconds:.3f}s")


@dataclass
class Timeline:
    tempo: int
    ppq: int
    ticks: int
    parts: list[Part]

    @property
    def seconds(self):
        return self.ticks * self.tempo / (1e6 * self.ppq)


def read(path):
    data = BytesIO(Path(path).read_bytes())
    header, n, fmt, count, ppq = unpack(">4sIHHH", take(data, 14))
    if header != b"MThd" or n != 6 or fmt != 1 or not 0 < ppq < 32768:
        raise ValueError("Use SMF format 1 with a beats-based time division")
    parts, tempos, length = [], set(), 0
    for _ in range(count):
        name = ""
        if take(data, 4) != b"MTrk":
            raise ValueError("Missing track tag")
        size, = unpack(">I", take(data, 4))
        chunk = BytesIO(take(data, size))
        active, voice = defaultdict(deque), None
        tick = status = 0
        while chunk.tell() < size:
            tick += read_vlq(chunk)
            event = take(chunk, 1)[0]
            if event == 255:
                meta_type = take(chunk, 1)[0]
                buf = take(chunk, read_vlq(chunk))
                if meta_type == 3:
                    name = buf.decode("utf-8", errors="replace")
                if meta_type == 81:
                    tempos.add(int.from_bytes(buf, "big"))
                if meta_type == 47:
                    break
                continue
            if event in (240, 247):
                take(chunk, read_vlq(chunk))
                continue
            if event >= 128:
                status = event
                event = take(chunk, 1)[0]
            if not 128 <= status < 240:
                raise ValueError("Unexpected MIDI event")
            kind, channel = status >> 4, status & 15
            if voice is None:
                voice = Part(name, channel)
            if channel != voice.channel:
                raise ValueError("Keep a single MIDI channel per part")
            value = 0 if kind in (12, 13) else take(chunk, 1)[0]
            if kind == 12:
                voice.program = event
            elif kind == 11:
                field_name = {7: "volume", 10: "pan", 91: "space", 93: "delay"}.get(event)
                if field_name:
                    setattr(voice, field_name, value)
            elif kind == 9 and value:
                active[event].append((tick, value))
            elif kind in (8, 9):
                if not active[event]:
                    raise ValueError(f"Orphan note-off {name} {event} {tick}")
                start, vel = active[event].popleft()
                voice.notes.append(Note(start, event, tick - start, vel))
        if any(active.values()):
            raise ValueError(f"Dangling notes {name}")
        length = max(tick, length)
        if voice and voice.notes:
            voice.name = name
            voice.notes.sort()
            parts.append(voice)
    if len(tempos) != 1:
        raise ValueError("The loop renderer expects one fixed tempo")
    if not parts or not length:
        raise ValueError("Empty MIDI")
    return Timeline(tempos.pop(), ppq, length, parts)

"""Original music for Ashen Orbit. Beat positions are local to a 4/4 bar.

Arrange the cue here or edit the exported MIDI tracks in a sequencer. Only the
MIDI is read by render.py. General MIDI program numbers below are zero-based.
"""
from pathlib import Path
from random import Random
from midi import Song

HERE = Path(__file__).resolve().parent


def pitch(text):
    return (int(text[-1]) + 1) * 12 + "C D EF G A B".index(text[0]) + text.count("#") - text.count("b")


def chord(text):
    return [pitch(n) for n in text.split()]


def line(part, start, melody, level, shift=0, transpose=0):
    """An optional final number in an event accents or softens that attack."""
    for beat, key, gate, *accent in melody:
        part.play(start + shift + beat, pitch(key) + transpose, gate, level + sum(accent))


def strike(part, bar, key, pattern, vel, rng, swing=0.0):
    for item in pattern:
        beat, trim = item if isinstance(item, tuple) else (item, 0)
        time = beat + (swing if round(beat * 4) % 2 else 0.)
        nudge = 0 if beat == 0 else rng.uniform(-.0075, .009)
        part.play(4 * bar + time + nudge, key, .085, vel + trim + rng.randint(-3, 3))


def menu():
    """A slow rotating 3+3+2 figure. The horn develops the opening piano call."""
    rng = Random(6751)
    s = Song("01 High Orbit", 90, 36, 1, [
        (0, "Cold horizon"), (8, "First light"), (16, "Drift"),
        (24, "The line holds"), (32, "Return")])
    sky = s.part("Aurora - warm pad", 89, 78, 69, 69)
    low = s.part("Keel - bowed bass", 43, 97, 61, 16)
    keys = s.part("Navigation - felt piano", 0, 102, 59, 53, 48)
    spark = s.part("Ice - celesta", 8, 77, 78, 66, 53)
    horn = s.part("Dawn - horns", 60, 84, 50, 59)
    strings = s.part("Arc - ensemble", 48, 67, 79, 61)
    motion = s.part("Orbit - harp", 46, 79, 45, 35, 41)
    air = s.part("Solar wind", 96, 70, 60, 80)
    kit = s.part("Far drums", 0, 89, 64, 52, drums=True)
    # Each entry gives a separate bass and a close upper voicing.
    harmony = {
        "e": "E2 G3 B3 D4 F#4", "c": "C2 G3 B3 D4 E4",
        "gd": "D2 G3 B3 D4 A4", "a": "A2 A3 C#4 E4 F#4",
        "am": "A2 A3 C4 E4 G4", "b": "B1 A3 B3 E4 F#4",
        "h": "B1 A3 B3 D#4 F#4", "g": "G2 G3 B3 D4 F#4",
        "f": "F#2 A3 C4 E4 F#4", "d": "D2 A3 D4 E4 F#4",
        "em": "E2 G3 B3 E4 G4", "cb": "C2 G3 B3 E4 G4",
    }
    progression = ("e e c c gd a am b  e g c d em d am h  "
                   "c am e gd cb a f b  em g cb d e c am h  c d am b").split()
    # Foreground phrases breathe across the bar lines. Each variation answers
    # the fourth in the opening call with a descending step.
    call = [
        (0, "B4", .78), (1.5, "F#5", .42, -7), (2, "E5", 1.33, 6),
        (4.75, "B4", .44, -4), (5.5, "D5", .83), (7, "F#4", .45, -12),
        (8, "G4", 1.2), (9.5, "B4", .85, 7), (11.5, "E5", .38, -6),
        (12, "D5", 1.35, 2), (14, "B4", .7, -6), (15.5, "G4", .32, -12),
    ]
    reply = [
        (0, "A4", 1.3), (1.5, "B4", .46, -3), (2.5, "D5", .83, 4),
        (4.5, "C#5", .36), (5, "B4", .63), (6, "F#4", 1.13, -8),
        (8, "E4", 1.02), (9.5, "C5", .44, 4), (10, "B4", .72), (11, "A4", .46, -3),
        (12.5, "F#4", .65), (14, "B3", 1.05, -12),
    ]
    line(keys, 0, call, 85)
    line(keys, 16, reply, 78)
    line(horn, 32, [(0,"E4",2.75), (3.25,"F#4",.66,-9), (4,"B4",2.55,6),
                    (7,"A4",.76), (8,"G4",1.9), (10,"E4",1.5,-3),
                    (12,"A4",2.29), (14.5,"F#4",1.13,-6),
                    (16,"B4",2.96,6), (19.25,"E5",.66),
                    (20,"D5",1.4), (21.5,"A4",1.34,-3), (23,"F#4",.61),
                    (24,"G4",2.6), (27,"A4",.81), (28,"F#4",3.06,-6)], 77)
    line(spark, 40, [(1,"B5",.55), (2.5,"E6",.49), (5.5,"D6",.54), (7,"A5",.35,-12)], 60)
    line(keys, 64, [(0,"E5",1.3), (1.5,"G5",.41,-5), (3,"D5",.49),
                    (4,"C5",1.2,5), (6,"G4",.88,-4), (7,"A4",.93),
                    (9,"B4",.6), (10.5,"E5",.45), (11,"G5",.57,-3),
                    (12,"F#5",1.14), (13.5,"D5",1.1), (15,"A4",.54,-9),
                    (16,"G4",1.14), (17.5,"E5",.43,3), (18,"B4",.98),
                    (20,"C#5",1.28), (21.5,"E5",.78), (23,"A4",.76,-5),
                    (24,"C5",1.23), (25.5,"A4",.58,-4), (26.5,"F#4",1.22),
                    (29,"B4",.84), (30.5,"F#5",.41,-7)], 80)
    line(horn, 96, [(0,"B4",1.3), (1.5,"E5",2.37,5), (4,"D5",3.04),
                    (7.25,"B4",.58), (8,"G4",2.7,-4), (11,"E4",.84,-6),
                    (12,"F#4",1.81), (14,"A4",1.51),
                    (16,"B4",3.52,8), (20,"G4",1.3), (21.5,"E4",1.42),
                    (24,"A4",2.85), (27,"C5",.64,4), (28,"B4",1.41),
                    (29.5,"D#4",1.5,-8)], 84)
    line(keys, 96, [(0,"E4",1.35), (1.5,"B4",.41,-6), (3,"G4",.84),
                    (5,"F#5",.64), (6.5,"A5",.41), (8,"B5",.83,3),
                    (9.5,"G5",.65), (10.75,"E5",.61), (12.5,"D5",.84),
                    (14,"A4",.8), (16,"G4",1.32), (18,"D5",1.01),
                    (20,"E5",1.13), (22,"B4",1.02), (26,"E5",.47),
                    (27.5,"C5",.33), (29.5,"F#4",.44), (31,"B4",.55,-10)], 75)
    line(keys, 128, [(0,"G4",1.78), (2.5,"E5",.38), (3,"D5",.41),
                     (5.5,"F#4",1.29), (8,"A4",1.23), (10,"E4",.63),
                     (12,"F#4",1.18,-4), (14,"B3",.83,-11)], 71)
    for bar, name in enumerate(progression):
        a = 4 * bar
        bass, *v = chord(harmony[name])
        section = bar // 8
        strength = (62, 73, 61, 82, 57)[section]
        for i, key in enumerate(v):
            sky.play(a + .021 * i, key, 3.87, strength - 4 * i + rng.randint(-3, 3))
        low.play(a, bass, 3.28 if bar % 4 != 3 else 2.85, strength + 7)
        if bar % 2 and section in (1, 3):
            low.play(a+3, bass+12, .76, strength - 6)
        if section in (1, 3) or 19 <= bar < 24:
            strings.play(a+.06, v[1]+12, 3.65, strength - 13)
            strings.play(a+.18, v[-1]+12, 3.53, strength - 22)
        if 3 <= bar < 32:
            order = ([0, 2, 1, 3, 2, 1], [1, 3, 2, 0, 1, 3])[bar%2]
            for j, beat in enumerate([0, 1, 1.5, 2, 3, 3.5]):
                if section in (0, 2) and j in [1, 3, 5]:
                    continue
                motion.play(a+beat+.01, v[order[j]], .42, strength + (3 if j in [0,2,4] else -16))
        if bar % 4 == 2 and bar != 10:
            spark.play(a + 1.5, v[1] + 24, .74, 59)
            spark.play(a + 3, v[-1] + 24, .61, 47)
        if bar in (7, 15, 23, 31, 35):
            air.play(a, 60, 3.98, 68 if bar != 35 else 43)
        if bar in (0, 8, 16, 24, 32):
            strike(kit, bar, 49, [0], 54, rng)
            strike(kit, bar, 36, [0], 91, rng)
        if section in (1, 3) or bar in (6, 7, 22, 23):
            strike(kit, bar, 41, [0, (1.5,-16), (3,-6)] if bar%2==0 else [0, (2.5,-21)], 81, rng)
            if bar%2:
                strike(kit, bar, 45, [1.5, (3,-12), (3.5,-6)], 68, rng)
            elif section == 3:
                strike(kit, bar, 37, [2], 64, rng)
    return s


def briefing():
    """Light, syncopated G Dorian with space left for the equipment clicks."""
    rng = Random(1198)
    s = Song("02 Signal Deck", 112, 40, -1, [
        (0,"Handshake"), (4,"Select"), (12,"Relay"), (20,"Quiet channel"),
        (24,"Network"), (32,"Coordinates"), (36,"Uplink")])
    keys = s.part("Fluid - tine keys", 4, 82, 56, 41, 21)
    bass = s.part("Pulse - round bass", 38, 100, 64, 7)
    arp = s.part("Trace - muted synth", 81, 85, 49, 22, 36)
    mallet = s.part("Quartz - mallet", 11, 93, 73, 46, 35)
    ping = s.part("Echo - glass", 8, 64, 85, 58, 54)
    pad = s.part("Backdrop", 89, 64, 67, 59)
    lead = s.part("Guidance - reed synth", 80, 73, 59, 42, 39)
    noise = s.part("Beacon wash", 96, 55, 71, 40)
    kit = s.part("Relay kit", 0, 86, 64, 16, drums=True)
    # The close electric-piano voicings leave the root to the mono bass.
    harmony = {
        "g": "G1 F3 A3 Bb3 D4", "g6":"G1 E3 Bb3 D4 G4",
        "c":"C2 E3 G3 Bb3 D4", "cf":"C2 E3 A3 Bb3 D4",
        "f":"F2 E3 A3 C4 G4", "d":"D2 F3 A3 C4 E4",
        "bb":"Bb1 F3 A3 C4 D4", "a":"A1 G3 A3 C4 E4",
        "gm":"G1 G3 Bb3 D4 A4", "sus":"D2 G3 A3 C4 D4",
    }
    changes = ("g c g6 sus   g g6 c cf bb a d sus  gm f c c bb d g6 sus  "
               "bb a c d  g g6 c cf bb a d sus  bb f c d  gm g6 c sus").split()
    first = [
        (.5,"D5",.37), (1.25,"A4",.21,-14), (1.75,"Bb4",.59), (3.25,"G4",.36),
        (4.5,"D5",.32), (5.25,"E5",.34,4), (6.5,"G5",.51), (7.5,"D5",.29,-11),
        (8.75,"C5",.54), (9.5,"G4",.41,-6), (10.75,"Bb4",.28), (11.5,"D5",.44),
        (12.25,"E5",.43,6), (13.75,"C5",.32), (15,"A4",.46,-3),
        (16,"F5",.51), (17.5,"D5",.67), (18.75,"A4",.31,-9), (19.25,"C5",.47),
        (20.5,"E5",.56), (21.75,"C5",.32,-5), (23.25,"G4",.41),
        (24,"A4",.74), (25.5,"F4",.43,-5), (26.75,"C5",.52), (27.5,"E5",.29),
        (28.75,"D5",.35,5), (29.25,"G4",.52,-7), (31,"A4",.29,-10),
    ]
    second = [
        (0,"G4",1.13), (1.5,"D5",.69), (2.5,"C5",.38,-5), (3.25,"Bb4",.55),
        (4,"A4",1.21), (5.75,"C5",.48), (6.5,"E5",.54),
        (8.5,"D5",.58), (9.5,"G4",.57,-5), (11.25,"Bb4",.27), (12,"A4",1.13),
        (13.5,"E4",.58,-6), (14.75,"G4",.65), (16.5,"F4",.72),
        (17.75,"A4",.54), (19.25,"D5",.52,4), (20.5,"F5",.78),
        (22,"E5",.54,-7), (23.25,"C5",.44), (24,"D5",1.1), (25.5,"Bb4",.71),
        (27.25,"E5",.52), (28,"C5",.85), (29.5,"A4",.54), (30.5,"G4",.75,-5),
    ]
    line(mallet, 0, first[:7], 75)
    line(mallet, 16, first, 81)
    line(lead, 48, second, 76)
    line(lead, 96, first[:15], 78)
    line(mallet, 112, first[15:], 83, shift=-16)
    line(mallet, 128, [(0,"D5",.76), (1.75,"F5",.34), (3,"A5",.45),
                      (4.5,"G5",.77), (6,"E5",.32), (6.5,"C5",.46),
                      (9,"D5",.78), (10.75,"Bb4",.48), (13.5,"A4",.54),
                      (15,"C5",.34), (16,"G4",1.2)], 76)
    for bar, name in enumerate(changes):
        a = bar * 4
        root, *v = chord(harmony[name])
        quiet = 20 <= bar < 24 or bar < 2 or bar >= 38
        chorus = 24 <= bar < 32
        end = bar in (3, 11, 19, 23, 31, 35, 39)
        if quiet or bar % 4 in (0,1):
            for i, k in enumerate(v[1:]):
                pad.play(a + .03 * i, k, 3.74, 56 + i*2)
        # Subtle strum, three alternating left-hand comping patterns.
        pattern = [(0, 2.48, 71)] if quiet else (
            [(0, .75, 78), (1.75, .39, 62), (2.5, .76, 69)],
            [(.5, .73, 68), (2.25, .34, 74), (3.25, .41, 66)],
            [(0, 1.2, 78), (1.75, .49, 68), (3, .71, 65)],
        )[bar%3]
        for beat, dur, vel in pattern:
            for i,k in enumerate(v):
                keys.play(a + beat + i*.009 + (.025 if beat%0.5 else 0), k, dur-i*.009, vel-i*3+rng.randint(-2,2))
        if name == "f":
            root -= 12
        pattern = [(0,2.71,81)] if quiet else [
            (0,.73,95), (1.25,.34,76), (1.75,.49,91), (2.75,.23,73), (3.5,.31,83)]
        for j,(beat, dur, vel) in enumerate(pattern):
            next_bass = pitch(harmony[changes[(bar+1)%len(changes)]].split()[0])
            interval = [0, 12, 0, 7, 12 if bar%2==0 else next_bass-root][j]
            if end and j in [2, 3]:
                continue
            bass.play(a + beat + (.026 if (beat*4)%2 else 0), root+interval, dur, vel)
        if bar >= 2 and not quiet:
            order = ([0,2,1,3,0,2,3,1], [3,1,0,2,1,3,2,0])[bar%2]
            for j,idx in enumerate(order):
                if end and j>3 or not chorus and j in (0,4):
                    continue
                arp.play(a + .5*j + (.067 if j%2 else .012), v[idx]+12, .185, (55,66,52,71)[j%4])
        if bar % 4 in (1, 3) or quiet:
            ping.play(a+1.5, v[3]+24, .35, 48 if quiet else 57)
            if bar%4==3:
                ping.play(a+2.75, v[1]+24, .26, 46)
        if bar in (3, 11, 23, 35):
            noise.play(a+2, 62, 1.95, 64)
        if quiet:
            strike(kit, bar, 37, [(2.5,-10)], 46, rng)
            if bar<2:
                strike(kit, bar, 42, [.5,1.5,2.5,3.5], 44, rng)
            continue
        kicks = [0, (1.75,-8)] if end else [0, (1.75,-8), (2.5,-5)] if bar%2==0 else [0, (1.5,-12), 2, (3.25,-14)]
        strike(kit, bar, 36, kicks, 88, rng, .026)
        strike(kit, bar, 37, [1,3] if not end else [1, (2.75,-18), 3.25], 77, rng, .026)
        if chorus or 12 <= bar < 20:
            strike(kit, bar, 39, [3] if bar%2 else [1,3], 64, rng)
        strike(kit,bar,42,[(j/4,(0,-21,6,-17)[j%4]) for j in range(16)
                          if (j%2==0 or j in [7,13] or chorus) and not (end and j>12)], 53, rng, .031)
        if bar%2==1 and not end:
            strike(kit, bar, 46, [3.5], 54, rng)
        if end:
            strike(kit, bar, 75, [2, (2.25,-12), (3.5,-9)], 59, rng, .026)
    return s


def battle():
    """D minor. Displaced accents over a straight grid and a half-time bridge."""
    rng = Random(8475)
    s = Song("03 Core Siege", 140, 56, -1, [
        (0,"Approach"), (8,"Contact"), (16,"Counterfire"), (24,"Fault line"),
        (32,"Second wave"), (40,"Critical mass"), (48,"Rearm")])
    low = s.part("Drive - mono synth", 39, 104, 64, 6)
    celli = s.part("Piston - spiccato celli", 45, 99, 50, 23)
    violas = s.part("Rotor - short strings", 49, 77, 81, 35)
    brass = s.part("Rampart - low brass", 61, 83, 52, 40)
    lead = s.part("Vector - synth lead", 80, 83, 69, 30, 26)
    strings = s.part("Altitude - high strings", 48, 70, 75, 60)
    arp = s.part("Current - pulse sequence", 81, 74, 39, 31, 39)
    hits = s.part("Beacon - piano", 0, 85, 74, 44, 38)
    fx = s.part("Pressure - air", 96, 79, 64, 55)
    kit = s.part("Siege drums", 0, 109, 64, 18, drums=True)
    harmony = {
        "d":"D2 D3 A3 D4 F4", "e":"D2 D3 A3 E4 F4",
        "bb":"Bb1 F3 A3 Bb3 D4", "c":"C2 G3 C4 D4 E4",
        "f":"F2 F3 A3 C4 F4", "g":"G1 D3 G3 Bb3 D4",
        "a":"A1 E3 A3 C#4 E4", "s":"A1 E3 A3 D4 E4",
        "bm":"Bb1 F3 Bb3 D4 F4", "c6":"C2 E3 G3 A3 C4",
    }
    changes = ("d d bb c d d g s  d e bb c d f g a  "
               "bm c d d bb g s a  e e bb bb f c g a  "
               "d e bb c d f g a  bm c d f bb c s a  "
               "d d c6 g d bb g a").split()
    motif = [
        (0,"D4",.73,6), (1.5,"A4",.42), (2.25,"F4",.48), (3,"E4",.39),
        (4,"D4",1.38,6), (6,"F4",.67), (7.25,"A4",.38),
        (8,"Bb4",1.24,4), (9.5,"A4",.44), (10.5,"D5",.84), (11.5,"C5",.42),
        (12,"G4",1.27), (14,"E4",.68,-5), (15,"C4",.38,-6),
        (16,"D4",1.15,6), (17.5,"A4",.4), (18.25,"F4",.48), (19,"E4",.4),
        (20,"C5",1.3,5), (21.75,"A4",.42), (22.5,"F4",.78),
        (24,"G4",.84), (25,"Bb4",.59), (26.5,"D5",.81,4),
        (28,"C#5",1.24), (29.5,"A4",.42), (30.25,"E4",.4), (31,"C#4",.58),
    ]
    counter = [
        (0,"F5",1.34), (1.75,"D5",.42), (2.5,"Bb4",.82),
        (4,"C5",1.22), (5.5,"G4",.46), (6.25,"E5",.63), (7.5,"C5",.39),
        (8,"A4",1.73,4), (10,"D5",.42), (11,"E5",.73),
        (12,"F5",.64), (13.5,"E5",.63), (14.5,"A4",.96,-6),
        (16,"Bb4",1.24), (18,"F5",.65), (19,"D5",.65),
        (20,"G4",1.21), (21.5,"D5",.85), (23,"Bb4",.72),
        (24,"A4",1.26), (26.5,"E5",.92), (28,"C#5",2.05,5),
    ]
    line(lead, 32, motif, 82)
    line(brass, 64, counter, 84, transpose=-12)
    line(lead, 128, motif[:14], 86)
    line(brass, 144, motif[14:], 91, shift=-16)
    line(lead, 160, counter[:16], 86)
    line(lead, 180, [(0,"G4",.83), (1.5,"E5",.45), (2.25,"D5",.52),
                     (3,"C5",.67), (4,"A4",1.46), (6,"D5",1.1),
                     (8,"C#5",1.47), (9.75,"A4",.54), (10.5,"E4",.73)], 81)
    line(hits, 96, [(0,"D5",1.3), (2.75,"F5",.42), (3.5,"E5",.32),
                    (5.5,"A4",.62), (7,"D5",.62), (8,"Bb4",1.34),
                    (10.5,"F5",.66), (12,"D5",1.14), (15,"A4",.75),
                    (16,"C5",1.02), (18,"A4",.77), (19,"F4",.69),
                    (20,"G4",1.2), (21.5,"E5",.41), (23.25,"D5",.54),
                    (24,"Bb4",1.1), (26,"G4",1.28), (28,"C#5",1.46)], 85)
    line(hits, 192, [(0,"F5",.64), (1.5,"E5",.48), (3,"D5",.46),
                     (6.25,"A4",.52), (8,"G4",1.4), (11,"E4",.72),
                     (12,"D4",1.3), (14.5,"Bb4",.8)], 76)
    for bar, name in enumerate(changes):
        a, part, within = bar*4, bar//8, bar%8
        root, *v = chord(harmony[name])
        quiet = part == 3
        forte = part in (2,4,5)
        fill = within == 7
        stop = bar in [7,23,31,47,55]
        if bar in [7,15,23,31,39,47,55]:
            fx.play(a, 65, 3.99, 82 if stop else 60)
        for j in (1, 3) if part != 0 or bar > 3 else (1,):
            strings.play(a+.019*j, v[j]+12, 3.78, (73 if forte else 56)-5*(j-1))
        if quiet:
            low.play(a, root, 3.46, 86)
            if within >= 4:
                for beat in [0, .75, 1.5, 2.25, 3, 3.5]:
                    celli.play(a+beat,root+12,.32,76 if beat in [0,1.5,3] else 59)
        else:
            low_pattern = [(0,.64,0),(1.5,.49,0),(2.25,.42,7),(3,.62,0)]
            if within%2 and not stop:
                low_pattern = [(0,.75,0), (1.25,.41,12), (2,.69,0), (3,.42,7), (3.5,.36,12)]
            for beat,gate,add in low_pattern:
                if stop and beat>2:
                    continue
                low.play(a+beat,root+add,gate,98 if add==0 else 77)
            for j,beat in enumerate((0, .5, .75, 1.5, 2, 2.5, 3, 3.5)):
                if stop and beat>2.25 or bar>=48 and j in (2,5):
                    continue
                key = [root+12,root+19,v[2],root+12,root+24,root+19,root+12,v[2]][j]
                celli.play(a + beat + .011, key, .29 if j in (0,3,6) else .168, [105,69,77,98,74,62,95,65][j]+rng.randint(-4,4))
            if part in (1, 2, 4, 5):
                for j,beat in enumerate([.25,.75,1.25,1.75,2.5,2.75,3.25,3.75]):
                    if stop and beat>2:
                        continue
                    violas.play(a+beat+.014,v[[3,1,2,3,2,0,1,3][j]],.169,70+(j%3)*8)
            if part in (0,1,5,6):
                for beat in [0,1.5,3] if bar%2==0 else [0]:
                    if stop and beat>2:
                        continue
                    for key in [root+12,root+19]:
                        brass.play(a+beat,key,.69 if beat==0 else .45,82 if beat==0 else 69)
        if part in (2,4,5) or bar in (2,3,6,7,29,30,49,50,51,54):
            for j in range(16):
                if j%2==0 and part!=5 or stop and j>9:
                    continue
                idx=[0,1,3,2,1,2,3,1,0,2,1,3,1,0,3,2][j]
                arp.play(a+j*.25, v[idx]+12, .134, 53+7*(j%4))
        if bar%8==0:
            strike(kit,bar,49,[0],86 if not quiet else 57,rng)
        if quiet:
            strike(kit,bar,36,[0,3] if within%2==0 else [0,1.5],81,rng)
            strike(kit,bar,37,[2],73,rng)
            if within<6:
                continue
        else:
            kick = [0, (1.5,-9), 2, (3.25,-13)] if bar%2==0 else [0,(.75,-14),(1.5,-8),2.5,3.5]
            if part in (0,6):
                kick = [0, (1.5,-8), (3,-12)]
            strike(kit,bar,36,[0,1.5] if stop else kick,105,rng)
        if part in (0,3,6):
            snare = [2]
        else:
            snare = [1,3] if within%4 != 3 else [1, (2.75,-32), 3, (3.75,-28)]
        if stop:
            snare = [1, (2.25,-30), (2.5,-15)]
        strike(kit,bar,38,snare,93 if forte else 85,rng)
        if forte:
            strike(kit,bar,39,[1] if stop else [1,3],70,rng)
        if part not in (3,6) or bar%4 > 1:
            strike(kit,bar,42,[(j/4,(0,-21,7,-12)[j%4]) for j in range(16)
                if (not j%2 or (forte and j in [5,11,13,15])) and not (stop and j>9)],59,rng)
            if within%2==0:
                strike(kit,bar,46,[1.5,3.5],62,rng)
        if not within%2 or fill:
            strike(kit,bar,41,[0, (1.5,-14)],81,rng)
        if within in (3,7):
            strike(kit,bar,45,[2,2.75,(3.25,7)],83,rng)
            strike(kit,bar,47,[(3,-5),3.5] if stop else [3.5,3.75],79,rng)
    return s


SCORES = {"menu": menu, "briefing": briefing, "battle": battle}

if __name__ == "__main__":
    import sys
    for cue in sys.argv[1:] or SCORES:
        SCORES[cue]().save(HERE / f"{cue}.mid")

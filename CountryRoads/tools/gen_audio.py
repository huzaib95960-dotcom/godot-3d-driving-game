#!/usr/bin/env python3
"""Generates all WAV sound effects used by Country Roads: Open World.

Run from the project root:  python3 tools/gen_audio.py
Outputs 16-bit mono WAV files into assets/audio/.
All loops are built from whole cycles so they loop seamlessly.
"""

import math
import os
import random
import struct
import wave

SR = 22050
OUT_DIR = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "audio")


def write_wav(name, samples):
    os.makedirs(OUT_DIR, exist_ok=True)
    path = os.path.join(OUT_DIR, name)
    with wave.open(path, "w") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(SR)
        frames = bytearray()
        for s in samples:
            s = max(-1.0, min(1.0, s))
            frames += struct.pack("<h", int(s * 32000))
        f.writeframes(bytes(frames))
    print("wrote", path, len(samples), "samples")


def saw(phase):
    return 2.0 * (phase - math.floor(phase + 0.5))


def tri(phase):
    return 2.0 * abs(2.0 * (phase - math.floor(phase + 0.5))) - 1.0


def engine_loop():
    dur = 1.0
    n = int(SR * dur)
    out = []
    rnd = random.Random(4)
    lfo_state = [0.0]
    for i in range(n):
        t = i / SR
        # 60 Hz firing fundamental + harmonics; all whole cycles over 1s.
        v = 0.55 * saw(60 * t)
        v += 0.3 * saw(120 * t + 0.25)
        v += 0.15 * saw(180 * t + 0.5)
        # Slow amplitude modulation (30 whole cycles) for rumble.
        v *= 0.8 + 0.2 * math.sin(2 * math.pi * 30 * t)
        # Light filtered noise, loop-safe via fade windows at both ends.
        noise = rnd.uniform(-1, 1)
        fade = min(1.0, i / 200.0, (n - i) / 200.0)
        lfo_state[0] = lfo_state[0] * 0.9 + noise * 0.1
        v += lfo_state[0] * 0.25 * fade
        out.append(v * 0.8)
    return out


def click():
    dur = 0.05
    n = int(SR * dur)
    return [math.sin(2 * math.pi * 1100 * i / SR) * math.exp(-i / (SR * 0.008)) * 0.7 for i in range(n)]


def tone(freq, dur, vol=0.6, shape="sine"):
    n = int(SR * dur)
    out = []
    for i in range(n):
        t = i / SR
        env = math.exp(-i / (SR * dur * 0.45))
        ph = 2 * math.pi * freq * t
        if shape == "sine":
            v = math.sin(ph)
        elif shape == "tri":
            v = tri(freq * t)
        else:
            v = saw(freq * t)
        out.append(v * env * vol)
    return out


def mix(*tracks):
    n = max(len(t) for t in tracks)
    out = [0.0] * n
    for t in tracks:
        for i, v in enumerate(t):
            out[i] += v
    return out


def concat(*parts, gap=0.0):
    out = []
    g = [0.0] * int(SR * gap)
    for i, p in enumerate(parts):
        out.extend(p)
        if i < len(parts) - 1:
            out.extend(g)
    return out


def cash():
    return mix(
        tone(1568, 0.25, 0.45),
        concat([0.0] * int(SR * 0.06), tone(2093, 0.3, 0.4)),
    )


def mission_complete():
    return concat(
        tone(523, 0.16, 0.5),
        tone(659, 0.16, 0.5),
        tone(784, 0.16, 0.5),
        tone(1047, 0.42, 0.55),
    )


def mission_fail():
    return concat(
        tone(392, 0.25, 0.5),
        tone(311, 0.45, 0.5),
    )


def horn():
    return mix(tone(400, 0.5, 0.4, "saw"), tone(505, 0.5, 0.35, "saw"))


def pickup():
    return mix(
        tone(880, 0.14, 0.4),
        concat([0.0] * int(SR * 0.05), tone(1320, 0.18, 0.4)),
    )


def main():
    write_wav("engine_loop.wav", engine_loop())
    write_wav("click.wav", click())
    write_wav("cash.wav", cash())
    write_wav("mission_complete.wav", mission_complete())
    write_wav("mission_fail.wav", mission_fail())
    write_wav("horn.wav", horn())
    write_wav("pickup.wav", pickup())


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""Makes the iPhone's sounds as listening starts and stops: two soft notes, going up or down; and
three going up once the voice model is ready after a wait.
Writes iPhone/Shared/start.wav, stop.wav and ready.wav. Run from anywhere: ./scripts/make-sounds.py"""
import math, pathlib, struct, wave

RATE = 44_100
FOLDER = pathlib.Path(__file__).resolve().parent.parent / "iPhone/Shared"


def note(pitch, start, samples, loud):
    """A soft mallet: a pure note and a quieter one an octave up, fading away."""
    first = int(start * RATE)
    for i in range(first, len(samples)):
        t = (i - first) / RATE
        rise = min(1, t / 0.006)
        samples[i] += loud * rise * (math.exp(-t * 16) * math.sin(2 * math.pi * pitch * t)
                                     + 0.25 * math.exp(-t * 30) * math.sin(4 * math.pi * pitch * t))


def sound(name, pitches):
    samples = [0.0] * int((0.25 + 0.075 * len(pitches)) * RATE)
    for index, pitch in enumerate(pitches):
        note(pitch, index * 0.075, samples, 0.22)
    # To nothing by the end, so it doesn't click.
    tail = int(0.05 * RATE)
    for i in range(tail):
        samples[-1 - i] *= i / tail
    with wave.open(str(FOLDER / f"{name}.wav"), "wb") as file:
        file.setnchannels(1)
        file.setsampwidth(2)
        file.setframerate(RATE)
        file.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, s)) * 32767)) for s in samples))


sound("start", [587.33, 880.0])  # D, then A
sound("stop", [880.0, 587.33])
sound("ready", [587.33, 739.99, 880.0])  # D, F sharp, A: done

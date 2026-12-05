#!/usr/bin/env python3
"""The timer's chime: two soft bell notes (a fifth apart, then the octave),
sine partials with an exponential decay — something you notice without it
being an alarm.   python3 chime.py OUT.wav"""
import math, struct, sys, wave

RATE = 48000

def bell(freq, start, length, amp):
    partials = [(1.0, 1.0), (2.0, 0.42), (2.76, 0.22), (5.4, 0.08)]
    out = {}
    n0, n = int(start * RATE), int(length * RATE)
    for i in range(n):
        t = i / RATE
        env = math.exp(-t * 3.2) * min(1.0, t / 0.004)
        v = sum(a * math.sin(2 * math.pi * freq * k * t) * math.exp(-t * k * 0.9) for k, a in partials)
        out[n0 + i] = v * env * amp
    return out

notes = [bell(784.0, 0.00, 1.6, 0.30), bell(1174.7, 0.22, 1.8, 0.24), bell(1568.0, 0.44, 2.0, 0.16)]
total = int(2.6 * RATE)
w = wave.open(sys.argv[1], "wb")
w.setnchannels(1); w.setsampwidth(2); w.setframerate(RATE)
frames = bytearray()
for i in range(total):
    s = sum(nd.get(i, 0.0) for nd in notes)
    frames += struct.pack("<h", int(max(-1, min(1, s)) * 32000 * 0.6))
w.writeframes(bytes(frames)); w.close()

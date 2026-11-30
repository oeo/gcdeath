"""Original background music for the GCD Goblin trailer, synthesised from
scratch (no samples, no borrowed melodies), in several styles:

    lofi       84 bpm: electric-piano chords, round bass, soft kick and brush
    ambient    no drums: slow pads, sparse plucks trailing long echoes
    tavern     100 bpm: plucked lute-like strings over a drone and frame drum
    synthwave  96 bpm: triangle bass, warm echoing arpeggios, soft drums

    write(path, seconds, style)   writes a mono 16-bit WAV that long, faded in
                                  and out

Every style is softened the same way: gentle waveforms (sine, triangle,
plucked strings), a low-pass filter over the mix, and an echo for space.
"""

import math
import random
import struct
import wave

RATE = 22050
STYLES = ("lofi", "ambient", "tavern", "synthwave")


def freq(note: float) -> float:
    return 440 * 2 ** ((note - 69) / 12)


class Mix:
    """A mono buffer that notes are added into."""

    def __init__(self, seconds: float):
        self.samples = [0.0] * int(seconds * RATE)

    def add(self, at: float, values) -> None:
        start = int(at * RATE)
        out = self.samples
        for i, v in enumerate(values):
            if start + i >= len(out):
                break
            out[start + i] += v

    def lowpass(self, cutoff: float) -> None:
        a = 1 - math.exp(-2 * math.pi * cutoff / RATE)
        y = 0.0
        for i, x in enumerate(self.samples):
            y += a * (x - y)
            self.samples[i] = y

    def echo(self, delay: float, feedback: float, wet: float) -> None:
        d = int(delay * RATE)
        out = self.samples
        tail = [0.0] * len(out)
        for i in range(d, len(out)):
            tail[i] = (out[i - d] + tail[i - d]) * feedback
        for i in range(len(out)):
            out[i] += tail[i] * wet


# instruments: each returns the samples of one note

def epiano(note: float, length: float, level: float):
    """Electric-piano: a sine with a fading bell partial."""
    f = freq(note)
    n = int(length * RATE)
    return [level * (math.sin(2 * math.pi * f * i / RATE) + 0.35 * math.sin(4 * math.pi * f * i / RATE)
                     * math.exp(-i / (RATE * 0.25))) * math.exp(-i / (RATE * 1.1)) * min(1, i / 60)
            for i in range(n)]


def sine_bass(note: float, length: float, level: float):
    f = freq(note)
    n = int(length * RATE)
    return [level * math.sin(2 * math.pi * f * i / RATE) * math.exp(-i / (RATE * 0.5)) * min(1, i / 80)
            for i in range(n)]


def triangle(phase: float) -> float:
    p = phase % 1.0
    return 4 * p - 1 if p < 0.5 else 3 - 4 * p


def tri_note(note: float, length: float, level: float, decay: float):
    f = freq(note)
    n = int(length * RATE)
    return [level * triangle(f * i / RATE) * math.exp(-i / (RATE * decay)) * min(1, i / 60) for i in range(n)]


def pad(notes, length: float, level: float):
    """A slow chord: detuned triangles swelling in and out."""
    n = int(length * RATE)
    attack, release = 0.35 * n, 0.35 * n
    voices = [(freq(note) * detune) for note in notes for detune in (0.997, 1.003)]
    out = []
    for i in range(n):
        env = min(1.0, i / attack, (n - i) / release)
        out.append(level * env * sum(triangle(f * i / RATE) for f in voices) / len(voices))
    return out


def pluck(note: float, length: float, level: float, rng: random.Random):
    """A plucked string (Karplus-Strong): a burst of noise, averaged down."""
    period = max(2, int(RATE / freq(note)))
    buffer = [rng.uniform(-1, 1) for _ in range(period)]
    n = int(length * RATE)
    out = []
    for i in range(n):
        j = i % period
        value = buffer[j]
        buffer[j] = 0.996 * 0.5 * (value + buffer[(j + 1) % period])
        out.append(level * value)
    return out


def kick(level: float):
    n = int(0.25 * RATE)
    phase = 0.0
    out = []
    for i in range(n):
        f = 45 + 70 * math.exp(-i / (RATE * 0.03))
        phase += f / RATE
        out.append(level * math.sin(2 * math.pi * phase) * math.exp(-i / (RATE * 0.08)))
    return out


def brush(level: float, length: float, rng: random.Random):
    """Soft noise, low-passed so it hisses rather than cracks."""
    n = int(length * RATE)
    y, out = 0.0, []
    for i in range(n):
        y += 0.25 * (rng.uniform(-1, 1) - y)
        out.append(level * y * math.exp(-i / (RATE * length * 0.35)))
    return out


# styles: each fills a Mix of `seconds`

def lofi(mix: Mix, seconds: float, rng: random.Random) -> None:
    beat = 60 / 84
    chords = [(57, 60, 64, 67), (53, 57, 60, 64), (48, 52, 55, 59), (55, 59, 62, 64)]
    bar = 0
    while bar * 4 * beat < seconds:
        t = bar * 4 * beat
        chord = chords[bar % 4]
        for at in (0, 2.5):
            for k, note in enumerate(chord):
                mix.add(t + at * beat + k * 0.012, epiano(note, 2.2 * beat, 0.07))
        mix.add(t, sine_bass(chord[0] - 24, 1.8 * beat, 0.30))
        mix.add(t + 2.5 * beat, sine_bass(chord[0] - 24, 1.2 * beat, 0.22))
        if bar >= 1:
            for at in (0, 2):
                mix.add(t + at * beat, kick(0.35))
            for at in (1, 3):
                mix.add(t + at * beat, brush(0.22, 0.30, rng))
            for at in range(8):
                mix.add(t + at * beat / 2 + (0.03 if at % 2 else 0), brush(0.05, 0.06, rng))
        bar += 1
    mix.lowpass(3200)
    mix.echo(beat * 0.75, 0.25, 0.25)


def ambient(mix: Mix, seconds: float, rng: random.Random) -> None:
    chords = [(57, 64, 69, 72), (53, 60, 65, 69), (48, 55, 64, 67), (55, 62, 67, 71)]
    span = 4.0
    k = 0
    while k * span < seconds:
        mix.add(k * span, pad(chords[k % 4], span * 1.25, 0.20))
        mix.add(k * span, sine_bass(chords[k % 4][0] - 24, span, 0.18))
        k += 1
    melody = [76, 72, 74, 69, 72, 67, 71, 74, 76, 79, 76, 74]
    for i, note in enumerate(melody):
        at = 1.2 + i * 2.6
        if at < seconds - 2:
            mix.add(at, tri_note(note, 1.6, 0.12, 0.45))
    mix.lowpass(2400)
    mix.echo(0.48, 0.45, 0.45)


def tavern(mix: Mix, seconds: float, rng: random.Random) -> None:
    beat = 60 / 100
    # D dorian: Dm, C, Bb, C
    chords = [(62, 65, 69), (60, 64, 67), (58, 62, 65), (60, 64, 67)]
    pattern = [0, 2, 1, 2, 0, 2, 1, 3]
    bar = 0
    while bar * 4 * beat < seconds:
        t = bar * 4 * beat
        chord = chords[bar % 4]
        for i, idx in enumerate(pattern):
            note = chord[idx % 3] + (12 if idx == 3 else 0)
            mix.add(t + i * beat / 2, pluck(note, 1.4, 0.30, rng))
        mix.add(t, tri_note(chord[0] - 24, 4 * beat, 0.16, 2.5))
        if bar >= 1:
            mix.add(t, kick(0.28))
            mix.add(t + 1.5 * beat, kick(0.18))
            mix.add(t + 2 * beat, brush(0.14, 0.25, rng))
        bar += 1
    mix.lowpass(3600)
    mix.echo(beat * 0.5, 0.22, 0.2)


def synthwave(mix: Mix, seconds: float, rng: random.Random) -> None:
    beat = 60 / 96
    chords = [(57, 60, 64), (53, 57, 60), (48, 52, 55), (55, 59, 62)]
    arp = [0, 1, 2, 1]
    bar = 0
    while bar * 4 * beat < seconds:
        t = bar * 4 * beat
        chord = chords[bar % 4]
        for i in range(8):
            mix.add(t + i * beat / 2, tri_note(chord[0] - 24 + (12 if i % 4 == 3 else 0), beat / 2, 0.20, 0.25))
        for i in range(16):
            note = chord[arp[i % 4]] + 12
            mix.add(t + i * beat / 4, tri_note(note, beat / 2, 0.07, 0.12))
        if bar >= 2:
            for at in (0, 2):
                mix.add(t + at * beat, kick(0.32))
            for at in (1, 3):
                mix.add(t + at * beat, brush(0.18, 0.28, rng))
        bar += 1
    mix.lowpass(2800)
    mix.echo(beat * 0.75, 0.35, 0.35)


def write(path: str, seconds: float, style: str) -> None:
    mix = Mix(seconds)
    globals()[style](mix, seconds, random.Random(7))
    samples = mix.samples
    peak = max(abs(s) for s in samples) or 1.0
    total = len(samples)
    fade_in, fade_out = int(0.6 * RATE), int(2.0 * RATE)
    frames = bytearray()
    for i, s in enumerate(samples):
        gain = min(1.0, i / fade_in, (total - i) / fade_out)
        frames += struct.pack("<h", int(s / peak * 0.8 * gain * 32767))
    with wave.open(path, "wb") as out:
        out.setnchannels(1)
        out.setsampwidth(2)
        out.setframerate(RATE)
        out.writeframes(bytes(frames))

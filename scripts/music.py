"""Compose the four side themes as MIDI and render them as seamless looping audio.

Each side has a calm theme for menus and the build phase and an action theme for
waves. The note data below is the source: it is written to a Standard MIDI File
per track in `assets/music/src/` and rendered to 16-bit mono WAV in
`assets/music/` with a small chiptune synth (wavetables, envelopes, noise drums).

Only the standard library is used and the output is deterministic. Tuning,
wavetables, envelopes and noise use plain IEEE arithmetic rather than libm, so
every platform writes identical bytes. Note tails and echoes wrap around the end
of the buffer, so each file loops without a gap or click.
"""

from __future__ import annotations

import math
import struct
import sys
import wave
from array import array
from collections.abc import Callable, Sequence
from dataclasses import dataclass, field
from pathlib import Path

RATE = 22050
PPQ = 480
TABLE = 2048
# Loudness of each rendered file as linear RMS: calm about -18.4 dBFS, action about
# -17.4 dBFS. Peaks are kept under -0.5 dBFS.
CALM_RMS = 0.12
ACTION_RMS = 0.135
PEAK = 0.95
DRUM_CHANNEL = 9
# Per-sample decay of a bend, so a note reaches its pitch in about half a second.
SLIDE = 1 - 1 / (0.16 * RATE)
NAMES = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
PITCH_CLASSES = ["C", "C#", "D", "Eb", "E", "F", "F#", "G", "Ab", "A", "Bb", "B"]
KICK, SNARE, HAT, LOW_TOM, MID_TOM, CRASH = 36, 38, 42, 41, 45, 49
# A heartbeat, a struck chain and a gust of wind, on the nearest General MIDI drums.
HEART, CHAIN, WIND = 35, 56, 55


def _semitone() -> float:
    """2 ** (1 / 12) as a literal, so tuning never depends on libm's pow."""
    return 1.0594630943592953


def _frequencies() -> list[float]:
    step = _semitone()
    freqs = [440.0] * 128
    for n in range(70, 128):
        freqs[n] = freqs[n - 1] * step
    for n in range(68, -1, -1):
        freqs[n] = freqs[n + 1] / step
    return freqs


FREQ = _frequencies()


def _sine(p: float) -> float:
    """Sine of one turn `p` in [0, 1) from a refined parabola, error under 0.1%."""
    if p < 0.5:
        y = 16 * p * (0.5 - p)
    else:
        q = p - 0.5
        y = -16 * q * (0.5 - q)
    return y + 0.225 * (y * abs(y) - y)


def _table(harmonics: list[tuple[int, float]]) -> list[float]:
    """A single-cycle wavetable from (harmonic, amplitude) pairs."""
    return [
        sum(amp * _sine(h * i % TABLE / TABLE) for h, amp in harmonics)
        for i in range(TABLE)
    ]


def _band(kind: str, top: int = 14) -> list[tuple[int, float]]:
    """Band-limited saw, square and triangle as harmonic lists."""
    if kind == "saw":
        return [(h, 0.6 / h) for h in range(1, top + 1)]
    if kind == "square":
        return [(h, 0.8 / h) for h in range(1, top + 1, 2)]
    return [(h, (0.8 if h % 4 == 1 else -0.8) / (h * h)) for h in range(1, 12, 2)]


def _mix(*parts: tuple[list[tuple[int, float]], float]) -> list[tuple[int, float]]:
    return [(h, amp * gain) for harmonics, gain in parts for h, amp in harmonics]


@dataclass(frozen=True)
class Voice:
    """One synth layer: a wavetable, detuned copies and an envelope.

    A plucked voice has no sustain and decays through the note. An absolute voice
    takes its phase from the loop position, so overlapping notes stay in phase and
    a note held across the loop point continues seamlessly.
    """

    harmonics: tuple[tuple[int, float], ...]
    attack: float
    decay: float = 0.0  # Time constant in seconds; 0 holds the level.
    sustain: float = 1.0
    release: float = 0.05
    cutoff: float = 1.0  # One-pole low-pass coefficient; 1 is open.
    ratios: tuple[float, ...] = (1.0,)
    vibrato: float = 0.0
    wobble: float = 5.5  # Vibrato cycles per second; slow ones sound worn out.
    bend: float = (
        0.0  # How far off pitch a note starts, as a ratio, before it slides in.
    )
    absolute: bool = False


@dataclass(frozen=True)
class Note:
    start: float  # Beats from the start of the loop.
    length: float  # Beats.
    pitch: int
    velocity: int


@dataclass
class Part:
    name: str
    instrument: str
    program: int
    gain: float
    notes: list[Note] = field(default_factory=list)
    channel: int = 0


@dataclass
class Track:
    name: str
    title: str
    bpm: int
    meter: int
    bars: int
    key: str
    sharps: int  # MIDI key signature: positive sharps, negative flats.
    minor: bool
    echoes: tuple[tuple[float, float], ...]
    parts: list[Part]
    description: str

    @property
    def beat(self) -> int:
        """Samples per beat. Tempos are chosen so this is a whole number."""
        return RATE * 60 // self.bpm

    @property
    def beats(self) -> int:
        return self.meter * self.bars

    @property
    def length(self) -> int:
        return self.beat * self.beats


def pitch(name: str) -> int:
    """MIDI number of a name such as C4, F#3 or Bb5 (C4 is 60)."""
    value = NAMES[name[0]]
    rest = name[1:]
    while rest[0] in "#b":
        value += 1 if rest[0] == "#" else -1
        rest = rest[1:]
    return 12 * (int(rest) + 1) + value


def seq(
    text: str, start: float = 0.0, velocity: int = 96, shift: int = 0
) -> list[Note]:
    """Notes from `NAME:beats` tokens; `r` is a rest and `+` joins a chord."""
    notes = []
    time = start
    for token in text.split():
        names, length = token.split(":")
        beats = float(length)
        if names != "r":
            notes.extend(
                Note(time, beats, pitch(n) + shift, velocity) for n in names.split("+")
            )
        time += beats
    return notes


def words(text: str) -> list[str]:
    return text.split()


def chords(text: str) -> list[list[int]]:
    """Bars of chord tones: bars split on `|`, tones on spaces."""
    return [[pitch(n) for n in bar.split()] for bar in text.split("|")]


def _hits(drum: int, beats: list[float], velocity: int = 100) -> list[Note]:
    return [Note(b, 0.25, drum, velocity) for b in beats]


SAW = _band("saw")
SQUARE = _band("square")
TRIANGLE = _band("triangle")
SINE = [(1, 1.0)]
INSTRUMENTS: dict[str, tuple[Voice, ...]] = {
    "harp": (
        Voice(
            tuple(_mix((TRIANGLE, 1.0), ([(2, 0.25), (3, 0.08)], 1.0))),
            attack=0.003,
            decay=0.45,
            sustain=0.0,
            release=0.6,
        ),
    ),
    "bell": (
        Voice(((1, 1.0), (2, 0.25)), attack=0.004, decay=1.3, sustain=0.0, release=1.4),
        Voice(((1, 0.3),), attack=0.002, decay=0.3, sustain=0.0, ratios=(2.76,)),
    ),
    "choir": (
        Voice(
            tuple(_mix((SAW, 0.5), (TRIANGLE, 0.5))),
            attack=0.7,
            release=0.9,
            cutoff=0.07,
            ratios=(0.9965, 1.0035),
            absolute=True,
        ),
    ),
    "soft_bass": (
        Voice(tuple(TRIANGLE), attack=0.02, decay=1.2, sustain=0.6, release=0.25),
    ),
    "brass": (
        Voice(
            tuple(_mix((SAW, 0.8), (SQUARE, 0.25))),
            attack=0.025,
            decay=0.35,
            sustain=0.7,
            release=0.09,
            cutoff=0.3,
            ratios=(1.0, 1.004),
            vibrato=0.004,
        ),
    ),
    "stab": (
        Voice(
            tuple(_mix((SQUARE, 0.6), (SAW, 0.4))),
            attack=0.002,
            decay=0.12,
            sustain=0.0,
            release=0.05,
            cutoff=0.4,
        ),
    ),
    "march_bass": (
        Voice(
            tuple(_mix((TRIANGLE, 1.0), (SQUARE, 0.12))),
            attack=0.004,
            decay=0.25,
            sustain=0.5,
            release=0.05,
        ),
    ),
    # The dark side. Every voice is detuned, bent or inharmonic, and none is shared
    # with the light side.
    "broken_box": (
        Voice(
            ((1, 1.0), (3, 0.12)),
            attack=0.002,
            decay=0.9,
            sustain=0.0,
            release=1.1,
            ratios=(1.0, 1.012),
            vibrato=0.013,
            wobble=1.1,
        ),
        Voice(((1, 0.18),), attack=0.001, decay=0.12, sustain=0.0, ratios=(5.04,)),
    ),
    "ghost": (
        Voice(
            ((1, 0.8), (2, 0.35), (3, 0.3), (4, 0.12), (6, 0.05)),
            attack=0.8,
            release=1.3,
            ratios=(0.991, 1.0, 1.008),
            vibrato=0.012,
            wobble=4.3,
            bend=-0.06,
        ),
    ),
    "murk": (
        Voice(
            tuple(SAW),
            attack=1.4,
            release=1.4,
            cutoff=0.09,
            ratios=(0.992, 1.0, 1.007),
            absolute=True,
        ),
    ),
    # A church bell: the minor third in its partials is what makes it toll.
    "knell": (
        Voice(((1, 0.7),), attack=0.004, decay=2.4, sustain=0.0, ratios=(1.0, 1.004)),
        Voice(((1, 0.5),), attack=0.003, decay=1.5, sustain=0.0, ratios=(2.0, 2.39)),
        Voice(((1, 0.3),), attack=0.002, decay=0.7, sustain=0.0, ratios=(3.01, 4.17)),
        Voice(((1, 0.2),), attack=0.001, decay=0.2, sustain=0.0, ratios=(5.43,)),
    ),
    "growl": (
        Voice(
            tuple(_mix((SAW, 0.7), (SQUARE, 0.4))),
            attack=0.006,
            decay=0.22,
            sustain=0.45,
            release=0.06,
            cutoff=0.2,
            ratios=(1.0, 1.013),
        ),
    ),
    "chant": (
        Voice(
            tuple(_mix((SAW, 0.6), ([(3, 0.25), (4, 0.3), (5, 0.2)], 1.0))),
            attack=0.05,
            decay=0.6,
            sustain=0.7,
            release=0.25,
            cutoff=0.22,
            ratios=(0.992, 1.0, 1.009),
            vibrato=0.006,
            wobble=4.7,
            bend=-0.03,
        ),
    ),
    "shriek": (
        Voice(
            tuple(SAW),
            attack=0.008,
            decay=0.14,
            sustain=0.3,
            release=0.09,
            cutoff=0.5,
            ratios=(0.987, 1.0, 1.014),
            vibrato=0.02,
            wobble=9.0,
            bend=0.05,
        ),
    ),
    "wail": (
        Voice(
            ((1, 1.0), (2, 0.3), (3, 0.12)),
            attack=0.12,
            release=0.35,
            vibrato=0.02,
            wobble=5.9,
            bend=-0.11,
        ),
    ),
}
WAVETABLES = {
    name: [_table(list(v.harmonics)) for v in voices]
    for name, voices in INSTRUMENTS.items()
}


def _render_voice(
    voice: Voice, table: list[float], freq: float, n: int, start: int, loop: int
) -> list[float]:
    attack = max(1, round(voice.attack * RATE))
    release = max(1, round(voice.release * RATE))
    total = n + release
    step = 1.0 - 1.0 / (voice.decay * RATE) if voice.decay else 1.0
    out = [0.0] * total
    for ratio in voice.ratios:
        if voice.absolute:
            # Whole cycles per loop, so the phase is a function of loop position.
            cycles = round(freq * ratio * loop / RATE)
            phase = (start * cycles % loop) * TABLE / loop
            inc = cycles * TABLE / loop
        else:
            phase = 0.0
            inc = freq * ratio * TABLE / RATE
        level = 1.0
        low = 0.0
        vib = 0.0
        slide = voice.bend
        for i in range(total):
            env = (
                i / attack
                if i < attack
                else voice.sustain + (1 - voice.sustain) * level
            )
            if i >= attack:
                level *= step
            if i >= n:
                env *= 1 - (i - n) / release
            x = table[int(phase)]
            if voice.cutoff < 1:
                low += voice.cutoff * (x - low)
                x = low
            out[i] += env * x
            if voice.vibrato:
                vib += voice.wobble / RATE
                depth = voice.vibrato * min(1.0, i / (0.3 * RATE))
                phase += inc * (1 + depth * _sine(vib % 1.0) + slide)
                slide *= SLIDE
            else:
                phase += inc
            if phase >= TABLE:
                phase -= TABLE
    return out


class _Noise:
    """A fixed-seed linear congruential generator in [-1, 1)."""

    def __init__(self, seed: int) -> None:
        self.state = seed

    def __call__(self) -> float:
        self.state = (self.state * 1103515245 + 12345) & 0x7FFFFFFF
        return self.state / 1073741824.0 - 1.0


def _wind() -> list[float]:
    """Six seconds of wind: noise through a narrow filter that rises and falls."""
    noise = _Noise(WIND * 7919)
    n = 6 * RATE
    out = []
    low = 0.0
    band = 0.0
    for i in range(n):
        t = i / n
        swell = 4 * t * (1 - t)
        center = 330 + 420 * swell + 130 * _sine(t * 3.7 % 1.0)
        tune = 6.2832 * center / RATE
        low += tune * band
        band += tune * (noise() - low - 0.11 * band)
        out.append(0.35 * swell * swell * band)
    return out


def _chain() -> list[float]:
    """An iron clank: partials with no common pitch, with a rattle at the front."""
    noise = _Noise(CHAIN * 7919)
    out = []
    phases = [0.0] * 5
    amp = 1.0
    rattle = 1.0
    for i in range(round(0.55 * RATE)):
        x = 0.0
        for k, freq in enumerate((417.0, 613.0, 1033.0, 1571.0, 2287.0)):
            phases[k] = (phases[k] + freq / RATE) % 1.0
            x += 0.24 * _sine(phases[k])
        amp *= 1 - 1 / (0.13 * RATE)
        rattle *= 1 - 1 / (0.02 * RATE)
        out.append(min(1.0, i / 12) * (amp * x + 0.4 * rattle * noise()))
    return out


def _drum(kind: int) -> list[float]:
    """Synthesize one drum hit. Each drum has its own fixed noise seed."""
    if kind == WIND:
        return _wind()
    if kind == CHAIN:
        return _chain()
    noise = _Noise(kind * 7919)
    seconds = {
        KICK: 0.3,
        HEART: 0.35,
        SNARE: 0.22,
        HAT: 0.07,
        LOW_TOM: 0.5,
        MID_TOM: 0.4,
    }
    n = round(seconds.get(kind, 1.4) * RATE)
    out = []
    phase = 0.0
    sweep = 1.0
    amp = 1.0
    low = 0.0
    tone = {
        KICK: (45, 110, 0.12),
        HEART: (62, 60, 0.1),
        LOW_TOM: (70, 30, 0.22),
        MID_TOM: (105, 40, 0.18),
    }
    decay = {SNARE: 0.06, HAT: 0.018, CRASH: 0.45}
    for i in range(n):
        ramp = min(1.0, i / 22)
        if kind in tone:
            base, drop, tau = tone[kind]
            phase = (phase + (base + drop * sweep) / RATE) % 1.0
            sweep *= 1 - 1 / (0.035 * RATE)
            amp *= 1 - 1 / (tau * RATE)
            x = _sine(phase) + (0.15 * noise() * sweep if kind != KICK else 0.0)
        else:
            amp *= 1 - 1 / (decay[kind] * RATE)
            white = noise()
            low += (0.5 if kind == SNARE else 0.25) * (white - low)
            x = white - low if kind != SNARE else low
            if kind == SNARE:
                phase = (phase + 185 / RATE) % 1.0
                x = 0.8 * x + 0.5 * _sine(phase) * amp
        out.append(ramp * amp * x)
    return out


def _add(buffer: list[float], samples: list[float], start: int, gain: float) -> None:
    """Add samples into the loop buffer, wrapping tails to the start."""
    size = len(buffer)
    pos = start % size
    done = 0
    while done < len(samples):
        count = min(len(samples) - done, size - pos)
        chunk = samples[done : done + count]
        buffer[pos : pos + count] = [
            b + gain * s for b, s in zip(buffer[pos : pos + count], chunk, strict=True)
        ]
        done += count
        pos = 0


def render(track: Track) -> list[float]:
    """Mix a track into one loop of float samples at its loudness, peaking under PEAK."""
    size = track.length
    buffer = [0.0] * size
    cache: dict[tuple[str, int, int], list[list[float]]] = {}
    for part in track.parts:
        voices = INSTRUMENTS.get(part.instrument, ())
        tables = WAVETABLES.get(part.instrument, [])
        for note in part.notes:
            start = round(note.start * track.beat)
            n = round(note.length * track.beat)
            gain = part.gain * note.velocity / 127
            key = (part.instrument, note.pitch, n)
            absolute = any(v.absolute for v in voices)
            layers = None if absolute else cache.get(key)
            if layers is None:
                if part.channel == DRUM_CHANNEL:
                    layers = [_drum(note.pitch)]
                else:
                    layers = [
                        _render_voice(v, t, FREQ[note.pitch], n, start, size)
                        for v, t in zip(voices, tables, strict=True)
                    ]
                if not absolute:
                    cache[key] = layers
            for layer in layers:
                _add(buffer, layer, start, gain)
    dry = list(buffer)
    for delay, level in track.echoes:
        shift = round(delay * track.beat)
        _add(buffer, dry[-shift:] + dry[:-shift], 0, level)
    mean = sum(buffer) / size
    centred = [s - mean for s in buffer]
    peak = max(abs(s) for s in centred)
    rms = math.sqrt(sum(s * s for s in centred) / size)
    target = ACTION_RMS if track.name.endswith("action") else CALM_RMS
    scale = min(target / rms, PEAK / peak)
    return [s * scale for s in centred]


def pcm(samples: list[float]) -> bytes:
    data = array("h", (round(s * 32767) for s in samples))
    if sys.byteorder == "big":
        data.byteswap()
    return data.tobytes()


def _vlq(value: int) -> bytes:
    out = [value & 0x7F]
    value >>= 7
    while value:
        out.append(0x80 | (value & 0x7F))
        value >>= 7
    return bytes(reversed(out))


def _chunk(events: list[tuple[int, int, bytes]], end: int) -> bytes:
    data = bytearray()
    now = 0
    for tick, _order, payload in sorted(events, key=lambda e: (e[0], e[1])):
        data += _vlq(tick - now) + payload
        now = tick
    data += _vlq(end - now) + b"\xff\x2f\x00"
    return b"MTrk" + struct.pack(">I", len(data)) + bytes(data)


def _meta(kind: int, payload: bytes) -> bytes:
    return bytes([0xFF, kind]) + _vlq(len(payload)) + payload


def midi(track: Track) -> bytes:
    """A format 1 Standard MIDI File: a conductor track then one track per part."""
    end = track.beats * PPQ
    tempo = round(60_000_000 / track.bpm).to_bytes(3, "big")
    conductor = [
        (0, 0, _meta(0x03, track.title.encode())),
        (0, 1, _meta(0x51, tempo)),
        (0, 2, _meta(0x58, bytes([track.meter, 2, 24, 8]))),
        (0, 3, _meta(0x59, struct.pack(">bB", track.sharps, int(track.minor)))),
        (0, 4, _meta(0x06, b"loopStart")),
        (end, 5, _meta(0x06, b"loopEnd")),
    ]
    chunks = [_chunk(conductor, end)]
    for part in track.parts:
        ch = part.channel
        events = [
            (0, 0, _meta(0x03, part.name.encode())),
            (0, 1, bytes([0xC0 | ch, part.program])),
        ]
        for note in part.notes:
            on = round(note.start * PPQ)
            off = round((note.start + note.length) * PPQ)
            events.append((on, 3, bytes([0x90 | ch, note.pitch, note.velocity])))
            events.append((off, 2, bytes([0x80 | ch, note.pitch, 0])))
        chunks.append(_chunk(events, end))
    header = b"MThd" + struct.pack(">IHHH", 6, 1, len(chunks), PPQ)
    return header + b"".join(chunks)


def _arpeggio(bars: list[list[int]], order: list[int], step: float, meter: int) -> list:
    notes = []
    for b, tones in enumerate(bars):
        for i, index in enumerate(order):
            notes.append(Note(b * meter + i * step, step, tones[index], 84))
    return notes


def light_calm() -> Track:
    harp = chords(
        "D3 A3 D4 F#4 A4 | B2 G3 D4 G4 B4 | E3 B3 D4 G4 B4 | A2 E3 A3 C#4 E4 |"
        "B2 F#3 B3 D4 F#4 | F#2 C#3 F#3 A3 C#4 | G2 D3 G3 B3 D4 | F#2 D3 A3 D4 F#4 |"
        "E3 B3 E4 G4 B4 | B2 F#3 B3 D4 F#4 | G2 D3 G3 B3 D4 | A2 E3 A3 D4 E4"
    )
    arp = _arpeggio(harp, [0, 1, 2, 3, 4, 3, 2, 1], 0.5, 4)
    # The last bar resolves the suspension: D4 falls to C#4 for the second half.
    arp = [
        Note(n.start, n.length, 61, n.velocity)
        if n.start >= 46 and n.pitch == 62
        else n
        for n in arp
    ]
    pad = [
        Note(b * 4, 4, tone, 70) for b, tones in enumerate(harp) for tone in tones[1:4]
    ]
    roots = words("D2 B1 E2 A1 B1 F#2 G1 F#1 E2 B1 G1 A1")
    bass = [Note(b * 4, 4, pitch(r), 80) for b, r in enumerate(roots)]
    melody = seq(
        "F#5:1.5 E5:0.5 D5:1 A4:1 B4:2 D5:1 G5:1 F#5:1 E5:1 D5:1 B4:1 C#5:2 E5:2 "
        "D5:1.5 F#5:0.5 B5:2 A5:1.5 F#5:0.5 C#5:2 D5:1 G5:1 B5:1 A5:1 F#5:3 r:1 "
        "G5:1.5 F#5:0.5 E5:1 B4:1 D5:2 F#5:2 E5:1 D5:1 B4:1 D5:1 E5:2 C#5:1 r:1",
        velocity=90,
    )
    return Track(
        "light_calm",
        "Lightwell at Dawn",
        84,
        4,
        12,
        "D major",
        2,
        False,
        ((0.75, 0.28), (1.5, 0.14)),
        [
            Part("Bell melody", "bell", 14, 0.55, melody),
            Part("Harp", "harp", 46, 0.42, arp),
            Part("Choir pad", "choir", 52, 0.2, pad),
            Part("Bass", "soft_bass", 32, 0.32, bass),
        ],
        "Serene and hopeful: a slow bell melody over rolling harp arpeggios, "
        "a soft choir pad and a sustained bass, with a gentle echo.",
    )


def light_action() -> Track:
    names = words("C Ab Bb C F Dm G G Am F C G Ab Bb C G")
    triads = {
        "C": "G3 C4 E4",
        "Ab": "Ab3 C4 Eb4",
        "Bb": "Bb3 D4 F4",
        "F": "A3 C4 F4",
        "Dm": "A3 D4 F4",
        "G": "G3 B3 D4",
        "Am": "A3 C4 E4",
    }
    roots = words("C2 Ab1 Bb1 C2 F2 D2 G1 G1 A1 F1 C2 G1 Ab1 Bb1 C2 G1")
    stabs = []
    bass = []
    for b, (name, root) in enumerate(zip(names, roots, strict=True)):
        for beat in (0.5, 1.5, 2.5, 3.5):
            stabs += seq(f"{triads[name].replace(' ', '+')}:0.25", b * 4 + beat, 88)
        low = pitch(root)
        for i, offset in enumerate([0, 0, 12, 0, 0, 0, 12, 7]):
            bass.append(
                Note(b * 4 + i * 0.5, 0.45, low + offset, 100 if i % 2 else 112)
            )
    drums = []
    for b in range(16):
        bar = b * 4
        drums += _hits(KICK, [bar, bar + 2], 118)
        drums += _hits(SNARE, [bar + 1, bar + 3], 96)
        drums += _hits(HAT, [bar + i * 0.5 for i in range(8)], 60)
        if b % 4 == 3:
            drums += _hits(SNARE, [bar + 2.5 + i * 0.25 for i in range(6)], 76)
        if b % 4 == 0:
            drums += _hits(LOW_TOM, [bar], 110)
        if b % 8 == 0:
            drums += _hits(CRASH, [bar], 90)
    lead = seq(
        "G4:1 C5:0.75 C5:0.25 C5:1 E5:1 Eb5:1.5 C5:0.5 Ab4:2 "
        "D5:1 F5:0.75 D5:0.25 Bb4:1 D5:1 E5:2 G5:2 "
        "A5:1.5 G5:0.5 F5:1 C5:1 D5:1 F5:1 A5:1 F5:1 G5:1.5 F5:0.5 E5:1 D5:1 "
        "D5:2 G4:1 B4:1 "
        "C5:1 E5:0.75 E5:0.25 E5:1 A5:1 A5:1.5 G5:0.5 F5:1 C5:1 "
        "E5:1 G5:0.75 G5:0.25 G5:1 C6:1 B5:1.5 A5:0.5 G5:1 D5:1 "
        "C6:1.5 Bb5:0.5 Ab5:1 Eb5:1 D6:1.5 C6:0.5 Bb5:2 C6:2 G5:1 E5:1 "
        "G5:1 F5:1 E5:0.5 D5:0.5 B4:1",
        velocity=104,
    )
    return Track(
        "light_action",
        "Banner of the Radiant Order",
        126,
        4,
        16,
        "C major",
        0,
        False,
        ((0.75, 0.12),),
        [
            Part("Brass lead", "brass", 56, 0.4, lead),
            Part("Brass stabs", "stab", 61, 0.16, stabs),
            Part("Bass", "march_bass", 33, 0.42, bass),
            Part("Drums", "drums", 0, 0.5, drums, DRUM_CHANNEL),
        ],
        "A heroic march: a brass-like lead with dotted rhythms over offbeat "
        "stabs, an octave-jumping bass, march snare rolls, timpani and crashes.",
    )


def dark_calm() -> Track:
    # The drone sinks a semitone in the middle of the loop and climbs back.
    murk = (
        seq("E2+B2:12", 0, 76)
        + seq("E2+Bb2:6 Eb2+Bb2:6", 12, 76)
        + seq("E2+B2:12", 24, 76)
    )
    # A nursery tune that hesitates, lands on wrong notes and winds down.
    box = seq(
        "E5:1 G5:1 B5:1 Bb5:2 r:1 E5:1 G5:1 B5:1.25 C6:0.75 B5:0.5 r:1.5 "
        "F5:1 E5:1 Eb5:1 E5:2 r:1 A5:1 Ab5:1 Eb5:1.25 r:2.75 "
        "E5:1 G5:1 B5:1 F6:1.5 r:1.5 E5:1.25 Eb5:1.5 r:0.25 Bb4:2 r:1",
        velocity=86,
        shift=12,
    )
    # Two voices that keep a tritone or a semitone between them.
    ghosts = seq("r:3 B4:3 C5:3 B4:3 r:3 Bb4:3 B4:3 A4:3 r:3 F5:3 E5:3 Eb5:3", 0, 74)
    ghosts += seq("r:3 G4:3 F#4:3 G4:3 r:3 E4:3 F4:3 Eb4:3 r:3 B4:3 Bb4:3 A4:3", 0, 66)
    knell = seq("E3:4", 0, 92) + seq("Bb2:4", 18, 84) + seq("Eb3:4", 30, 64)
    # The heart stops for a moment when the drone returns, then starts again.
    heart = []
    for i in range(24):
        beat = i * 1.5
        if not 22 <= beat < 28:
            heart += _hits(HEART, [beat], 104) + _hits(HEART, [beat + 0.32], 74)
    wind = _hits(WIND, [5, 21], 100) + _hits(WIND, [13, 29.5], 66)
    return Track(
        "dark_calm",
        "Lullaby of the Soul Crucible",
        60,
        3,
        12,
        "E minor with a flat fifth",
        1,
        True,
        ((0.75, 0.32), (1.5, 0.2), (2.25, 0.1)),
        [
            Part("Broken music box", "broken_box", 10, 0.3, box),
            Part("Ghosts", "ghost", 91, 0.13, ghosts),
            Part("Murk", "murk", 89, 0.26, murk),
            Part("Knell", "knell", 14, 0.36, knell),
            Part("Heart and wind", "drums", 0, 0.6, heart + wind, DRUM_CHANNEL),
        ],
        "Haunted and nearly empty: a worn-out music box that forgets its lullaby, "
        "moaning voices a tritone apart, wind, a tolling bell and a heartbeat that "
        "stops and starts again.",
    )


def dark_action() -> Track:
    # Five beats to the bar, so the march limps.
    roots = words("D2 D2 D2 D2 F2 F2 Ab1 Ab1 D2 D2 Eb2 C#2")
    growl = []
    chant = []
    drums = _hits(WIND, [0, 28], 80)
    for b, root in enumerate(roots):
        bar = b * 5
        low = pitch(root)
        for i, offset in enumerate([0, 0, 1, 0, 6, 0, 1, 0, -1, 0]):
            accent = 112 if i in (0, 4, 6) else 88
            growl.append(Note(bar + i * 0.5, 0.42, low + offset, accent))
        if b >= 2:
            for beat, length in ((0, 1.4), (1.5, 0.45), (3, 1.8)):
                chant += [
                    Note(bar + beat, length, low + 12 + tone, 82) for tone in (0, 3, 7)
                ]
        drums += _hits(KICK, [bar, bar + 1.5, bar + 3], 122)
        drums += _hits(HEART, [bar + 0.3, bar + 3.3], 90)
        drums += _hits(CHAIN, [bar + 2, bar + 4], 84 if b % 2 else 66)
        if b >= 4:
            drums += _hits(HAT, [bar + i * 0.5 for i in range(10)], 46)
        if b % 4 == 3:
            drums += _hits(LOW_TOM, [bar + 3 + i * 0.25 for i in range(8)], 104)
            drums += _hits(MID_TOM, [bar + 3.5, bar + 4.5], 92)
        if b in (4, 8):
            drums += _hits(CRASH, [bar], 88)
    # Semitone clusters stab out of the end of every second bar.
    shriek = []
    for bar in (1, 3, 5, 7, 9, 11):
        for i, velocity in enumerate((104, 92, 98, 84)):
            shriek += seq("A5+Bb5+E6:0.3", bar * 5 + 3 + i * 0.5, velocity)
    # The music box from the calm theme comes back, still wrong.
    box = seq("D5:0.5 F5:0.5 A5:0.5 Ab5:1.5 r:7", 0, 92, 12)
    box += seq("D5:0.5 F5:0.5 A5:0.5 Bb5:1.5 r:7", 10, 92, 12)
    wail = seq(
        "C5:2 Db5:1 C5:2 Ab5:3 G5:2 Eb5:2 E5:1 Eb5:2 B5:3 Bb5:1 r:1 "
        "A5:2 Bb5:1 A5:2 Ab5:3 F5:2 Gb5:2 F5:1 Eb5:2 E5:2 Eb5:1 C#5:2",
        start=20,
        velocity=96,
    )
    knell = seq("D3:4", 0, 96) + seq("Ab2:4", 30, 92) + seq("D3:4", 40, 92)
    return Track(
        "dark_action",
        "Siege of the Shadow Covenant",
        105,
        5,
        12,
        "D minor with a flat fifth",
        -1,
        True,
        ((0.75, 0.16), (1.5, 0.07)),
        [
            Part("Wail", "wail", 91, 0.24, wail),
            Part("Shriek", "shriek", 48, 0.1, shriek),
            Part("Broken music box", "broken_box", 10, 0.24, box),
            Part("Chant", "chant", 52, 0.13, chant),
            Part("Growl", "growl", 38, 0.34, growl),
            Part("Knell", "knell", 14, 0.3, knell),
            Part("Drums and chains", "drums", 0, 0.5, drums, DRUM_CHANNEL),
        ],
        "A limping march in five: a growling bass that circles the tritone, low "
        "chanting in parallel minor chords, dragged chains, shrieking semitone "
        "clusters and a wailing lead.",
    )


TRACKS: list[Callable[[], Track]] = [light_calm, light_action, dark_calm, dark_action]

# Krumhansl-Kessler key profiles, starting from the tonic.
MAJOR = [6.35, 2.23, 3.48, 2.33, 4.38, 4.09, 2.52, 5.19, 2.39, 3.66, 2.29, 2.88]
MINOR = [6.33, 2.68, 3.52, 5.38, 2.60, 3.53, 2.54, 4.75, 3.98, 2.69, 3.34, 3.17]


def estimate_key(track: Track) -> str:
    """The best-matching major or minor key for the pitched notes, by duration."""
    weight = [0.0] * 12
    for part in track.parts:
        if part.channel != DRUM_CHANNEL:
            for note in part.notes:
                weight[note.pitch % 12] += note.length
    best = (-2.0, "")
    for tonic in range(12):
        for profile, mode in ((MAJOR, "major"), (MINOR, "minor")):
            ref = [profile[(pc - tonic) % 12] for pc in range(12)]
            best = max(
                best, (_correlation(weight, ref), f"{PITCH_CLASSES[tonic]} {mode}")
            )
    return best[1]


def _correlation(a: list[float], b: list[float]) -> float:
    ma = sum(a) / len(a)
    mb = sum(b) / len(b)
    num = sum((x - ma) * (y - mb) for x, y in zip(a, b, strict=True))
    den = math.sqrt(sum((x - ma) ** 2 for x in a) * sum((y - mb) ** 2 for y in b))
    return num / den


def summary(track: Track, samples: list[float]) -> str:
    peak = max(abs(s) for s in samples)
    rms = math.sqrt(sum(s * s for s in samples) / len(samples))
    return (
        f"{track.name}: {track.bpm} bpm {track.meter}/4, {track.key} "
        f"(profile match {estimate_key(track)}), {track.bars} bars, "
        f"{track.length / RATE:.2f} s loop, peak {20 * math.log10(peak):.1f} dBFS, "
        f"RMS {20 * math.log10(rms):.1f} dBFS"
    )


def write(root: Path, names: Sequence[str] = ()) -> list[Path]:
    """Write the MIDI and WAV of the named tracks, or of all, and return the paths."""
    tracks = {track.name: track for track in (build() for build in TRACKS)}
    music = root / "assets" / "music"
    (music / "src").mkdir(parents=True, exist_ok=True)
    written = []
    for name in names or tracks:
        track = tracks[name]
        mid = music / "src" / f"{track.name}.mid"
        mid.write_bytes(midi(track))
        samples = render(track)
        wav = music / f"{track.name}.wav"
        with wave.open(str(wav), "wb") as audio:
            audio.setparams((1, 2, RATE, 0, "NONE", ""))
            audio.writeframes(pcm(samples))
        print(summary(track, samples))
        written += [mid, wav]
    return written


if __name__ == "__main__":
    write(Path.cwd(), sys.argv[1:])

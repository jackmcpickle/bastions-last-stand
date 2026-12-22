"""Synthesize the story comics' sound effects and voice blips. Run from repo root.

A voice is one short tone per few letters, like an old role-playing game. The player
shifts its pitch a little for each letter, so no speech is recorded or synthesized.
"""

import math
import wave
from collections.abc import Callable
from random import Random

RATE = 22050
Wave = Callable[[float], float]


def save(name: str, seconds: float, sound: Wave, level: float = 100) -> None:
    """Write eight-bit mono. `sound` gives -1 to 1 for a time in seconds."""
    count = int(RATE * seconds)
    count += count % 2  # RIFF chunks are word-aligned
    samples = bytearray()
    for i in range(count):
        edge = min(1.0, i / 40, (count - i) / 120)
        value = max(-1.0, min(1.0, sound(i / RATE))) * edge
        samples.append(int(128 + level * value))
    with wave.open(f"assets/audio/{name}.wav", "wb") as audio:
        audio.setparams((1, 1, RATE, 0, "NONE", ""))
        audio.writeframes(samples)


def noise(seed: int, smooth: float) -> Wave:
    """Repeatable hiss. A higher `smooth` keeps only its low rumble."""
    rng = Random(seed)
    grain = [0.0]
    for _ in range(RATE * 2):
        grain.append(grain[-1] * smooth + rng.uniform(-1, 1) * (1 - smooth))
    top = max(abs(value) for value in grain)
    return lambda t: grain[int(t * RATE)] / top


def slide(t: float) -> float:
    """A panel rushing in."""
    swell = math.sin(min(t / 0.24, 1.0) * math.pi) ** 2
    return HISS(t) * swell * 0.55


def impact(t: float) -> float:
    """A panel landing: a falling thud under a burst of rubble."""
    pitch = 34 * t + 9 * (1 - math.exp(-t * 14))
    thud = math.sin(math.tau * pitch) * math.exp(-t * 4.2)
    return thud * 0.85 + RUMBLE(t) * math.exp(-t * 7) * 0.7


def horn(t: float) -> float:
    """A war horn over the hill: a low fifth that swells, sags and dies away."""
    swell = min(1.0, t / 0.22) * min(1.0, (1.5 - t) / 0.55)
    bend = t + 0.004 * math.sin(math.tau * 5 * t) * min(t, 0.6)
    tone = 0.0
    for hz, share in ((87.3, 1.0), (130.8, 0.7)):
        for harmonic in range(1, 7):
            tone += share / harmonic * math.sin(math.tau * hz * harmonic * bend)
    return tone * swell * 0.36


def voice(hz: float, seconds: float, buzz: float, growl: float) -> Wave:
    """One letter. `buzz` adds a reedy edge and `growl` a rough flutter."""

    def sound(t: float) -> float:
        phase = math.tau * hz * t
        tone = math.sin(phase) + buzz * math.sin(3 * phase) / 2
        tone += buzz * math.sin(2 * phase) / 2
        flutter = 1 - growl * (0.5 + 0.5 * math.sin(math.tau * 47 * t))
        return tone * flutter * (1 - t / seconds) ** 1.3 * 0.6

    return sound


HISS = noise(4, 0.55)
RUMBLE = noise(9, 0.93)

save("comic_slide", 0.24, slide)
save("comic_impact", 0.8, impact)
save("comic_horn", 1.5, horn)
save("voice_caption", 0.035, voice(330, 0.036, 0.0, 0.0), 40)
save("voice_wren", 0.055, voice(262, 0.056, 0.8, 0.25), 85)
save("voice_vesper", 0.095, voice(104, 0.096, 1.0, 0.7), 110)
save("voice_sable", 0.07, voice(172, 0.071, 0.9, 0.45), 95)

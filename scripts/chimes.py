"""Synthesize short 8-bit UI cues using the standard library."""

import math
import wave

for name, notes in {
    "build": [440, 660],
    "start": [294, 440, 587],
    "win": [392, 494, 587, 784, 988, 1175],
    "loss": [392, 311, 262, 196],
}.items():
    duration = 0.065 if name == "build" else 0.14
    count = int(22050 * duration)
    samples = bytearray()
    for hz in notes:
        for i in range(count):
            env = min(1, i / 60) * (1 - i / count) ** 1.6
            phase = math.tau * hz * i / 22050
            samples.append(
                int(128 + env * (55 * math.sin(phase) + 15 * math.sin(3 * phase)))
            )
    # RIFF chunks are word-aligned. Pad odd 8-bit sample counts with silence.
    if len(samples) % 2:
        samples.append(128)
    with wave.open(f"assets/audio/{name}.wav", "wb") as audio:
        audio.setparams((1, 1, 22050, 0, "NONE", ""))
        audio.writeframes(samples)

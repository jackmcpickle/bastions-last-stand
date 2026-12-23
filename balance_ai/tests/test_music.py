"""Tests for scripts/music.py, the side music generator."""

import importlib.util
import multiprocessing
import struct
import sys
import wave
from array import array
from concurrent.futures import ProcessPoolExecutor
from itertools import pairwise
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[2]
SPEC = importlib.util.spec_from_file_location("music", ROOT / "scripts" / "music.py")
assert SPEC and SPEC.loader
music = importlib.util.module_from_spec(SPEC)
sys.modules[SPEC.name] = music  # Dataclasses look up their module while loading.
SPEC.loader.exec_module(music)
NAMES = ["light_calm", "light_action", "dark_calm", "dark_action"]


def _write_twice(first: Path, second: Path, name: str) -> None:
    music.write(first, [name])
    music.write(second, [name])


@pytest.fixture(scope="module")
def renders(tmp_path_factory: pytest.TempPathFactory) -> tuple[Path, Path]:
    """Every track rendered twice in a row by one process per track."""
    first = tmp_path_factory.mktemp("first")
    second = tmp_path_factory.mktemp("second")
    spawn = multiprocessing.get_context("spawn")
    with ProcessPoolExecutor(len(NAMES), mp_context=spawn) as pool:
        for job in [pool.submit(_write_twice, first, second, name) for name in NAMES]:
            job.result()
    return first / "assets" / "music", second / "assets" / "music"


@pytest.fixture(scope="module")
def rendered(renders: tuple[Path, Path]) -> Path:
    return renders[0]


def _chunks(data: bytes) -> list[tuple[bytes, bytes]]:
    chunks = []
    pos = 0
    while pos < len(data):
        kind, size = struct.unpack(">4sI", data[pos : pos + 8])
        chunks.append((kind, data[pos + 8 : pos + 8 + size]))
        pos += 8 + size
    assert pos == len(data), "chunk lengths cover the file exactly"
    return chunks


def _samples(path: Path) -> tuple[tuple[int, int, int], array]:
    """(rate, channels, sample width) and the 16-bit samples of a WAV file."""
    with wave.open(str(path), "rb") as audio:
        params = (audio.getframerate(), audio.getnchannels(), audio.getsampwidth())
        return params, array("h", audio.readframes(audio.getnframes()))


def test_generator_is_deterministic(renders: tuple[Path, Path]) -> None:
    rendered, second = renders
    files = sorted(p.relative_to(rendered) for p in rendered.rglob("*.*"))
    assert len(files) == 8
    for name in files:
        assert (rendered / name).read_bytes() == (second / name).read_bytes(), name


def test_checked_in_files_match_the_generator(rendered: Path) -> None:
    for name in NAMES:
        for rel in (f"{name}.wav", f"src/{name}.mid"):
            checked_in = ROOT / "assets" / "music" / rel
            assert checked_in.read_bytes() == (rendered / rel).read_bytes(), rel


def test_midi_files_are_valid_standard_midi(rendered: Path) -> None:
    for build in music.TRACKS:
        track = build()
        chunks = _chunks((rendered / "src" / f"{track.name}.mid").read_bytes())
        kind, header = chunks[0]
        assert kind == b"MThd"
        fmt, count, division = struct.unpack(">HHH", header)
        assert (fmt, division) == (1, music.PPQ)
        assert count == len(chunks) - 1 == len(track.parts) + 1
        assert all(kind == b"MTrk" for kind, _ in chunks[1:])
        assert all(body.endswith(b"\xff\x2f\x00") for _, body in chunks[1:])
        conductor = chunks[1][1]
        tempo = conductor.index(b"\xff\x51\x03") + 3
        micros = int.from_bytes(conductor[tempo : tempo + 3], "big")
        assert micros == round(60_000_000 / track.bpm)
        notes = sum(
            body.count(bytes([0x90 | p.channel]))
            for p, (_, body) in zip(track.parts, chunks[2:], strict=True)
        )
        assert notes >= sum(len(p.notes) for p in track.parts)


def test_rendered_files_have_the_loop_length_and_format(rendered: Path) -> None:
    total = 0
    for build in music.TRACKS:
        track = build()
        path = rendered / f"{track.name}.wav"
        params, data = _samples(path)
        assert params == (22050, 1, 2)
        assert len(data) == track.length == track.beat * track.meter * track.bars
        assert 30 <= len(data) / 22050 <= 60
        total += path.stat().st_size
    assert total < 6_000_000


def test_rendered_files_loop_seamlessly_without_clipping(rendered: Path) -> None:
    for name in NAMES:
        _, data = _samples(rendered / f"{name}.wav")
        steps = sorted(abs(b - a) for a, b in pairwise(data))
        typical = steps[len(steps) * 99 // 100]
        assert abs(data[0] - data[-1]) <= typical, f"{name} clicks at the loop point"
        assert abs(sum(data) / len(data)) < 50, f"{name} has a DC offset"
        assert max(abs(s) for s in data) < 32000, f"{name} clips"
        head = sum(data[:2205]) / 2205
        tail = sum(data[-2205:]) / 2205
        assert abs(head - tail) < 1500, f"{name} jumps in level at the loop point"


def test_tracks_differ_in_tempo_and_mode() -> None:
    tracks = {t.name: t for t in (build() for build in music.TRACKS)}
    assert len({t.bpm for t in tracks.values()}) == 4
    for name in ("light_calm", "dark_calm"):
        action = tracks[name.replace("calm", "action")]
        assert action.bpm >= tracks[name].bpm * 1.4, "action is clearly faster"
    assert music.estimate_key(tracks["light_calm"]) == "D major"
    assert music.estimate_key(tracks["light_action"]) == "C major"
    # The flat fifth and semitone clashes blur the mode, but E stays home.
    assert music.estimate_key(tracks["dark_calm"]).startswith("E ")
    assert music.estimate_key(tracks["dark_action"]) == "D minor"


def _harsh_share(track) -> float:
    """Share of sounding note pairs a semitone, a tritone or a major seventh apart."""
    notes = [
        note
        for part in track.parts
        if part.channel != music.DRUM_CHANNEL
        for note in part.notes
    ]
    harsh = total = 0
    for step in range(track.meter * track.bars * 8):
        now = step / 8 + 0.01
        held = sorted({n.pitch for n in notes if n.start <= now < n.start + n.length})
        gaps = [(b - a) % 12 for i, a in enumerate(held) for b in held[i + 1 :]]
        harsh += sum(gap in (1, 6, 11) for gap in gaps)
        total += len(gaps)
    return harsh / total


def test_dark_tracks_are_harsher_than_light_ones_and_share_no_instrument() -> None:
    tracks = {t.name: t for t in (build() for build in music.TRACKS)}

    def instruments(side: str) -> set[str]:
        return {
            part.instrument
            for name, track in tracks.items()
            if name.startswith(side)
            for part in track.parts
            if part.channel != music.DRUM_CHANNEL
        }

    assert not instruments("light") & instruments("dark")
    for name in ("light_calm", "light_action"):
        dark = _harsh_share(tracks[name.replace("light", "dark")])
        assert dark > 0.15, f"{name} has an unsettling dark twin"
        assert _harsh_share(tracks[name]) < 0.02, f"{name} stays bright"


def test_pitch_names_and_sequences() -> None:
    assert music.pitch("C4") == 60
    assert music.pitch("F#3") == 54
    assert music.pitch("Bb5") == 82
    notes = music.seq("C4+E4:1 r:0.5 G4:0.5", start=2)
    assert [(n.start, n.length, n.pitch) for n in notes] == [
        (2, 1, 60),
        (2, 1, 64),
        (3.5, 0.5, 67),
    ]
    assert abs(music.FREQ[69] - 440) < 1e-9
    assert abs(music.FREQ[81] - 880) < 1e-9

"""Makes the sounds of the results screen: the score, coins, gems and XP. All of them are in G major.

They are meant to be warm and short: a punch and wooden mallets, with little above 2000 Hz. No glitter.

    uv run --no-project --with numpy python tools/sounds/reward_sounds.py

Writes into sounds/. The game raises the pitch of coin and xp_orb itself, see RisingSoundPlayer.
"""
import wave
from pathlib import Path

import numpy as np

RATE = 44100
OUT = Path(__file__).resolve().parents[2] / "sounds"
G4 = 391.995
random = np.random.default_rng(7)


def note(semitones):
    """Frequency of a note, counted from the G above middle C."""
    return G4 * 2 ** (semitones / 12)


def time(length):
    return np.arange(int(length * RATE)) / RATE


def ring(frequency, partials, length, attack=0.001):
    """Partials as (frequency factor, loudness, time to fade to a third)."""
    t = time(length)
    sound = sum(a * np.sin(2 * np.pi * frequency * f * t) * np.exp(-t / d) for f, a, d in partials)
    return sound * np.minimum(t / attack, 1.0)


def mallet(frequency, length=0.8, fade=0.2):
    # The partials of a wooden bar, with the soft knock of the mallet.
    sound = ring(frequency, [(1, 1, fade), (2, 0.4, fade * 0.6), (3.93, 0.16, fade * 0.25), (9.2, 0.03, fade * 0.08)], length, 0.002)
    return mix(length, (0, 1, sound), (0, 0.35, knock()))


def knock(length=0.05):
    return ring(420, [(1, 0.7, 0.012), (1.7, 0.5, 0.008), (2.6, 0.3, 0.005)], length)


def coin(frequency, length=0.22):
    # Metal, but dull and heavy instead of ringing.
    return ring(frequency, [(1, 1, 0.055), (2.76, 0.22, 0.025), (5.4, 0.05, 0.01)], length)


def brass(frequency, length, attack=0.03, release=0.25):
    t = time(length)
    sound = np.zeros(len(t))
    for n in range(1, 11):
        # Rolls off the high end, which keeps it round.
        loudness = n**-1.25 / (1 + (frequency * n / 1700) ** 3)
        sound += loudness * np.sin(2 * np.pi * frequency * n * t * (1 + 0.0007 * (n % 3 - 1)))
    return sound * np.minimum(t / attack, 1) * np.clip((length - t) / release, 0, 1) * (0.75 + 0.25 * np.exp(-t / 0.15))


def thump(length=0.4, start=300, end=62):
    # Starts high enough to be heard on the speaker of a phone.
    t = time(length)
    frequency = end + (start - end) * np.exp(-t / 0.04)
    return np.sin(2 * np.pi * np.cumsum(frequency) / RATE) * np.exp(-t / 0.11) * np.minimum(t / 0.002, 1)


def whoop(length, start=220, end=780):
    t = time(length)
    frequency = start * (end / start) ** (t / length)
    phase = 2 * np.pi * np.cumsum(frequency) / RATE
    return (np.sin(phase) + 0.3 * np.sin(2 * phase)) * np.sin(np.pi * t / length) ** 0.7


def strum(notes, spacing, loudness=0.7, start=0.0, length=0.9, fade=0.22):
    """Mallets one after another, as parts for mix()."""
    return [(start + i * spacing, loudness, mallet(note(n), length, fade)) for i, n in enumerate(notes)]


def chord(notes, start, loudness, length, attack=0.015, release=0.3):
    return [(start, loudness / len(notes), brass(note(n), length, attack, release)) for n in notes]


def mix(length, *parts):
    """Parts as (start time, loudness, sound)."""
    sound = np.zeros(int(length * RATE))
    for start, loudness, part in parts:
        first = int(start * RATE)
        part = part[: len(sound) - first]
        sound[first : first + len(part)] += loudness * part
    return sound


def room(sound, amount, fade=0.09):
    tail = random.normal(size=int(fade * 4 * RATE)) * np.exp(-time(fade * 4) / fade)
    tail = np.convolve(tail, np.ones(24) / 24, "same")
    size = len(sound) + len(tail)
    echo = np.fft.irfft(np.fft.rfft(sound, size) * np.fft.rfft(tail, size), size)[: len(sound)]
    return sound + echo / (np.abs(echo).max() + 1e-9) * np.abs(sound).max() * amount


def save(name, sound, loudness):
    """Loudness is that of the loudest 50 ms, in dB. Peaks are rounded off."""
    window = int(0.05 * RATE)
    power = np.convolve(sound**2, np.ones(window) / window, "valid").max()
    sound = sound * 10 ** (loudness / 20) / np.sqrt(power)
    sound = np.tanh(sound * 1.05) / 1.05
    end = int(0.02 * RATE)
    sound[-end:] *= np.linspace(1, 0, end)
    with wave.open(str(OUT / f"{name}.wav"), "wb") as file:
        file.setnchannels(1)
        file.setsampwidth(2)
        file.setframerate(RATE)
        file.writeframes((np.clip(sound, -1, 1) * 32767).astype(np.int16).tobytes())
    print(f"{name:12s}{len(sound) / RATE:5.2f}s  peak {20 * np.log10(np.abs(sound).max()):5.1f} dB")


def main():
    # The score goes up. Every one has more notes and more weight than the one before it.
    save("score_1", room(mix(0.5, *strum([-5], 0, 0.9), (0, 0.4, thump())), 0.12), -10.5)
    save("score_2", room(mix(0.6, *strum([-5, 0], 0.05), (0, 0.5, thump())), 0.12), -10.5)
    save("score_3", room(mix(0.7, *strum([-5, 0, 4], 0.045), (0, 0.6, thump())), 0.14), -10)
    save("score_4", room(mix(0.8, *strum([-5, 0, 4, 7], 0.042), *chord([-5, 0, 4], 0, 0.5, 0.45), (0, 0.7, thump())), 0.14), -10)
    save("score_5", room(mix(0.9, *strum([0, 4, 7, 12], 0.04), *chord([-5, 0, 4], 0, 0.8, 0.5), (0, 0.8, thump())), 0.16), -9.5)
    save("score_6", room(mix(1.0, *strum([0, 4, 7, 12, 16], 0.038), *chord([-5, 0, 4, 7], 0, 1.2, 0.65), (0, 0.9, thump())), 0.16), -9)
    # Nothing but bullseyes: two hits, the second one higher.
    second = 0.24
    first_hit = [*strum([-5, 0, 4, 7], 0.035), *chord([-5, 0, 4], 0, 1.1, 0.24, 0.01, 0.06), (0, 0.8, thump())]
    second_hit = [*strum([4, 7, 12, 16], 0.03, 0.8, second, 1.2, 0.32), (second, 1.2, thump(0.5))]
    second_chord = chord([-5, 0, 4, 7, 12], second, 2.2, 1.0, 0.012, 0.6)
    save("score_7", room(mix(1.6, *first_hit, *second_hit, *second_chord), 0.2), -8)

    # Tricks multiply the points 0.14 s after the start. A ricochet knocks on stone twice before that, and
    # spin winds up.
    land = 0.14
    stone = ring(note(5), [(1, 1, 0.03), (2.3, 0.5, 0.018), (3.9, 0.2, 0.01)], 0.15)
    hit = [*strum([0, 4, 7, 12], 0.015, 0.7, land, 0.9, 0.26), *chord([-5, 0, 4, 7], land, 1.5, 0.55), (land, 1.2, thump())]
    save("ricochet", room(mix(1.0, (0, 0.6, stone), (0.07, 0.9, stone), *hit), 0.16), -12)
    save("spin", room(mix(1.0, (0, 0.9, whoop(land + 0.03)), *hit), 0.16), -12)

    # One coin drops into the bag.
    save("coin", mix(0.24, (0, 1, coin(note(10))), (0.022, 0.6, coin(note(17), 0.2)), (0, 0.7, knock())), -14)

    # A bullseye turns into a gem: a deep hit that opens up into a wide chord.
    hit = [*strum([-5, 0, 7, 12, 16], 0.03, 0.7, 0, 1.1, 0.34), (0, 1.1, thump(0.5))]
    save("gem", room(mix(1.2, *hit, *chord([-5, 0, 4, 7], 0, 1.2, 0.8, 0.05, 0.5)), 0.2), -10)

    # The gem drops into the bag.
    save("gem_drop", room(mix(0.6, (0, 0.8, thump()), *strum([0, 7], 0.03, 0.8)), 0.15), -11)

    # One bit of XP flows into the bar. Soft, because there are many of them.
    save("xp_orb", ring(note(0), [(1, 1, 0.07), (2, 0.3, 0.04)], 0.25, 0.004), -17)

    # The bar bursts, and the level lands 0.18 s later.
    land = 0.18
    save("level_up", room(mix(1.4, *strum([-5, 0, 4], 0.06, 0.6), *strum([0, 4, 7, 12], 0.02, 0.7, land, 1.1, 0.32),
        *chord([-12, 0, 4, 7], land, 1.8, 0.85, 0.012, 0.45), (land, 1.3, thump(0.5))), 0.2), -8)

    # A short fanfare for a new rank: three calls, then a wide chord 0.4 s after the start.
    land = 0.4
    calls = [(start, 0.8, brass(note(n), 0.13, 0.012, 0.05)) for start, n in [(0, -5), (0.13, -5), (0.26, -1)]]
    save("rank_up", room(mix(2.4, *calls, *chord([-12, -5, 0, 4, 7, 12], land, 3.4, 1.7, 0.02, 0.9),
        *strum([0, 4, 7, 12], 0.05, 0.6, land, 1.3, 0.35), (land, 2.2, thump(0.6))), 0.22, 0.14), -8)


main()

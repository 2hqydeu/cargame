# Synthesized car sounds, written as 16-bit mono WAVs in SoundArt/out/ for upload as Audio.
#   skid.wav: a tire squeal loop (a wandering tone with two overtones over hissy
#   rubber noise), crossfaded end to start so it loops without a click.
# Run with Blender's Python (it has numpy):
#   "C:/Program Files/Blender Foundation/Blender 5.2/5.2/python/bin/python.exe" SoundArt/build_car_sounds.py
import os, wave
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "out")
RATE = 44100
rng = np.random.default_rng(11)


def smooth_noise(n, points, spread):
    """A slow random wander: random values at `points` spots, eased between."""
    knots = rng.uniform(-spread, spread, points + 1)
    x = np.linspace(0, points, n)
    i = np.floor(x).astype(int)
    t = x - i
    t = t * t * (3 - 2 * t)
    return knots[np.minimum(i, points)] * (1 - t) + knots[np.minimum(i + 1, points)] * t


def band_noise(n, lo, hi):
    spec = np.fft.rfft(rng.standard_normal(n))
    f = np.fft.rfftfreq(n, 1 / RATE)
    spec[(f < lo) | (f > hi)] = 0
    out = np.fft.irfft(spec, n)
    return out / np.max(np.abs(out))


def loopable(x, fade):
    """Crossfade the tail into the head so the end runs straight into the start."""
    f = int(fade * RATE)
    head, body, tail = x[:f], x[f:-f], x[-f:]
    ramp = np.linspace(0, 1, f)
    return np.concatenate([tail * (1 - ramp) + head * ramp, body])


def skid(seconds=7.0):
    """Version two: the first (2.2 s, a bright steady squeal) was "a little loud and
    repetitive". Longer, lower, a wandering pitch that swells and fades, and more of the
    rubber's hiss and rumble than the tone."""
    n = int(seconds * RATE)
    f0 = 620 * (1 + smooth_noise(n, 14, 0.09) + smooth_noise(n, 70, 0.012))
    phase = 2 * np.pi * np.cumsum(f0) / RATE
    tone = np.sin(phase) + 0.22 * np.sin(2 * phase + 0.4) + 0.05 * np.sin(3 * phase + 1.1)
    swell = 0.55 + 0.45 * (0.5 + 0.5 * smooth_noise(n, 18, 1.0))
    tone *= swell
    hiss = band_noise(n, 900, 4200) * (0.75 + 0.25 * smooth_noise(n, 50, 1.0))
    rumble = band_noise(n, 70, 320) * (0.8 + 0.2 * smooth_noise(n, 25, 1.0))
    x = 0.45 * tone / np.max(np.abs(tone)) + 0.33 * hiss + 0.22 * rumble
    return loopable(x, 0.6)


def write(name, x):
    os.makedirs(OUT, exist_ok=True)
    x = x / np.max(np.abs(x)) * 0.7  # (-3 dB peak)
    data = (x * 32767).astype(np.int16)
    path = os.path.join(OUT, name)
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(data.tobytes())
    print("wrote", path, round(len(x) / RATE, 2), "s")


if __name__ == "__main__":
    write("skid.wav", skid())

"""Voice and music together: the music steps back under the voice, then the whole is set to -16 LUFS with peaks under -1.5 dBTP. -> out/mix.wav"""
import os, re, subprocess
import numpy as np, soundfile as sf
from scipy.ndimage import maximum_filter1d, uniform_filter1d
from scipy.signal import butter, sosfiltfilt, sosfilt
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "out"); SR = 48000
def lufs(f): return float(re.findall(r"I:\s+(-?[\d.]+) LUFS", subprocess.run(["ffmpeg", "-hide_banner", "-i", f, "-af", "ebur128=peak=true", "-f", "null", "-"], capture_output=True, text=True).stderr)[-1])
v, _ = sf.read(OUT + "/narration.wav"); m, _ = sf.read(OUT + "/music.wav"); n = max(len(v), len(m)); v = np.pad(v, (0, n - len(v))); m = np.pad(m, ((0, n - len(m)), (0, 0)))
v = sosfilt(butter(2, 75, "high", fs=SR, output="sos"), v); v *= 10 ** ((-17.5 - lufs(OUT + "/narration.wav")) / 20)
# The orchestra's real range is far wider than a film can use: bring its slow level two thirds of the way to one loudness.
e = np.sqrt(np.maximum(sosfiltfilt(butter(1, .12, fs=SR, output="sos"), (m ** 2).mean(1)), 1e-9)); m = m * np.minimum((10 ** (-17 / 20) / e) ** .68, 10 ** (25 / 20))[:, None]
talk = uniform_filter1d(np.abs(v), 2400) > .006; k = np.zeros(n); hold = int(.8 * SR); idx = maximum_filter1d(talk.astype(np.uint8), 2 * hold) > 0; k = sosfiltfilt(butter(1, 1.1, fs=SR, output="sos"), idx.astype(float)).clip(0, 1)
mid = sosfiltfilt(butter(1, [900, 4200], "band", fs=SR, output="sos"), m, axis=0); m = (m - mid * (.38 * k)[:, None]) * (10 ** (-7.0 * k / 20))[:, None]
# the last chord sinks to silence with the picture
f = np.ones(n); a, b = n - int(6.2 * SR), n - int(.35 * SR); f[a:b] = np.cos(np.linspace(0, np.pi / 2, b - a)) ** 2; f[b:] = 0; m = m * f[:, None]
x = m + v[:, None] * .98; sf.write(OUT + "/mix_raw.wav", x, SR, subtype="FLOAT"); x *= 10 ** ((-16 - lufs(OUT + "/mix_raw.wav")) / 20)
sf.write(OUT + "/mix_raw.wav", x, SR, subtype="FLOAT"); subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", OUT + "/mix_raw.wav", "-af", "aresample=192000,alimiter=limit=0.82:attack=4:release=90:level=false,aresample=48000", "-c:a", "pcm_s24le", OUT + "/mix.wav"], check=True)
x, _ = sf.read(OUT + "/mix.wav"); r = [round(20 * np.log10(np.sqrt((x[i * SR:(i + 1) * SR] ** 2).mean()) + 1e-9)) for i in range(int(n / SR))]
print(subprocess.run(["ffmpeg", "-hide_banner", "-i", OUT + "/mix.wav", "-af", "ebur128=peak=true", "-f", "null", "-"], capture_output=True, text=True).stderr[-420:]); print("level each second:", *r); r = lambda q: round(20 * np.log10(np.sqrt((m[q] ** 2).mean())), 1); print("music alone, dB:", r(k < .1)); print("voice over music while speaking, dB:", round(20 * np.log10(np.sqrt((v[k > .9] ** 2).mean()) / np.sqrt((m[k > .9] ** 2).mean())), 1))

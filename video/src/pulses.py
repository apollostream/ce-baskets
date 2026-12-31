"""How crisp the voice's pulses are: the depth of the beat at the speaker's own pitch in the 1.5 to 5 kHz band, median over voiced frames.
Time-stretching or a tight echo smears the pulses and lowers it.   pulses.py FILE ..."""
import sys, numpy as np, soundfile as sf
from scipy.signal import butter, hilbert, sosfiltfilt
def crisp(x, sr=48000):
    b = np.abs(hilbert(sosfiltfilt(butter(4, [1500, 5000], "band", fs=sr, output="sos"), x))); lo = sosfiltfilt(butter(4, [70, 900], "band", fs=sr, output="sos"), x); n = int(.05 * sr); r = []
    lev = [np.sqrt((x[i:i + n] ** 2).mean()) for i in range(0, len(x) - n, n // 2)]; gate = np.percentile(lev, 45)
    for j, i in enumerate(range(0, len(x) - n, n // 2)):
        if lev[j] < gate: continue
        s = lo[i:i + n] - lo[i:i + n].mean(); a = np.correlate(s, s, "full")[n - 1:]; k = np.arange(int(sr / 280), int(sr / 75)); p = k[np.argmax(a[k])]
        if a[p] < .55 * a[0]: continue
        e = b[i:i + n]; w = np.hanning(n); f = np.arange(n) / sr; r.append(2 * abs((e * w * np.exp(-2j * np.pi * f * sr / p)).sum()) / (e * w).sum())
    return float(np.median(r))
if __name__ == "__main__":
    for f in sys.argv[1:]: x, sr = sf.read(f); print(f.split("/")[-1], round(crisp(x if x.ndim == 1 else x.mean(1), sr), 3))

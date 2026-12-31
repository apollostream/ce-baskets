"""Choose the takes, time every word, place the lines, and write the film's one clock.
    $WR/out/venv/bin/python video/src/timing.py        (needs faster-whisper with base.en)
Writes out/timing.json, out/timing.js, out/narration.wav and compared-with-whom.srt. Lines without a take get an estimated length."""
import difflib, glob, json, os, re, subprocess, sys
import numpy as np, soundfile as sf
HERE = os.path.dirname(os.path.abspath(__file__)); OUT = os.path.join(HERE, "..", "out"); SR = 48000
LINES = json.load(open(os.path.join(HERE, "narration.json")))["lines"]
# Silence before each line, in seconds.
GAP = dict(n01=3.4, n02=.75, n03=1.0, n04=1.5, n05=3.1, n06=.9, n07=1.4, n08=2.3, n09=1.2, n10=2.4, n11=2.0, n12=3.1, n13=1.8, n14=.8, n15=1.3, n16=2.0, n17=1.9, n18=1.2, n19=1.9, n20=.9, n21=2.1, n22=1.3)
TAIL = 12.4
CHOSEN = json.load(open(os.path.join(HERE, "takes.json"))) if os.path.exists(os.path.join(HERE, "takes.json")) else {}
NUM = {"4360": "four thousand three hundred and sixty", "110000": "a hundred and ten thousand", "69800": "sixty nine thousand eight hundred", "35000": "thirty five thousand", "91000": "ninety one thousand", "60000": "sixty thousand", "720": "seven hundred and twenty", "7800": "seventy eight hundred", "32nd": "thirty second", "77th": "seventy seventh", "57th": "fifty seventh", "2": "two", "3": "three", "100": "a hundred"}
def norm(s):
    s = s.lower().replace(",", "").replace("$", "").replace("-", " ").replace("’", "'"); s = " ".join(NUM.get(re.sub(r"[^a-z0-9]", "", w), re.sub(r"[^a-z0-9']", "", w)) for w in s.split())
    return [w for w in s.split() if w and w not in ("dollars", "and", "a", "one")]
_m = None
def audio(fp):
    from scipy.signal import resample_poly
    return resample_poly(sf.read(fp)[0], 1, 3).astype(np.float32)
def hear(fp):
    r = []
    for w, a, b in listen(fp): # "$110" ",000" is one number
        if r and (re.match(r"^,\d", w) or re.match(r"^-[a-z]", w)): r[-1] = [r[-1][0] + w, r[-1][1], b]
        else: r.append([w, a, b])
    return [q for q in r if re.search(r"[A-Za-z0-9]", q[0])]
def listen(fp):
    global _m; c = fp + ".json"
    if os.path.exists(c): return json.load(open(c))
    if _m is None:
        from faster_whisper import WhisperModel; _m = WhisperModel("base.en", device="cpu", compute_type="int8", cpu_threads=2)
    seg, _ = _m.transcribe(audio(fp), word_timestamps=True, beam_size=5); r = [[w.word.strip(), w.start, w.end] for s in seg for w in s.words]; json.dump(r, open(c, "w")); return r
def trimmed(x):
    e = np.convolve(np.abs(x), np.ones(480) / 480, "same"); k = np.where(e > .006)[0]; a, b = max(0, k[0] - 1400), min(len(x), k[-1] + 5000); return a, b
def words(text, heard, a, n): # give each written word a time from the heard ones
    w = text.replace("...", " ").split(); keys = [norm(q) or [q.lower()] for q in w]; flat = [(i, z) for i, k in enumerate(keys) for z in k]; hk = [(j, z) for j, h in enumerate(heard) for z in (norm(h[0]) or [h[0].lower()])]
    t = [None] * len(w)
    for tag, i1, i2, j1, j2 in difflib.SequenceMatcher(None, [z for _, z in flat], [z for _, z in hk], autojunk=False).get_opcodes():
        if tag == "equal":
            for d in range(i2 - i1):
                i, j = flat[i1 + d][0], hk[j1 + d][0]; same = [q for q in hk if q[0] == j]; f = [q for q, _ in enumerate(hk) if hk[q][0] == j].index(j1 + d) / len(same); s = heard[j][1] + f * (heard[j][2] - heard[j][1])
                if t[i] is None: t[i] = s
    known = [(i, s) for i, s in enumerate(t) if s is not None] or [(0, a / SR)]; xs = [k[0] for k in known]; ys = [k[1] for k in known]
    if xs[0] != 0: xs, ys = [0] + xs, [a / SR] + ys
    if xs[-1] != len(w) - 1: xs, ys = xs + [len(w)], ys + [n / SR]
    return [[q, float(np.interp(i, xs, ys))] for i, q in enumerate(w)]
lines, t, parts, report = {}, 0.0, [], []
def eased(fp, text):
    """A copy of the take slowed by at most 9%, when it was read faster than 16.6 characters a second. Pitch and voice stay as they are."""
    x, sr = sf.read(fp); a, b = trimmed(x); r = max(.917, min(1, 16.6 / (len(text) / ((b - a) / SR)))); os.makedirs(OUT + "/voice/eased", exist_ok=True); q = f"{OUT}/voice/eased/{os.path.basename(fp)}"
    if not os.path.exists(q): subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", fp, "-af", f"rubberband=tempo={r:.4f}:formant=preserved:pitchq=quality", "-ar", str(SR), q], check=True)
    return q
for l in LINES:
    fps = sorted(glob.glob(f"{OUT}/voice/takes/{l['id']}_s7.wav"), key=lambda f: int(re.search(r"_s(\d+)", f)[1])); best = None
    for fp in fps:
        fp = eased(fp, l['text']); x, sr = sf.read(fp); h = hear(fp); r = difflib.SequenceMatcher(None, norm(l["text"]), norm(" ".join(q[0] for q in h)), autojunk=False).ratio(); a, b = trimmed(x); gaps = max([h[i + 1][1] - h[i][2] for i in range(len(h) - 1)] or [0])
        d = (b - a) / SR; rate = len(l["text"]) / d; report.append((l["id"], os.path.basename(fp), round(r, 3), round(d, 2), round(rate, 1), round(gaps, 2), " ".join(q[0] for q in h)))
        if CHOSEN.get(l["id"]): score = 9 if f"_s{CHOSEN[l['id']]}." in fp else 0
        else: score = r - .02 * abs(rate - 14.5) / 4
        if best is None or score > best[0]: best = (score, fp, x, h, a, b)
    t += GAP[l["id"]]
    if best: _, fp, x, h, a, b = best; w = [[q, s - a / SR + t] for q, s in words(l["text"], h, a, b)]; d = (b - a) / SR; pre = min(a, 9000); parts.append((t - pre / SR, x[a - pre:b])) # soft first consonants (S, F) begin before the level rises
    else: fp, d = None, len(l["text"]) / 14.8; q = l["text"].replace("...", " ").split(); w = [[z, t + d * len(" ".join(q[:i])) / len(l["text"])] for i, z in enumerate(q)]
    lines[l["id"]] = dict(start=round(t, 3), end=round(t + d, 3), text=l["text"], take=fp and os.path.basename(fp), words=[[z, round(s, 3)] for z, s in w]); t += d
D = dict(duration=round(t + TAIL, 2), lines=lines); json.dump(D, open(OUT + "/timing.json", "w"), indent=1); open(OUT + "/timing.js", "w").write("const TIMING=" + json.dumps(D) + ";")
v = np.zeros(int((D["duration"]) * SR) + 1)
for s, x in parts: i = int(s * SR); n = min(len(x), len(v) - i); f = np.ones(len(x)); f[:240] = np.linspace(0, 1, 240); f[-2400:] = np.linspace(1, 0, 2400); v[i:i + n] += (x * f)[:n]
sf.write(OUT + "/narration.wav", v, SR, subtype="PCM_24")
def clock(s): return f"{int(s // 3600):02d}:{int(s % 3600 // 60):02d}:{int(s % 60):02d},{int(round(s % 1 * 1000)) % 1000:03d}"
cues = []
for l in lines.values(): # captions of one sentence or two short lines
    cur = []
    for i, (w, s) in enumerate(l["words"]):
        cur.append((w, s)); n = " ".join(q for q, _ in cur); last = i == len(l["words"]) - 1
        if last or (re.search(r"[.?!]$", w) and len(n) > 24) or (len(n) > 56 and w.endswith((",", ":"))) or len(n) > 74: cues.append([cur[0][1], l["end"] + .25 if last else l["words"][i + 1][1] - .03, n]); cur = []
open(os.path.join(HERE, "..", "compared-with-whom.srt"), "w").write("\n".join(f"{i}\n{clock(a)} --> {clock(b)}\n{x}\n" for i, (a, b, x) in enumerate(cues, 1)))
for r in report: print(*r, sep=" | ")
print("duration", D["duration"], "recorded", len(parts), "of", len(LINES))

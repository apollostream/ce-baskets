"""The score, for the orchestra sampler of the "What Remains" film (WR: that film's folder). Every section is cut to the picture's own cue times.
    python3 video/render.py moments video/out/moments.json;  $WR/out/venv/bin/python video/src/score.py     -> out/music.wav"""
import json, os, shutil, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); OUT = os.path.join(HERE, "..", "out"); WR = os.environ["WR"]; sys.path.insert(0, WR + "/src/music")
import orchestra
CACHE = os.path.join(OUT, "music_cache"); os.makedirs(CACHE, exist_ok=True)
for f in ("registry.json", "belief_trims.json"):
    if not os.path.exists(f"{CACHE}/{f}"): shutil.copy(f"{WR}/out/music/cache/{f}", f"{CACHE}/{f}")
orchestra.CACHE = CACHE
import soundfile as sf
T = json.load(open(OUT + "/moments.json")); C = json.load(open(OUT + "/timing.json")); L = C["lines"]; END = C["duration"]
o = orchestra.Orchestra(sr=48000, seed=20261231); rng = np.random.default_rng(31)
def n(i, p, t, d, v, a="sus", **k):
    if t >= END - .05: return
    lo, hi = o.range(i, a)
    while lo is not None and p < lo: p += 12
    while hi is not None and p > hi: p -= 12
    d = min(d, END - t)
    # a swell of our own: the sampler's own can take a root of a rounding error at the very end of a note
    if isinstance(v, (int, float)) and a in ("sus", "vib", "trem") and d > .5: v = [(0, v * .93), (d * .45, min(1, v * 1.07)), (d, v * .9)]
    o.note(i, p, max(0, t), d, v, a, **k)
# chord: bass, four pad notes from low to high
CH = {"Bm": (35, [54, 59, 62, 66]), "G": (31, [55, 59, 62, 67]), "D": (38, [54, 57, 62, 66]), "A": (33, [52, 57, 61, 64]), "Em": (40, [55, 59, 64, 67]), "F#m": (42, [54, 57, 61, 66]),
      "D/F#": (42, [54, 57, 62, 69]), "Gmaj7": (31, [54, 59, 62, 67]), "Asus": (33, [52, 57, 62, 64]), "Dadd9": (38, [54, 57, 64, 66]), "Bm7": (35, [54, 57, 62, 66]), "A/C#": (37, [52, 57, 61, 69]), "F": (41, [53, 57, 60, 65]), "Bb": (34, [53, 58, 62, 65]), "C": (36, [52, 55, 60, 67])}
def bars(a, b, near, chords):
    """Whole bars that fill a..b exactly, each as close to `near` seconds as they can be."""
    k = max(1, round((b - a) / near)); d = (b - a) / k
    return [(a + i * d, d, *CH[chords[i % len(chords)]], i, k) for i in range(k)]
def pad(t, d, bass, pd, v, up=0, low=True, trem=False, players=None):
    ov = d + .55; kw = dict(players=players) if players else {}
    for i, (ins, p) in enumerate(zip(("cellos", "violas", "violins2", "violins1"), pd)): n(ins, p + up, t - .12, ov, v, "trem" if trem and i > 0 else "sus", attack=.35, release=.6, **kw)
    if low: n("basses", bass, t - .1, ov, v * .92, attack=.3, release=.6); n("cellos", bass + 12, t - .1, ov, v * .8, attack=.3, release=.6)
def arp(ins, t, d, notes, k, v, art="sus", ring=2.2, sway=.0): # k notes over d seconds
    for i in range(k): n(ins, notes[i % len(notes)], t + d * i / k + rng.normal(0, .006), ring, max(.08, v * (1 + sway * np.sin(np.pi * i / k)) * (1.12 if i % 4 == 0 else .95)), art)
def wave(pd, up=0): q = [p + up for p in pd]; return q + [q[1] + 12, q[2] + 12, q[1] + 12, q[3], q[2]]
def gliss(ins, a, b, frm, to, v): # up or down the D major scale
    sc = [p for p in range(min(frm, to), max(frm, to) + 1) if p % 12 in (2, 4, 6, 7, 9, 11, 1)]; sc = sc if to > frm else sc[::-1]
    for i, p in enumerate(sc): n(ins, p, a + (b - a) * i / len(sc), 2, v * (.8 + .3 * i / len(sc)))
def question(t, v, step=.62, up=0, ins="piano", hang=2.6): # A D F# E: "compared with whom?", left open on the ninth
    for p, b, d in ((69, 0, 1.1), (74, 1, 1.1), (78, 2, 1.7), (76, 3.5, hang)): n(ins, p + up, t + b * step, d * step + (.3 if d != hang else hang), v)
def answer(t, v, step=.62, up=0, ins="piano", hang=4): # the same, and home: A D F# E D
    for p, b, d in ((69, 0, 1.1), (74, 1, 1.1), (78, 2, 1.7), (76, 3.5, 1.4), (74, 5, hang)): n(ins, p + up, t + b * step, d * step + (.3 if d != hang else hang), v)

# 1. One house. Piano alone, then low strings under the money.
question(.9, .3, .72); n("basses", 35, .4, 6, .16, attack=2); n("cellos", 47, .4, 6, .16, attack=2)
B = bars(3.2, T["back"], 3.3, ["Bm", "Gmaj7", "D", "A", "Bm", "Gmaj7", "Em", "Asus"])
for t, d, b, p, i, k in B:
    pad(t, d, b, p, .17 + .012 * i, players=4); n("piano", b + 24, t, d, .22); n("piano", p[2] + 12, t + d * .5, d * .5, .2); n("piano", p[3] + 12, t + d * .75, d * .4, .18)
# 2. The lights come on. A long climb that opens on the title.
t0, t1 = T["back"], T["title"]; pad(t0, t1 - t0, 33, [52, 57, 62, 64], .36, trem=True)
gliss("harp", t1 - 1.0, t1, 50, 86, .5); n("timpani", 45, t1 - .9, .9, .3, "roll")
B = bars(t1, T["line"], 3.0, ["D", "Gmaj7", "Bm", "A", "D/F#", "G", "Asus"])
for t, d, b, p, i, k in B:
    v = .5 if i < 2 else .36; pad(t, d, b, p, v, up=0); n("violins1", p[3] + 12, t - .1, d + .4, v * .9, attack=.4); arp("harp", t, d, wave(p, 12), 12, .42 if i < 2 else .3)
    for h, q in enumerate(p[:3]): n("horn", q, t, d + .3, .3 if i < 2 else .2, voice=f"h{h}", attack=.3)
    n("piano", b + 12, t, d, .4 if i < 2 else .28)
n("timpani", 38, t1, 2, .42); question(t1 + .15, .5, .6, 12)
# 3. They line up: a pulse begins, step by step, and stops on thirty-two.
B = bars(T["line"], T["r1"], 2.5, ["Bm", "G", "Em", "F#m", "Gmaj7"])
for t, d, b, p, i, k in B: pad(t, d, b, p, .27 + .02 * i); arp("violas", t, d, [p[0], p[1], p[2], p[1]], 8, .34 + .03 * i, "pizz", .4); arp("harp", t, d, wave(p), 8, .28); n("basses", b, t, .5, .36, "pizz"); n("piano", b + 12, t, d * .8, .26)
t = T["r1"]; n("timpani", 47, t, 2, .4); n("piano", 35, t, 3, .45); n("piano", 47, t, 3, .42)
for t, d, b, p, i, k in bars(T["r1"], T["dark"], 2.8, ["Bm", "Gmaj7", "Em", "Asus"]): pad(t, d, b, p, .24); arp("harp", t, d, wave(p), 8, .22); n("piano", p[2] + 12, t + d / 2, d / 2, .2)
# 4. The owners' lights go out, falling through the harp; seventy-seven arrives bright.
a, b2 = T["dark"], T["dark"] + 1.9; gliss("harp", a, b2, 88, 45, .4); gliss("celesta", a, b2 - .3, 96, 66, .26)
pad(a, T["r2"] - a, 33, [52, 57, 62, 64], .24, trem=True); n("solo_cello", 57, a + .5, max(1, (T["r2"] - a) * .5), .3, vib=.6, voice="s"); gliss("harp", T["r2"] - .55, T["r2"], 57, 86, .4)
for t, d, b, p, i, k in bars(T["r2"], T["pick"], 2.6, ["D", "G", "D/F#", "A", "Bm", "Em", "Asus"]):
    v = .4 if i == 0 else .25; pad(t, d, b, p, v); arp("piano", t, d, wave(p, 0), 8, .28 if i < 2 else .2, ring=.5)
    if i < 2: n("glockenspiel", 86 if i == 0 else 83, t, 2, .3); n("flute", p[3] + 12, t, d, .3, "vib")
n("timpani", 38, T["r2"], 2, .34)
# 5. A hundred and three houses left. One cello.
for t, d, b, p, i, k in bars(T["pick"], T["r3"], 2.9, ["Bm", "G", "D/F#", "A"]): pad(t, d, b, p, .19, players=4); arp("harp", t, d, wave(p), 6, .2); n("solo_cello", [54, 55, 57, 52][i % 4] + 0, t, d + .05, .34, vib=.7, voice="s", legato=i > 0)
for t, d, b, p, i, k in bars(T["r3"], T["three"], 3.2, ["Dadd9", "G"]): pad(t, d, b, p, .3); n("piano", 50, t, d, .34); arp("piano", t, d, [62, 66, 69, 76], 4, .3, ring=2)
# 6. "Only the comparison did": everyone, once.
a, z = T["three"], T["turn"]; pad(a, z - a, 40, [55, 59, 64, 67], .32); n("piano", 40, a, 3, .34); n("horn", 59, a, z - a, .28, voice="h0"); n("timpani", 45, z - 1.1, 1.1, .36, "roll"); gliss("harp", z - .7, z, 50, 86, .5)
B = bars(z, T["spend"], 2.5, ["D", "G", "Asus"])
for t, d, b, p, i, k in B:
    v = [.66, .5, .4][min(i, 2)]; pad(t, d, b, p, v); n("violins1", p[3] + 12, t - .05, d + .4, v); arp("harp", t, d, wave(p, 12), 10, .45 - .06 * i); n("piano", b + 12, t, d, v); n("piano", b, t, d, v)
    for h, q in enumerate(p[:3]): n("horn", q, t, d + .3, v * .85, voice=f"h{h}")
    n("trombone", b + 12, t, d + .2, v * .7)
n("timpani", 38, z, 2.5, .6); n("cymbal", 60, z, 3, .34); question(z + .1, .62, .5, 12)
# 7. Two households. Light feet.
for t, d, b, p, i, k in bars(T["spend"], T["page"], 2.4, ["G", "D/F#", "Em", "A"]): pad(t, d, b, p, .2, low=False); arp("violins2", t, d, [p[0] + 12, p[2] + 12, p[1] + 12, p[3] + 12], 8, .34, "pizz", .4); n("basses", b, t, .5, .4, "pizz"); n("basses", b + 7, t + d / 2, .5, .34, "pizz"); arp("marimba", t, d, [p[0], p[1], p[2], p[1]], 8, .26); n("clarinet", p[3] + (12 if i % 2 else 0), t, d + .1, .26)
# 8. The page. Morning, and a pace to it; each cue begins a new phrase.
def bright(a, z, ch, v, lead=None, near=1.95):
    for t, d, b, p, i, k in bars(a, z, near, ch):
        pad(t, d, b, p, .2 * v, low=False); arp("piano", t, d, [p[0], p[2], p[1], p[3], p[2], p[1] + 12, p[3], p[2]], 8, .3 * v, ring=.45); arp("marimba", t, d, [p[0] + 12, p[1] + 12, p[3], p[2] + 12], 8, .26 * v)
        for q, x in ((0, 0), (.375, 12), (.5, 7), (.75, 12)): n("basses", b + x, t + d * q, .4, .42 * v, "pizz"); n("cellos", b + 12 + x, t + d * q, .4, .32 * v, "pizz")
        arp("harp", t, d, [p[3] + 12, p[2] + 12], 2, .28 * v)
        if lead: n(lead, p[3] + (12 if lead != "clarinet" else 0), t, d + .05, .26 * v, "sus"); 
n("harp", 50, T["page"], 3, .4); gliss("harp", T["page"] - .5, T["page"] + .1, 57, 86, .34)
bright(T["page"], T["go"], ["D", "A/C#", "Bm7", "G"], .95); n("woodblock", 60, T["go"], .1, .2)
bright(T["res"], L["n15"]["start"] - .3, ["G", "D/F#", "Em", "A", "Bm7", "G", "Asus"], 1.15, "clarinet"); n("glockenspiel", 86, T["res"], 2, .3); pad(T["go"], T["res"] - T["go"], 33, [52, 57, 62, 64], .24)
bright(L["n15"]["start"] - .3, T["click"], ["D", "G", "Bm7", "A"], .9, "flute")
n("woodblock", 60, T["click"], .1, .24); n("timpani", 43, T["click"] + .1, 2, .3); n("vibraphone", 65, T["click"] + .1, 3, .3)
bright(T["click"], L["n17"]["start"] - .3, ["Bb", "C", "F", "Asus"], 1.05, "clarinet") # another crowd, another key
bright(L["n17"]["start"] - .3, T["priv"], ["Bm7", "G", "Em", "Asus"], .8)
# 9. Private. The pulse stops; the lights drift in.
for t, d, b, p, i, k in bars(T["priv"], T["under"], 3.0, ["Gmaj7", "D/F#", "Em", "Asus"]): pad(t, d, b, p, .25); arp("celesta", t, d, [p[3] + 12, p[2] + 24, p[1] + 24, p[2] + 12], 6, .24); n("piano", b + 24, t, d, .24); arp("harp", t, d, wave(p), 6, .2)
# 10. Under the hood. The forest grows, and the horns take the question.
a, z = T["under"], T["crowd"]; B = bars(a, z, 2.9, ["Bm", "G", "D", "A", "Bm", "G", "D/F#", "Asus"]); mid = max(1, len(B) * 2 // 5)
for t, d, b, p, i, k in B:
    v = .28 + .24 * min(1, i / mid) if i <= mid else .44 - .04 * (i - mid); pad(t, d, b, p, v); arp("harp", t, d, wave(p, 12), 16, .26 + .2 * v); arp("violas", t, d, [p[0], p[2], p[1], p[2]], 16, .3 + .25 * v, "spic", .2); n("piano", b + 12, t, d, v)
    if i >= 1: n("violins1", p[3] + 12, t - .1, d + .4, v * .9)
    for h, q in enumerate(p[:2]): n("horn", q, t, d + .3, v * .72, voice=f"h{h}")
    if i == mid: n("timpani", 38, t, 2, .45); n("cymbal", 60, t, 3, .26); question(t + .05, .5, d / 5.5, -12, "horn", 1.6); question(t + .05, .46, d / 5.5, 12)
# 11. Back over the lights, coming down.
for t, d, b, p, i, k in bars(T["crowd"], T["ask"], 3.1, ["Gmaj7", "D/F#", "Em", "Bm7", "Gmaj7", "Asus"]): pad(t, d, b, p, .22 + .012 * i); arp("piano", t, d, wave(p, 0), 8, .2, ring=.8); n("solo_cello", [59, 57, 55, 54, 59, 57][i % 6], t, d + .05, .32, vib=.7, voice="z", legato=i > 0); n("harp", b + 12, t, 3, .22)
# 12. The question, the pause, and home.
a, z = T["ask"], T["end"]; pad(a, z - a, 33, [52, 57, 62, 64], .3); arp("harp", a, z - a, [57, 62, 64, 69, 74, 76, 81, 76], 8, .28); question(max(a + 1.1, L["n22"]["end"] - .1), .42, .4, 0, "piano", 2); n("timpani", 45, z - .9, .9, .28, "roll"); gliss("harp", z - .8, z, 50, 86, .42)
B = bars(z, END - 2.6, 2.6, ["D", "G", "D"])
for t, d, b, p, i, k in B:
    v = [.56, .44, .34][min(i, 2)]; last = i == k - 1; e = d + (2.4 if last else 0); pad(t, e, b, p, v); n("violins1", p[3] + 12, t - .05, e + .3, v * .9); arp("harp", t, d, wave(p, 12), 10 if not last else 8, .4 - .07 * i); n("piano", b + 12, t, e, v * .85)
    for h, q in enumerate(p[:3]): n("horn", q, t, e, v * .7, voice=f"h{h}")
n("timpani", 38, z, 2.5, .45); answer(z + .12, .55, .62, 12, "piano", 3.5); n("piano", 86, END - 2.7, 2.6, .24); n("glockenspiel", 86, END - 2.7, 2.6, .2)
W = 12.0; K = int(np.ceil(END / W)) # windows of the same note list; they abut exactly
def window(i):
    x = o.render(length_s=min(W, END - i * W), start_s=i * W)["mix"]
    if np.isnan(x).any(): print("window", i, "has invalid samples from", i * W + np.argmax(np.isnan(x).any(1)) / 48000)
    return x
if __name__ == "__main__":
    from multiprocessing import get_context
    with get_context("fork").Pool(int(os.environ.get("JOBS", 3))) as pool: m = np.concatenate(pool.map(window, range(K), chunksize=1))
    sf.write(OUT + "/music.wav", m, 48000, subtype="FLOAT"); r = [20 * np.log10(np.sqrt((m[i * 48000:(i + 2) * 48000] ** 2).mean()) + 1e-9) for i in range(0, int(END) - 2, 2)]; print("peak", round(20 * np.log10(np.abs(m).max()), 1), "level every 2 s:", *[round(q) for q in r])

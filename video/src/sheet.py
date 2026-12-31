"""Stills and contact sheets: sheet.py NAME id+offset ... (an id is a narration line, id:end+offset counts from its end; or plain seconds). Writes out/look/NAME/."""
import json, os, re, subprocess, sys
from PIL import Image, ImageDraw
HERE = os.path.dirname(os.path.abspath(__file__)); L = json.load(open(HERE + "/../out/timing.json"))["lines"]; dst = f"{HERE}/../out/look/{sys.argv[1]}"; os.makedirs(dst, exist_ok=True)
def sec(a):
    m = re.match(r"^(n\d\db?)(:end)?([+-][\d.]+)?$", a); return float(a) if not m else L[m[1]]["end" if m[2] else "start"] + float(m[3] or 0)
T = sorted({round(sec(a), 1) for a in sys.argv[2:]}); subprocess.run([sys.executable, HERE + "/../render.py", "stills", ",".join(map(str, T)), dst], check=True)
for n in range(0, len(T), 4):
    s = Image.new("RGB", (1920, 1080))
    for i, t in enumerate(T[n:n + 4]): im = Image.open(f"{dst}/t{t:06.1f}.jpg").resize((960, 540)); ImageDraw.Draw(im).text((8, 8), f"{t:.1f}", fill="yellow"); s.paste(im, ((i % 2) * 960, (i // 2) * 540))
    s.save(f"{dst}/sheet{n // 4}.jpg", quality=88)
print(len(T), "stills", dst)

"""Render film.html. Serve the repository first: python3 -m http.server 7795 --bind 127.0.0.1
    render.py stills 4,20.5 DIR      render.py part FROM TO OUT.mkv FPS SCALE     moments OUT.json     (frames FROM to TO, not including TO)"""
import os, subprocess, sys
from playwright.sync_api import sync_playwright
URL = "http://127.0.0.1:" + os.environ.get("FILM_PORT", "7795") + "/video/film.html"
with sync_playwright() as p:
    b = p.chromium.launch(args=["--disable-gpu-vsync"]); mode = sys.argv[1]; scale = float(sys.argv[6]) if mode == "part" else float(os.environ.get("SCALE", ".5"))
    g = b.new_context(viewport={"width": 1920, "height": 1080}, device_scale_factor=1).new_page(); g.on("pageerror", lambda e: print("PAGE ERROR", e, flush=True)); g.on("console", lambda m: print(m.text, flush=True)); g.goto(URL); g.evaluate("window.ready")
    g.evaluate("s => { window.small = document.createElement('canvas'); small.width = 1920 * s; small.height = 1080 * s; window.grab = (t, q) => { frame(t); const c = s === 1 ? cv : (small.getContext('2d').drawImage(cv, 0, 0, small.width, small.height), small); return c.toDataURL('image/jpeg', q).slice(23); }; }", scale)
    import base64
    if mode == "moments": import json; json.dump(g.evaluate("T"), open(sys.argv[2], "w"), indent=1)
    elif mode == "stills":
        for t in sys.argv[2].split(","): open(os.path.join(sys.argv[3], f"t{float(t):06.1f}.jpg"), "wb").write(base64.b64decode(g.evaluate("t => grab(t, .9)", float(t))))
    else:
        a, z, dst, fps = int(sys.argv[2]), int(sys.argv[3]), sys.argv[4], int(sys.argv[5])
        f = subprocess.Popen(["ffmpeg", "-y", "-loglevel", "error", "-f", "image2pipe", "-framerate", str(fps), "-c:v", "mjpeg", "-i", "-", "-c:v", "libx264", "-preset", "fast", "-threads", "1", "-crf", "12", "-pix_fmt", "yuv420p", dst + ".part.mkv"], stdin=subprocess.PIPE)
        for i in range(a, z): f.stdin.write(base64.b64decode(g.evaluate("t => grab(t, .97)", i / fps)))
        f.stdin.close(); assert f.wait() == 0; os.replace(dst + ".part.mkv", dst)
    b.close()

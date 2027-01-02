"""Screenshots of the browser page for the docs, with its fictional family.
Start ./start_web.sh first, then: .venv/bin/python data-raw/screenshots.py   (setup: web/README.md, Checks)"""
from playwright.sync_api import sync_playwright
D = "docs/figures/"
with sync_playwright() as p:
    b = p.chromium.launch(); g = b.new_context(viewport={"width": 1280, "height": 900}, device_scale_factor=1.5, reduced_motion="reduce").new_page() # a fresh browser: no saved entries
    g.goto("http://127.0.0.1:7790"); assert g.input_value("#e-income") == "", "saved entries are loaded: stop"
    g.click("#try"); [g.wait_for_selector(f"#r-{k} .c-rank small", timeout=20000) for k in ("spending", "wealth")]; g.wait_for_timeout(500)
    g.evaluate("document.activeElement.blur(); scrollTo(0, 0)")
    box = lambda s: g.evaluate("s => { const r = document.querySelector(s).getBoundingClientRect(); return [r.left + scrollX, r.top + scrollY, r.right, r.bottom + scrollY]; }", s)
    m, s, w, t = box("main"), box("#r-spending .ranges"), box("#r-wealth"), box("#r-wealth .ranges")
    g.screenshot(path=D + "page-spending.png", full_page=True, clip={"x": 0, "y": m[1] - 16, "width": 1280, "height": s[3] - m[1] + 32})
    g.screenshot(path=D + "page-wealth.png", full_page=True, clip={"x": w[0] - 16, "y": w[1] - 12, "width": w[2] - w[0] + 32, "height": t[3] - w[1] + 24})
    b.close()

"""Screenshots of the browser page with the fictional family: .venv/bin/python web/tests/shots.py OUTDIR"""
import functools, http.server, os, sys, threading
from playwright.sync_api import sync_playwright
ROOT, OUT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..")), sys.argv[1]
class Quiet(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *a): pass
s = http.server.ThreadingHTTPServer(("127.0.0.1", 0), functools.partial(Quiet, directory=ROOT)); threading.Thread(target=s.serve_forever, daemon=True).start()
with sync_playwright() as p:
    b = p.chromium.launch()
    for name, w, h in (("wide", 1280, 900), ("phone", 390, 844)):
        g = b.new_page(viewport={"width": w, "height": h}); g.on("console", lambda m: print(name, m.text)); g.on("pageerror", lambda e: print(name, "ERROR", e))
        g.goto(f"http://127.0.0.1:{s.server_port}/"); g.wait_for_timeout(500); g.screenshot(path=f"{OUT}/{name}-top.png")
        for k, v in dict(income="110000", size="3", kids="1", age="45", earners="2").items(): g.fill("#e-" + k, v)
        g.select_option("#e-state", "CA"); g.select_option("#e-tenure", "renter"); g.click(".go"); g.wait_for_selector(".hint", timeout=12000); g.wait_for_timeout(2500); g.locator("#form").screenshot(path=f"{OUT}/{name}-closed.png"); g.locator("#r-spending").screenshot(path=f"{OUT}/{name}-hint.png"); g.reload()
        g.click("#try"); g.wait_for_selector("#r-wealth .c-rank small", timeout=12000); g.wait_for_selector("#r-spending .c-rank small", timeout=12000); g.wait_for_timeout(400)
        for k in ("form", "r-income", "r-spending", "r-budgets", "r-wealth", "r-care", "privacy"): g.locator("#" + k).screenshot(path=f"{OUT}/{name}-{k}.png")
        g.evaluate("document.querySelector('main').scrollIntoView()"); g.wait_for_timeout(600); g.screenshot(path=f"{OUT}/{name}-main.png")
        print(name, "overflow", g.evaluate("document.documentElement.scrollWidth - innerWidth"))
    b.close()

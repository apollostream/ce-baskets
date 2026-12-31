"""The real page, in the states the film shows, at three times size. Needs ./start_web.sh. The family is fictional."""
import json, os
from playwright.sync_api import sync_playwright
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "out", "app"); boxes = {}; typed = []; os.makedirs(OUT, exist_ok=True)
with sync_playwright() as p:
    b = p.chromium.launch(); g = b.new_context(viewport={"width": 1280, "height": 900}, device_scale_factor=2.5, reduced_motion="reduce").new_page(); g.goto("http://127.0.0.1:" + os.environ.get("CE_WEB_PORT", "7790")); g.wait_for_timeout(500)
    rect = lambda s: g.evaluate("s => { const r = document.querySelector(s).getBoundingClientRect(); return [r.left, r.top + scrollY, r.width, r.height]; }", s)
    top = rect("main")[1] - 24
    def shot(name, h, y=None): g.evaluate("document.activeElement.blur()"); y0 = top if y is None else y; g.screenshot(path=f"{OUT}/{name}.png", full_page=True, clip={"x": 0, "y": y0, "width": 1280, "height": h})
    def step(focus): n = len(typed); shot(f"type{n:02d}", 880); r = rect(focus); typed.append([r[0], r[1] - top, r[2], r[3]])
    step("#e-income")
    for i in range(1, 7): g.fill("#e-income", "110000"[:i]); step("#e-income")
    g.select_option("#e-state", "CA"); step("#e-state"); g.select_option("#e-tenure", "renter"); step("#e-tenure")
    for k, v in (("size", "3"), ("kids", "1"), ("age", "45"), ("earners", "2")): g.fill("#e-" + k, v); step("#e-" + k)
    boxes["typed"] = typed; r = rect(".go"); boxes["go"] = [r[0], r[1] - top, r[2], r[3]]; shot("typed_all", 1300)
    g.reload(); g.wait_for_timeout(300); g.click("#try"); [g.wait_for_selector(f"#r-{k} .c-rank small", timeout=20000) for k in ("spending", "wealth")]; g.wait_for_timeout(400)
    end = rect("#r-care"); H = end[1] - top; shot("full", H)
    def note(name, s): r = rect(s); boxes[name] = [r[0], r[1] - top, r[2], r[3]]
    for n, s in (("income", "#r-income"), ("street", "#r-income .street"), ("incomeBig", "#r-income .big"), ("spending", "#r-spending"), ("budgets", "#r-budgets"), ("wealth", "#r-wealth"), ("wealthBig", "#r-wealth .big"), ("wstreet", "#r-wealth .street"), ("home_all", "input[name=wealth-home][value=all]"), ("switches", "#r-wealth .switches")): note(n, s)
    for sec, items in (("spending", ["food_home", "housing", "total"]), ("wealth", ["networth", "a_bank", "debts"])):
        for k in items: note(k, f"#r-{sec} [data-item={k}]"); note(k + "_dot", f"#r-{sec} [data-item={k}] .t-you"); note(k + "_bar", f"#r-{sec} [data-item={k}] .t-bar"); note(k + "_rank", f"#r-{sec} [data-item={k}] .c-rank")
    g.add_style_tag(content="") if False else None
    g.evaluate("document.querySelectorAll('.t-you, .rr:not(.head) .c-rank, .rr:not(.head) .c-you').forEach(e => { e.style.visibility = 'hidden'; })"); shot("nodots", H)
    before = g.inner_text("#r-wealth .big"); g.check("input[name=wealth-home][value=all]"); g.wait_for_function("b => { const e = document.querySelector('#r-wealth .big'); return e && e.innerText !== b && /give or take/.test(e.innerText); }", arg=before); g.wait_for_timeout(300)
    boxes["flip"] = [before, g.inner_text("#r-wealth .big")]; r = rect("#r-wealth"); shot("flipped", r[3], r[1]); note("flippedAt", "#r-wealth")
    g.fill("#e-age", "19"); g.fill("#e-size", "9"); g.fill("#e-kids", "7"); g.fill("#e-income", "900000"); g.click(".go"); g.wait_for_function("() => /Weak comparison/.test(document.querySelector('#r-spending').innerText)"); g.wait_for_timeout(500)
    r = rect("#r-spending"); shot("weak", 560, r[1] - 12); boxes["weakText"] = g.inner_text("#r-spending .warn")
    json.dump(boxes, open(OUT + "/boxes.json", "w")); print(boxes["flip"], boxes["weakText"], "height", H); b.close()

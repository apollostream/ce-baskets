"""Behaviour of the browser page. .venv/bin/python web/tests/page.py [part ...]   Parts: puzzle entries budgets saving privacy phone (default: all)"""
import functools, http.server, os, re, sys, threading, time
from playwright.sync_api import sync_playwright
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..")); LOG, bad = [], []
def serve(log, root=ROOT):
    class H(http.server.SimpleHTTPRequestHandler):
        def log_message(self, *a): pass
        def do_GET(self): log.append(self.path); super().do_GET()
    s = http.server.ThreadingHTTPServer(("127.0.0.1", 0), functools.partial(H, directory=root)); threading.Thread(target=s.serve_forever, daemon=True).start(); return s.server_port
URL = os.environ.get("CE_PAGE") or f"http://127.0.0.1:{serve(LOG)}/" # CE_PAGE: test a published copy
def ok(name, good, text=""):
    print("ok  " if good else "FAIL", name, text)
    if not good: bad.append(name)
def page(b, w=1280, h=900, **k):
    g = b.new_context(viewport={"width": w, "height": h}, **k).new_page(); g.set_default_timeout(15000); g.errors = []
    g.on("pageerror", lambda e: g.errors.append(str(e))); g.on("console", lambda m: g.errors.append(m.text) if m.type == "error" else None); g.goto(URL); return g
def done(g): # all margins in, nothing pending
    g.wait_for_function("() => !document.querySelector('#results .old') && document.querySelector('#r-spending .ranges') && document.querySelector('#r-wealth .ranges') && ['', 'Restored your amounts.'].includes(document.querySelector('.status').textContent)", timeout=30000)
def cell(g, sec, item, c): return g.inner_text(f"#r-{sec} [data-item={item}] .c-{c}").strip()
def sample(g): g.click("#try"); done(g); g.wait_for_selector("#r-wealth .c-rank small")
def rows(g): return g.eval_on_selector_all("#r-spending .rr[data-item]", "a => a.map(r => r.querySelector('.c-rank').textContent.trim())")
def compare(g): g.click(".go"); g.wait_for_timeout(150); done(g)

def puzzle(b):
    g = page(b); said = []
    for j in range(3): g.locator("#demo-choices label").nth(j).click(); said.append(re.search(r"at the (\d+)\w+ percentile, give or take (\d+)", g.inner_text("#demo-say")).groups())
    sample(g); got = []
    def read():
        g.wait_for_function("() => /give or take/.test(document.querySelector('#r-wealth .big').textContent)"); return re.search(r"at the (\d+)\w+ percentile \(give or take (\d+)", g.inner_text("#r-wealth .big")).groups()
    def flip(k, v):
        old = g.inner_text("#r-wealth .c-mid >> nth=1") + g.inner_text("#r-wealth ul.note"); g.check(f"input[name=wealth-{k}][value={v}]")
        g.wait_for_function("o => document.querySelectorAll('#r-wealth .c-mid')[1].innerText + document.querySelector('#r-wealth ul.note').innerText !== o", arg=old)
    like = read()
    for k in ("age", "income", "size"): flip(k, "all")
    g.wait_for_timeout(1500); rent = read(); flip("home", "all"); g.wait_for_timeout(2500); every = read()
    ok("puzzle numbers match the calculations", said == [every, rent, like], f"{said} {[every, rent, like]}")
    ok("all families", "4,360 families" in g.inner_text("#r-wealth")); ok("wording", "Among all U.S. families." in g.inner_text("#r-wealth"))
    ok("documented answer", cell(g, "wealth", "networth", "you") == "$69,800"); ok("no errors", not g.errors, str(g.errors))

def entries(b):
    g = page(b); g.click(".go"); ok("empty form is refused", g.locator("[aria-invalid=true]").count() == 6 and not g.locator("#r-spending").count(), str(g.locator("[aria-invalid=true]").count()))
    for k, v in dict(income="$110,000", size="3", kids="3", age="45", earners="2").items(): g.fill("#e-" + k, v)
    g.select_option("#e-state", "CA"); g.select_option("#e-tenure", "renter"); g.click(".go"); ok("children fewer than people", "less than" in g.inner_text("#x-kids"))
    ok("both sections start closed", not g.is_visible("#e-housing") and not g.is_visible("#e-a_bank") and g.inner_text("#n-spent") == "Nothing entered")
    g.fill("#e-kids", "1"); compare(g); ok("note when all blank", "Add your spending to see where you fall" in g.inner_text(".hint") and not g.locator("#r-spending .t-you").count())
    g.click(".hint .link"); ok("note opens the section", g.is_visible("#e-housing") and g.evaluate("document.activeElement.id") == "e-food_home"); g.fill("#e-housing", "2,300"); ok("bar counts entries", g.inner_text("#n-spent") == "1 of 12 entered")
    g.click("#spent summary"); g.click(".go"); done(g); ok("closed section still counts", not g.is_visible("#e-housing") and cell(g, "spending", "housing", "you") == "$2,300"); ok("note when some blank", "Fill in the other 11 categories to see your total" in g.inner_text(".hint"))
    g.evaluate("document.querySelector('#e-health').value = 'x'"); g.click(".go"); ok("an error opens its section", g.is_visible("#e-health") and "number" in g.inner_text("#x-health"))
    g.fill("#e-food_home", "abc"); g.fill("#e-health", "-5"); g.click(".go"); ok("words and negatives refused", bool(g.inner_text("#x-food_home")) and "negative" in g.inner_text("#x-health"))
    g.fill("#e-food_home", ""); g.fill("#e-health", "0"); g.check("input[name=per][value='12']"); g.fill("#e-vehicles", "9000"); compare(g)
    ok("commas and dollar signs; monthly times 12; vehicles yearly", (cell(g, "spending", "housing", "you"), cell(g, "spending", "vehicles", "you")) == ("$27,600", "$9,000")); ok("blank stays blank, zero is zero", cell(g, "spending", "food_home", "rank") == "" and cell(g, "spending", "food_home", "you") == "" and "none, like" in cell(g, "spending", "health", "rank") and cell(g, "spending", "total", "you") == "")
    ok("net worth prompt when blank", "fill in every box" in g.inner_text("#r-wealth")); base = cell(g, "spending", "housing", "rank")
    g.check("text=Compare spending only with"); ok("change is flagged", "Entries changed" in g.inner_text(".status")); g.fill("#e-housing", ""); g.click(".go"); ok("housing option needs housing", "above $0" in g.inner_text("#x-housing")); g.fill("#e-housing", "2300"); compare(g)
    t = g.inner_text("#r-spending"); ok("housing option", "about your housing cost" in t and cell(g, "spending", "housing", "rank") != base, base + " then " + cell(g, "spending", "housing", "rank"))
    g.fill("#e-age", "19"); g.fill("#e-size", "9"); g.fill("#e-kids", "7"); g.fill("#e-income", "900000"); compare(g); ok("rare household is marked weak", "Weak comparison" in g.inner_text("#r-spending") and all(r == "" for r in rows(g)) and "Too few" in g.inner_text("#r-income")); ok("no errors", not g.errors, str(g.errors))

def budgets(b):
    g = page(b); sample(g); first = rows(g); ok("no note when all filled", not g.locator(".hint").count() and g.inner_text("#n-spent") == "12 of 12 entered" and g.inner_text("#n-own") == "11 of 11 entered"); ok("total is ranked", re.match(r"^4\d \(±\d+\)$", first[12]) is not None, first[12]); ok("no example marks at first", not g.locator("#r-spending .t-you.ex").count())
    for per in ("1", "12"):
        g.check(f"input[name=per][value='{per}']"); g.click("#fill2"); marked = rows(g); ok("bar says example budget", g.inner_text("#n-spent") == "Example budget"); amounts = g.input_value("#e-food_home")
        ok("hollow dots and asterisks", g.locator("#r-spending .t-you.ex").count() >= 12 and all(r.endswith("*") for r in marked)); compare(g); ok(f"filled budget ranks as if typed (per {per})", rows(g) == marked, amounts)
    g.check("text=Percent of total spending"); ok("percent view", "%" in cell(g, "spending", "housing", "you") and g.locator("#r-spending .rr[data-item]").count() == 12); g.check("text=/^Dollars$/")
    g.fill("#e-food_home", "801"); compare(g); r = rows(g); ok("edited amount loses its asterisk, totals keep it", not r[0].endswith("*") and r[1].endswith("*") and r[12].endswith("*"))
    g.click("text=Undo and restore"); ok("undo restores entries", g.input_value("#e-food_home") == "9600" and g.is_checked("input[name=per][value='1']")); r = rows(g); ok("note after undo", "Press Compare" in g.inner_text(".hint")); ok("undo clears example results", r[1] == "" and r[12] == "" and r[0] != "")
    compare(g); ok("back to the first answer", rows(g) == first); ok("no errors", not g.errors, str(g.errors))

def saving(b):
    n = "localStorage.length"; g = page(b); sample(g); g.fill("#e-food_home", "9700"); g.wait_for_timeout(900); ok("nothing stored unless asked", g.evaluate(n) == 0)
    g.check("text=Save my entries"); ok("saved at once", g.evaluate(n) == 1 and "Saved" in g.inner_text("#f-end")); g.fill("#e-food_home", "9800"); g.click("#fill1"); g.reload()
    ok("restored after reload", g.input_value("#e-income") == "110000" and "Restored" in g.inner_text("#f-end") and "lower example budget" in g.inner_text("#f-spent") and g.input_value("#e-state") == "CA")
    ok("saved amounts open their sections", g.is_visible("#e-food_home") and g.is_visible("#e-a_bank")); g.click("text=Undo and restore"); ok("undo survives a reload", g.input_value("#e-food_home") == "9800"); compare(g); g.wait_for_timeout(800); g.reload(); ok("change after restore was saved", g.input_value("#e-food_home") == "9800")
    g.click("text=Delete saved entries"); ok("deleted", g.evaluate(n) == 0 and not g.is_checked("text=Save my entries")); g.fill("#e-food_home", "1"); g.wait_for_timeout(900); g.reload(); ok("stays deleted", g.evaluate(n) == 0 and g.input_value("#e-income") == ""); ok("no errors", not g.errors, str(g.errors))

def privacy(b):
    other = []; port = serve(other, "/tmp"); g = page(b); asked = []; g.on("request", lambda r: asked.append((r.method, r.url, r.post_data)))
    ok("data not downloaded until the form is used", not g.evaluate("performance.getEntriesByType('resource').some(r => r.name.includes('model'))")); sample(g); n = len(asked); g.context.set_offline(True)
    g.fill("#e-income", "123457"); compare(g); g.check("input[name=wealth-age][value=all]"); g.click("#fill3"); compare(g); g.wait_for_timeout(500)
    ok("works offline, no requests after the download", len(asked) == n and "123,457" not in str(asked)); g.context.set_offline(False)
    ok("only this site, reads only", all(m == "GET" and u.startswith((URL, "blob:" + "/".join(URL.split("/")[:3]) + "/")) and not d and "?" not in u for m, u, d in asked), str([(m, u) for m, u, d in asked]))
    js = f"() => fetch('http://127.0.0.1:{port}/x', {{mode: 'no-cors'}}).then(() => 'sent', () => 'blocked')"
    ok("page cannot reach another site", g.evaluate(js) == "blocked"); ok("worker cannot reach another site", g.workers[0].evaluate(js) == "blocked"); ok("other site saw nothing", not other); ok("no cookies", not g.context.cookies())
    g = page(b); g.route("**/model.pack", lambda r: r.abort()); g.click("#try"); g.wait_for_function("() => /did not download/.test(document.querySelector('.status').textContent)"); g.unroute("**/model.pack"); g.click(".go"); done(g); ok("recovers from a failed download", bool(cell(g, "spending", "total", "you")))

def phone(b):
    for w in (320, 390, 820):
        g = page(b, w, 800, has_touch=True); sample(g); wide = "document.documentElement.scrollWidth - innerWidth"; ok(f"no sideways scrolling at {w}", g.evaluate(wide) <= 0, str(g.evaluate(wide)))
        cut = g.evaluate("""() => [...document.querySelectorAll('.rr > *, .axis span, .budgets td')].filter(e => { const r = e.getBoundingClientRect(); return r.width && (r.right > innerWidth + 1 || r.left < -1); }).length"""); ok("nothing cut off", cut == 0, str(cut))
    hit = """() => { let n = 0; for (const a of document.querySelectorAll('.axis')) { const r = [...a.children].map(e => e.getBoundingClientRect()); for (let i = 1; i < r.length; i++) if (r[i].left < r[i - 1].right + 2) n++; } return n; }"""
    ok("axis labels apart", g.evaluate(hit) == 0); g = page(b); sample(g); ok("axis labels apart, wide", g.evaluate(hit) == 0)
    over = g.evaluate("() => [...document.querySelectorAll('.t-none, .c-mid small')].filter(e => { const r = e.getBoundingClientRect(), p = e.parentElement.getBoundingClientRect(); return r.right > p.right + 1 || r.left < p.left - 1; }).length"); ok("table text stays in its column", over == 0, str(over))
    # Slowing a page does not slow its worker, so time the same calculations on the page itself.
    g = page(b, 390, 800); g.add_script_tag(url=URL + "engine.js"); g.context.new_cdp_session(g).send("Emulation.setCPUThrottlingRate", {"rate": 6})
    print("     seconds, processor slowed 6 times:", g.evaluate("""async () => { const o = {}; let t = performance.now(); const lap = k => { const n = performance.now(); o[k] = +((n - t) / 1000).toFixed(1); t = n; };
      const raw = await new Response((await fetch('data/model.pack')).body.pipeThrough(new DecompressionStream('gzip'))).arrayBuffer(); lap('unpack'); const m = Engine.open(raw); lap('set up');
      const h = { income: 110000, state: 'CA', tenure: 'renter', size: 3, kids: 1, age: 45, earners: 2, urban: true, end_year: 2026, end_month: 11 }, own = Object.fromEntries([...Engine.ASSETS, ...Engine.DEBTS].map(k => [k, 10000]));
      const s = Engine.spending(m, h, Engine.CATS.map(() => 5000)), w = Engine.wealth(m, h, own, 60000); Engine.income(m, h); lap('first answers'); for (let r = 1; r <= s.reps; r++) s.margin(r); lap('spending margins'); for (let r = 1; r <= w.reps; r++) w.margin(r); lap('net worth margins'); return o; }"""))

with sync_playwright() as p:
    b = p.chromium.launch(); parts = dict(puzzle=puzzle, entries=entries, budgets=budgets, saving=saving, privacy=privacy, phone=phone)
    for k in sys.argv[1:] or parts:
        try: parts[k](b)
        except Exception as e: ok(k + " ran to the end", False, str(e)[:600])
    b.close()
sys.exit(1 if bad else 0)

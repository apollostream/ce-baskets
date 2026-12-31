"""Time the trial engine in a real browser, at full speed and slowed 4 and 6 times to imitate phones."""
import functools
import http.server
import os
import threading

from playwright.sync_api import sync_playwright

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "../.."))


class Quiet(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *a):
        pass


JS = """async () => {
  const get = async f => (await fetch('/data/derived/web/' + f)).arrayBuffer(), o = {};
  let t = performance.now();
  const lap = k => { const n = performance.now(); o[k] = +((n - t) / 1000).toFixed(2); t = performance.now(); };
  const m = await Engine.load(get); lap('load');
  Engine.prepare(m); lap('prepare');
  const c = m.meta.check[0], p = Engine.percentiles(Engine.simulate(m, c.x, 4000, 0, 1), 4000, c.y, m.meta.factor); lap('percentiles');
  Engine.margins(m, c.x, c.y, p); lap('margins');
  return o;
}"""

server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), functools.partial(Quiet, directory=ROOT))
threading.Thread(target=server.serve_forever, daemon=True).start()
url = f"http://127.0.0.1:{server.server_port}/"
with sync_playwright() as p:
    b = p.chromium.launch()
    for x in (1, 4, 6):
        g = b.new_page()
        g.goto(url + "docs/")
        g.add_script_tag(url=url + "experiments/browser-trial/engine.js")
        g.context.new_cdp_session(g).send("Emulation.setCPUThrottlingRate", {"rate": x})
        print(f"slowed {x} times:", g.evaluate(JS))
        g.close()
    b.close()
server.shutdown()

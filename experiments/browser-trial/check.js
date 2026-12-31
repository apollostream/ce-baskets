// node check.js : exact leaves against ranger, then percentiles against the R app.
const fs = require('fs'), path = require('path'), { Engine: E } = require('./engine.js');
const D = path.join(__dirname, '../../data/derived/web');
const get = async f => { const b = fs.readFileSync(path.join(D, f)); return b.buffer.slice(b.byteOffset, b.byteOffset + b.length); };

(async () => {
  const m = await E.load(get, true), n = m.n;
  let bad = 0, tot = 0;
  // Two groupings agree when each leaf here matches exactly one leaf there, and the reverse.
  m.onleaf = (g, leaf) => {
    const a = new Map(), b = new Map(), c = m.d.check_leaf.subarray(g * n, g * n + n);
    for (let i = 0; i < n; i++) {
      if (!a.has(c[i])) a.set(c[i], leaf[i]);
      if (!b.has(leaf[i])) b.set(leaf[i], c[i]);
      if (a.get(c[i]) !== leaf[i] || b.get(leaf[i]) !== c[i]) bad++;
    }
    tot += n;
  };
  E.prepare(m);
  console.log(`leaf placements ${tot}, different from ranger ${bad}`);
  const mean = a => a.reduce((s, v) => s + v) / a.length, fac = m.meta.factor, N = 40000;
  m.meta.check.forEach((c, h) => {
    const p = E.percentiles(E.simulate(m, c.x, N, 0, 5), N, c.y, fac), q = E.percentiles(E.simulate(m, c.x, 4000, 0, 5), 4000, c.y, fac), s = E.margins(m, c.x, c.y, q);
    const gap = p.map((v, k) => Math.abs(v - c.pct[k]));
    const z = gap.map((g, k) => g / Math.max(.05, Math.sqrt(c.pct[k] * (100 - c.pct[k]) * (1 / 4000 + 1 / N))));
    console.log(`household ${h + 1}: largest gap ${Math.max(...gap).toFixed(1)} points (${Math.max(...z).toFixed(1)} noise units); total ${p[12].toFixed(1)} vs R ${c.pct[12].toFixed(1)}; middle $${Math.round(p.middle)} vs $${Math.round(c.mid[12])}; mean margin ${(2 * mean(s)).toFixed(1)} vs ${(2 * mean(c.se)).toFixed(1)}`);
  });
})();

// node web/tests/check.js [exact] [spending] [housing] : the browser calculations against the R app. R's answers are in web/tests/reference/. Needs web/data/model.pack; the tree check also needs leaf.bin, from web/tests/reference.R.
const fs = require('fs'), path = require('path'), zlib = require('zlib'), { Engine: E } = require('../engine.js');
const at = f => path.join(__dirname, 'reference', f), LEAF = path.join(__dirname, '../../data/derived/web_check/leaf.bin'), raw = zlib.gunzipSync(fs.readFileSync(path.join(__dirname, '../data/model.pack')));
const m = E.open(raw.buffer.slice(raw.byteOffset, raw.byteOffset + raw.length)), ref = JSON.parse(fs.readFileSync(at('reference.json'))), N = 40000;
let failed = 0;
const want = k => process.argv.length < 3 || process.argv.includes(k); // parts: exact spending housing
const check = (name, ok, text) => { if (!ok) failed++; console.log(`${ok ? 'ok  ' : 'FAIL'} ${name}: ${text}`); };
const none = v => v === null || v === undefined || v === 'Inf';

if (want('exact')) {
// 1. Every surveyed household lands in the same leaf as in ranger.
if (!fs.existsSync(LEAF)) console.log('skip leaves: no data/derived/web_check/leaf.bin; web/tests/reference.R makes it');
else {
const lb = fs.readFileSync(LEAF), leaf = new Uint16Array(lb.buffer.slice(lb.byteOffset, lb.byteOffset + lb.length));
let bad = 0;
for (let g = 0; g < 720; g++) { const seen = new Set(); for (let q = m.start[g]; q < m.start[g + 1]; q++) if (m.count[q]) {
  const c = leaf[g * m.n + m.member[m.first[q]]]; if (seen.has(c)) bad++; seen.add(c); for (let a = 1; a < m.count[q]; a++) if (leaf[g * m.n + m.member[m.first[q] + a]] !== c) bad++; } }
check('leaves', bad === 0, `${leaf.length} placements, ${bad} different`);
}

// 2. Income and net worth use no random numbers, so they must agree to rounding.
const gap = {}, bump = (k, a, b, who) => { if (none(a) !== none(b)) { gap[k] = Infinity; console.log('  missing on one side:', k, who, a, b); return; } if (!none(a)) { const g = Math.abs(a - b) / Math.max(1, Math.abs(b)); if (g > 1e-6 && !(gap[k] > 1e-6)) console.log('  first gap:', k, who, a, b); gap[k] = Math.max(gap[k] || 0, g); } };
const F = ['yours', 'p10', 'p25', 'p50', 'p75', 'p90'];
const arr = v => Array.isArray(v) ? v : v === undefined || (typeof v === 'object' && !v) ? [] : [v];
ref.forEach((r, i) => {
  const a = E.income(m, r.h), b = E.income(m, r.h, arr(r.simI));
  for (const [mine, theirs] of [[a, r.income_default], [b, r.income]]) { for (const k of [...F, 'percentile', 'se']) bump('income', mine[k], theirs[k], `${i + 1} ${k}`); bump('income', mine.households, theirs.n, `${i + 1} n`); bump('income', +mine.weak, +theirs.weak, `${i + 1} weak`); }
  const w = E.wealth(m, r.h, r.own, 48000, arr(r.simW)), t = w.result;
  for (let q = 1; q <= w.reps; q++) w.margin(q);
  const se = w.finish();
  r.wealth.item.forEach((k, z) => { for (const f of [...F, 'any', 'percentile']) bump('net worth', t.table[k][f], r.wealth[f][z], `${i + 1} ${k} ${f}`); bump('net worth margins', se[k], r.wealth.se[z], `${i + 1} ${k}`); });
  for (const f of ['yours', 'p25', 'p50', 'p75', 'percentile']) bump('debt to income', Number.isFinite(t.ratio[f]) ? t.ratio[f] : null, r.ratio[f], `${i + 1} ${f}`);
  bump('debt to income margins', se.ratio, r.ratio.se, i + 1); bump('months', t.months, r.months, i + 1); bump('families', t.families, r.families, i + 1); bump('net worth weak', +t.weak, +r.w_weak, i + 1);
});
for (const [k, g] of Object.entries(gap)) check(k, g < 1e-6, `largest relative gap ${g.toExponential(1)}, ${ref.length} households`);

}
if (want('spending')) {
// 3. Spending is simulated on both sides, so gaps should look like simulation noise.
let z2 = 0, zn = 0, zmax = 0, pmax = 0, flags = 0, eff = 0, mine = 0, theirs = 0, big = 0, qg = [], ag = 0, bg = [], order = 0;
ref.forEach((r, i) => {
  const y = E.CATS.map(k => r.spend[k]), s = E.spending(m, r.h, y, r.gh, N), o = s.result, shown = E.spending(m, r.h, y, r.gh);
  if (o.weak !== r.weak) { flags++; console.log('  weak flag', i + 1, o.weak, r.weak, o.effect); }
  eff = Math.max(eff, Math.abs(o.effect - r.n_eff));
  const R = c => [...r.spending[c], ...r.shares[c]];
  o.table.forEach((t, k) => { ag = Math.max(ag, r.gh ? 0 : Math.abs(t.any - R('any')[k])); if (t.p50 > 500 && k < 14 && !r.gh) qg.push(Math.abs(t.p50 / R('p50')[k] - 1)); });
  if (!r.weak && !r.gh) o.percentile[0].forEach((p, k) => { const q = R('percentile')[k]; if (none(q) !== none(p)) return flags++; if (none(q)) return; const e = Math.max(.05, Math.sqrt(p * (100 - p) * (1 / 4000 + 1 / N))), z = Math.abs(p - q) / e; z2 += z * z; zn++; zmax = Math.max(zmax, z); pmax = Math.max(pmax, Math.abs(p - q)); });
  if (!r.weak) { for (let q = 1; q <= 44; q++) shown.margin(q); const a = shown.finish()[0]; R('se').forEach((v, k) => { if (!none(v)) { mine += a[k]; theirs += v; big = Math.max(big, Math.abs(2 * a[k] - 2 * v)); } }); }
  const T = o.budgets.map(b => b.reduce((s, v) => s + v)); if (!(T[0] <= T[1] && T[1] <= T[2])) order++;
  if (!r.gh) T.forEach((v, j) => bg.push(Math.abs(v / r.baskets[j][12] - 1)));
});
const mid = a => a.sort((p, q) => p - q)[a.length >> 1];
check('spending flags', flags === 0, `${flags} different`);
check('households in support', eff < .01, `largest gap ${eff.toExponential(1)}`);
check('spending percentiles', Math.sqrt(z2 / zn) < 1.15 && zmax < 5, `${zn} compared; typical gap ${Math.sqrt(z2 / zn).toFixed(2)} noise units (1 expected), largest ${pmax.toFixed(1)} points, ${zmax.toFixed(1)} units`);
check('spending middle values', mid(qg) < .03, `typical gap ${(100 * mid(qg)).toFixed(1)}%; any-spending share within ${ag.toFixed(1)} points`);
check('spending margins', Math.abs(mine / theirs - 1) < .05, `average ${(100 * mine / theirs).toFixed(0)}% of the R app's; largest single difference ${big.toFixed(1)} points`);
check('example budgets', order === 0 && mid(bg) < .03, `totals typically within ${(100 * mid(bg)).toFixed(1)}%, ${order} out of order`);
}
if (want('housing')) {
// 4. The housing option, for common households. Weighted draws count for less, so their own effective number sets the noise.
const h = JSON.parse(fs.readFileSync(at('reference_housing.json')));
let z2 = 0, n = 0, zmax = 0, pmax = 0, flags = 0, a = 0, b = 0, eff = 0;
h.forEach(r => {
  const y = E.CATS.map(k => r.spend[k]), s = E.spending(m, r.h, y, true), o = s.result, big = E.spending(m, r.h, y, true, N).result; if (o.weak !== r.weak) { flags++; return; } if (o.weak) return;
  eff = Math.max(eff, Math.abs(o.effect - r.n_eff)); for (let q = 1; q <= 44; q++) s.margin(q);
  const se = s.finish()[0], P = [...r.spending.percentile, ...r.shares.percentile], S = [...r.spending.se, ...r.shares.se];
  big.percentile[0].forEach((p, k) => { if (none(p) !== none(P[k])) return flags++; if (none(p)) return; const z = Math.abs(p - P[k]) / Math.max(.05, Math.sqrt(p * (100 - p) * (1 / o.drawsUsed + 1 / big.drawsUsed))); z2 += z * z; n++; zmax = Math.max(zmax, z); pmax = Math.max(pmax, Math.abs(p - P[k])); a += se[k]; b += S[k]; });
});
check('housing option', flags === 0 && eff < .01 && n > 100 && Math.sqrt(z2 / n) < 1.2 && zmax < 5, `${h.length} households, ${n} compared, ${flags} flags differ; typical gap ${Math.sqrt(z2 / n).toFixed(2)} noise units, largest ${pmax.toFixed(1)} points, ${zmax.toFixed(1)} units; margins average ${(100 * a / b).toFixed(0)}% of the R app's`);
}
process.exit(failed ? 1 : 0);

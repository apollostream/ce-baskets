// node video/src/data.js : everything the film shows that comes from data, taken from the app's own model file.
const fs = require('fs'), path = require('path'), zlib = require('zlib'), { Engine: E } = require('../../web/engine.js');
const raw = zlib.gunzipSync(fs.readFileSync(path.join(__dirname, '../../web/data/model.pack'))), m = E.open(raw.buffer.slice(raw.byteOffset, raw.byteOffset + raw.length)), d = m.d, N = d.s_w.length;
const when = { urban: true, end_year: 2026, end_month: 11 }, H = Object.assign({ income: 110000, state: 'CA', tenure: 'renter', size: 3, kids: 1, age: 45, earners: 2 }, when);
const own = { a_home: 0, a_vehicles: 22000, a_bank: 18000, a_retirement: 65000, a_investments: 0, a_other: 0, d_home: 0, d_vehicles: 0, d_student: 31000, d_cards: 4200, d_other: 0 };
const ask = s => { const w = E.wealth(m, H, own, null, s); for (let r = 1; r <= w.reps; r++) w.margin(r); const t = w.result; return { pct: t.table.networth.percentile, margin: 2 * w.finish().networth, median: t.table.networth.p50, families: t.families }; };
const groups = { all: ask([]), renters: ask(['home']), similar: ask(E.WEALTH_TRAITS) };
// One light for each family: its first copy. [net worth in $1000s, renter?, weight, similar?]
const nw = m.meta.items.indexOf('networth'), f = m.meta.months.find(p => p.y === 2026 && p.m === 11), x = [Math.log(H.income * f.all * m.meta.to2025), H.age, Math.log(H.size)], c = [1.5, .05, .5], rent = [];
for (let i = 0; i < N; i++) if (d.s_ten[i] === 3) rent.push([c[0] * Math.abs(d.s_x[i] - x[0]) + 2 * d.s_x[N + i] + c[1] * Math.abs(d.s_x[2 * N + i] - x[1]) + c[2] * Math.abs(d.s_x[3 * N + i] - x[2]), i]);
rent.sort((a, b) => a[0] - b[0] || d.s_fam[a[1]] - d.s_fam[b[1]]);
const near = new Set(); for (const [, i] of rent) { if (near.size >= groups.similar.families && !near.has(d.s_fam[i])) break; near.add(d.s_fam[i]); }
const seen = new Set(), fam = [];
for (let i = 0; i < N; i++) { const k = d.s_fam[i]; if (seen.has(k)) continue; seen.add(k); fam.push([+(d.s_y[nw * N + i] / f.wealth / 1000).toFixed(1), +(d.s_ten[i] === 3), Math.round(d.s_w[i]), +near.has(k)]); }
// Every tree of the model, as the depth of each node in drawing order; a capital marks a leaf.
const trees = []; for (let t = 0; t < d.t_size.length; t++) { const s = m.start[t], end = m.start[t + 1]; let o = ''; const walk = (q, k) => { const leaf = d.t_var[q] === 255; o += String.fromCharCode((leaf ? 65 : 97) + Math.min(k, 25)); if (!leaf) { walk(q + 1, k + 1); walk(s + d.t_right[q], k + 1); } }; walk(s, 0); trees.push(o); if (o.length !== end - s) throw new Error('tree ' + t); }
// Where the family's own year of spending falls for three households: range, rank and margin, as on the page.
const SPENT = [9600, 5200, 27600, 5400, 0, 8800, 3900, 3100, 2400, 1500, 600, 7000], spent = SPENT.reduce((a, b) => a + b, 0);
const year = h => { const j = E.spending(m, Object.assign({}, when, h), SPENT, false, 20000), t = j.result.table[12]; for (let r = 1; r <= j.reps; r++) j.margin(r); return { q: [t.p10, t.p25, t.p50, t.p75, t.p90].map(Math.round), pct: Math.round(j.result.percentile[0][12]), margin: Math.round(2 * j.finish()[0][12]) }; };
const years = [year({ income: 40000, state: 'OH', tenure: 'renter', size: 1, kids: 0, age: 25, earners: 1 }), year(H), year({ income: 200000, state: 'CA', tenure: 'mortgage', size: 4, kids: 2, age: 45, earners: 2 })];
fs.writeFileSync(path.join(__dirname, '../out/data.js'), 'const DATA=' + JSON.stringify({ groups, fam, trees, spent, years, households: m.n, nodes: d.t_var.length }) + ';');
console.log(groups, 'families', fam.length, 'renters', fam.filter(v => v[1]).length, 'similar', fam.filter(v => v[3]).length, 'spent', spent, 'years', JSON.stringify(years), 'trees', trees.length, 'deepest', Math.max(...trees.map(t => Math.max(...[...t].map(q => (q.charCodeAt(0) & 31) - 1)))));

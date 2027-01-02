// The calculations of the comparison page. The same method as the R files answer.R and wealth.R;
// docs/model.md has the equations. No page code here, so that it also runs in tests.
(function (root) {
  const TYPES = { u8: Uint8Array, u16: Uint16Array, f32: Float32Array, f64: Float64Array };
  const CATS = ['food_home', 'food_away', 'housing', 'utilities', 'vehicles', 'transport_other', 'health', 'entertainment', 'clothing_care', 'education_childcare', 'contributions', 'other'];
  const VEHICLES = CATS.indexOf('vehicles'), HOUSING = CATS.indexOf('housing');
  const ASSETS = ['a_home', 'a_vehicles', 'a_bank', 'a_retirement', 'a_investments', 'a_other'];
  const DEBTS = ['d_home', 'd_vehicles', 'd_student', 'd_cards', 'd_other'];
  const INCOME_TRAITS = ['size', 'age', 'home', 'earners', 'prices'], WEALTH_TRAITS = ['age', 'income', 'home', 'size'];
  const LOW = 5000, QS = [.1, .25, .5, .75, .9], DRAWS = 4000, REPS = 44, REFIT = 2, WEALTH_EFF = 60;
  const LOG2 = Math.log(2);

  // ---------- data ----------
  function open(buffer) {
    const size = new DataView(buffer).getInt32(0, true), meta = JSON.parse(new TextDecoder().decode(new Uint8Array(buffer, 4, size))), d = {};
    if (meta.format !== 1) throw new Error('The page and its data do not match. Reload the page.');
    for (const [k, p] of Object.entries(meta.parts)) d[k] = new TYPES[p.type](buffer, 4 + size + p.at, p.n);
    const m = { meta, d, n: meta.n, P: 10 + 12, col: meta.order.map(k => CATS.indexOf(k)) };
    m.start = new Int32Array(d.t_size.length + 1);
    for (let t = 0; t < d.t_size.length; t++) m.start[t + 1] = m.start[t] + d.t_size[t];
    let s = 0;
    for (let i = 0; i < m.n; i++) s += d.h_w[i];
    m.meanWeight = s / m.n;
    prepare(m);
    return m;
  }

  // Follow one tree from its first node to a leaf. Variable 255 marks a leaf.
  function drop(d, s, F, o) {
    let q = s, v;
    while ((v = d.t_var[q]) !== 255) q = F[o + v] <= d.t_split[q] ? q + 1 : s + d.t_right[q];
    return q;
  }

  // Drop every surveyed household down every tree, and list the households in each leaf.
  function prepare(m) {
    const { d, n, P } = m, F = new Float64Array(n * P);
    for (let i = 0; i < n; i++) {
      for (let j = 0; j < 10; j++) F[i * P + j] = d.h_x[j * n + i];
      for (let k = 0; k < 12; k++) F[i * P + 10 + k] = d.h_u[k * n + i];
    }
    const T = d.t_size.length, N = m.start[T], leaf = new Int32Array(n);
    m.first = new Int32Array(N); m.count = new Int32Array(N); m.member = new Uint16Array(n * T);
    for (let g = 0; g < T; g++) {
      const s = m.start[g], e = m.start[g + 1];
      for (let i = 0; i < n; i++) { leaf[i] = drop(d, s, F, i * P); m.count[leaf[i]]++; }
      let c = g * n;
      for (let q = s; q < e; q++) { m.first[q] = c; c += m.count[q]; m.count[q] = 0; }
      for (let i = 0; i < n; i++) { const q = leaf[i]; m.member[m.first[q] + m.count[q]++] = i; }
    }
  }

  // ---------- small tools ----------
  function rng(a) {
    return () => {
      a = (a + 0x6D2B79F5) | 0;
      let t = Math.imul(a ^ (a >>> 15), 1 | a);
      t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
      return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
    };
  }
  const sum = a => { let s = 0; for (let i = 0; i < a.length; i++) s += a[i]; return s; };
  const known = v => v !== null && v !== undefined && !Number.isNaN(v);
  const effective = w => { let s = 0, q = 0; for (let i = 0; i < w.length; i++) { s += w[i]; q += w[i] * w[i]; } return s > 0 ? s * s / q : 0; };

  function quantiles(v, w, qs) {
    const o = Uint32Array.from(v.keys()).sort((a, b) => v[a] - v[b] || a - b), c = new Float64Array(o.length);
    let s = 0;
    for (let i = 0; i < o.length; i++) c[i] = s += w ? w[o[i]] : 1;
    return qs.map(q => {
      let lo = 0, hi = o.length - 1; // first place where the running weight reaches the target
      while (lo < hi) { const h = (lo + hi) >> 1; if (c[h] < q * s) lo = h + 1; else hi = h; }
      return v[o[lo]];
    });
  }

  // Share below, counting half of those exactly equal, from 0 to 100.
  function rank(v, y, w) {
    let below = 0, same = 0, all = 0;
    for (let i = 0; i < v.length; i++) { const e = w ? w[i] : 1; all += e; if (v[i] < y) below += e; else if (v[i] === y) same += e; }
    return 100 * (below + .5 * same) / all;
  }
  const shareAny = (v, w, test) => { let a = 0, s = 0; for (let i = 0; i < v.length; i++) { const e = w ? w[i] : 1; s += e; if (test(v[i])) a += e; } return 100 * a / s; };

  // ---------- entries ----------
  // Refuse what would otherwise get a wrong answer without an error. The form applies the same limits, with friendlier words.
  const amount = v => typeof v === 'number' && Number.isFinite(v) && v >= 0;
  function checkHousehold(h) {
    if (!h || typeof h !== 'object') throw new Error('household: give an object.');
    const whole = (k, lo, hi) => { if (!Number.isInteger(h[k]) || h[k] < lo || h[k] > hi) throw new Error(`${k}: give a whole number from ${lo} to ${hi}.`); };
    if (!amount(h.income)) throw new Error('income: give a number, 0 or more.');
    if (!['renter', 'mortgage', 'owned'].includes(h.tenure)) throw new Error('tenure: give renter, mortgage or owned.');
    whole('size', 1, 30); whole('kids', 0, h.size - 1); whole('age', 18, 110); whole('earners', 0, h.size);
    if (typeof h.urban !== 'boolean') throw new Error('urban: give true or false.');
  }
  // null or undefined = unknown
  function checkAmount(k, v) { if (v !== null && v !== undefined && !amount(v)) throw new Error(`${k}: give a number, 0 or more, or null if unknown.`); }
  function checkSimilar(similar, all) {
    if (!Array.isArray(similar)) throw new Error('similar: give a list of traits.');
    similar.forEach(k => { if (!all.includes(k)) throw new Error(`similar: unknown trait ${k}. Choose from ${all.join(', ')}.`); });
  }

  function month(m, h) {
    const p = m.meta.months.find(q => q.y === h.end_year && q.m === h.end_month);
    if (!p) throw new Error('Choose a month from the list.');
    return p;
  }
  // The ten traits the trees use.
  function traits(m, h) {
    const inc = h.income * month(m, h).all, low = inc < LOW, s = m.meta.states.find(q => q.id === h.state);
    if (!s) throw new Error('Choose a state.');
    return { log_inc: Math.log(low ? LOW : inc), low: +low, log_size: Math.log(h.size), kids: h.kids, age: h.age, earners: h.earners, owned: +(h.tenure === 'owned'), renter: +(h.tenure === 'renter'), urban: +h.urban, logp: s.logp };
  }
  const FEAT = ['log_inc', 'low', 'log_size', 'kids', 'age', 'earners', 'owned', 'renter', 'urban', 'logp'];

  // ---------- spending ----------
  // Simulated budgets in 2024 dollars, column by column in model order. rep 0 = main weights, 1 to 44 = replicates.
  function simulate(m, x, draws, rep, seed) {
    const { d, n } = m, T = m.meta.trees, r = rng(seed), w = rep ? d.h_rep.subarray((rep - 1) * n, rep * n) : d.h_w, eps = rep ? 1e-9 * m.meanWeight : 0;
    const Y = new Float32Array(draws * 12), f = new Float64Array(m.P);
    FEAT.forEach((k, j) => { f[j] = x[k]; });
    for (let z = 0; z < draws; z++) for (let k = 0; k < 12; k++) {
      const q = drop(d, m.start[k * T + Math.floor(r() * T)], f, 0), a = m.first[q], b = a + m.count[q];
      let s = 0;
      for (let j = a; j < b; j++) s += w[m.member[j]] + eps;
      let u = r() * s, j = a;
      while (j < b - 1 && (u -= w[m.member[j]] + eps) > 0) j++;
      const i = m.member[j];
      Y[k * draws + z] = d.h_y[k * n + i]; f[10 + k] = d.h_u[k * n + i];
    }
    return Y;
  }
  // The same budgets in the user's dollars: 12 categories in page order, total, total without vehicles, then 12 shares.
  function columns(m, Y, draws, factor) {
    const Z = [], total = new Float64Array(draws), rest = new Float64Array(draws);
    m.col.forEach((c, k) => { const v = Z[c] = new Float64Array(draws); for (let z = 0; z < draws; z++) v[z] = Y[k * draws + z] / factor[k]; });
    for (let c = 0; c < 12; c++) for (let z = 0; z < draws; z++) { total[z] += Z[c][z]; if (c !== VEHICLES) rest[z] += Z[c][z]; }
    Z.push(total, rest);
    for (let c = 0; c < 12; c++) Z.push(Z[c].map((v, z) => 100 * v / Math.max(total[z], 1)));
    return Z;
  }
  // One budget as 26 numbers in the same order; null = unknown.
  function entries(y) {
    const all = y.every(known), t = all ? sum(y) : null, nov = y.filter((v, c) => c !== VEHICLES);
    return [...y.map(v => known(v) ? v : null), t, nov.every(known) ? sum(nov) : null, ...y.map(v => all && t > 0 ? 100 * v / t : null)];
  }
  const near = (v, h) => Math.exp(-.5 * ((Math.log(Math.max(v, 1)) - Math.log(h)) / .15) ** 2);
  // Effective number of real surveyed households like this one.
  function support(m, x, housing) {
    const { d, n } = m, X = k => FEAT.indexOf(k) * n, w = [], h = m.col.indexOf(HOUSING) * n, size = Math.exp(x.log_size);
    const [a, b, c, e, g] = ['owned', 'renter', 'log_inc', 'log_size', 'age'].map(X);
    for (let i = 0; i < n; i++)
      if (d.h_x[a + i] === x.owned && d.h_x[b + i] === x.renter && Math.abs(d.h_x[c + i] - x.log_inc) <= LOG2 && Math.abs(Math.exp(d.h_x[e + i]) - size) <= 1.001 && Math.abs(d.h_x[g + i] - x.age) <= 15)
        w.push(d.h_w[i] * (housing ? near(d.h_y[h + i], housing) : 1));
    return effective(w);
  }
  // Three whole budgets: the simulated one most like the others near each level of total spending.
  function typical(Z, w) {
    return quantiles(Z[12], w, [.25, .5, .75]).map(c => {
      const i = Array.from(Z[12].keys()).sort((a, b) => Math.abs(Z[12][a] - c) - Math.abs(Z[12][b] - c) || a - b).slice(0, 60);
      const mid = CATS.map((k, j) => { const v = i.map(z => Z[j][z]).sort((a, b) => a - b); return (v[29] + v[30]) / 2; });
      let best = i[0], low = Infinity;
      for (const z of i) { const s = sum(mid.map((v, j) => Math.abs(Z[j][z] - v))); if (s < low) { low = s; best = z; } }
      return CATS.map((k, j) => Z[j][best]);
    });
  }
  // A budget as the form holds it: whole dollars a year (per 1) or a month (per 12); vehicles are always yearly.
  const asEntered = (b, per) => b.map((v, c) => { const p = c === VEHICLES ? 1 : per; return Math.round(v / p) * p; });

  // spend: 12 yearly amounts in page order, null = unknown. margin(r) adds replicate r; finish() gives the margins.
  function spending(m, h, spend, givenHousing, draws = DRAWS) {
    checkHousehold(h);
    if (!Array.isArray(spend) || spend.length !== 12) throw new Error('spend: give a list of 12 amounts, in the order of CATS.');
    CATS.forEach((k, c) => checkAmount(k, spend[c]));
    const x = traits(m, h), p = month(m, h), y = CATS.map((k, c) => known(spend[c]) ? spend[c] : null), pay = y[HOUSING];
    if (givenHousing && !(pay > 0)) throw new Error('Enter a housing payment above $0 to compare on housing cost.');
    const effect = support(m, x, givenHousing ? pay * p.f[m.col.indexOf(HOUSING)] : 0);
    const weights = Z => givenHousing ? Z[HOUSING].map(v => near(v, pay)) : null;
    const Z = columns(m, simulate(m, x, draws, 0, 1), draws, p.f), w = weights(Z);
    if (w && !(sum(w) > 0)) throw new Error('No similar households pay about that much for housing.');
    const weak = effect < 100 || (w !== null && effective(w) < 100);
    const budgets = typical(Z, w), sets = [y, ...[1, 12].flatMap(per => budgets.map(b => asEntered(b, per)))].map(entries);
    const ranks = (Z, w) => sets.map(s => s.map((v, k) => v === null || weak ? null : rank(Z[k], v, w)));
    const main = ranks(Z, w), square = main.map(s => s.map(() => 0));
    let done = 0;
    const table = Z.map((v, k) => { const q = quantiles(v, w, QS); return { yours: sets[0][k], p10: q[0], p25: q[1], p50: q[2], p75: q[3], p90: q[4], any: shareAny(v, w, a => a > 0) }; });
    return {
      result: { table, percentile: main, budgets, effect, weak, givenHousing: !!givenHousing, drawsUsed: w ? effective(w) : draws },
      reps: weak ? 0 : REPS,
      margin(r) {
        const Z = columns(m, simulate(m, x, DRAWS / 2, r, r + 1), DRAWS / 2, p.f), w = weights(Z);
        if (w && !(sum(w) > 0)) return;
        ranks(Z, w).forEach((s, i) => s.forEach((v, k) => { if (v !== null) square[i][k] += (v - main[i][k]) ** 2; }));
        done++;
      },
      finish: () => square.map((s, i) => s.map((v, k) => main[i][k] === null || !done ? null : REFIT * Math.sqrt(v / done)))
    };
  }

  // ---------- nearest households ----------
  function nearest(ids, dist, tie) {
    const D = Float64Array.from(ids, dist), o = Uint32Array.from(D.keys()).sort((a, b) => D[a] - D[b] || (tie ? tie(ids[a], ids[b]) : 0) || a - b);
    return { ids: Uint32Array.from(o, a => ids[a]), D: Float64Array.from(o, a => D[a]) };
  }
  // How many of the nearest are needed to reach `target` effective households. ties: also take everyone equally close.
  function reach(D, w, target, copies, ties) {
    let s = 0, q = 0, k = 0, eff = 0;
    for (; k < D.length; k++) { s += w(k); q += w(k) ** 2; eff = s * s / q / copies; if (eff >= target) break; }
    k = Math.min(k + 1, D.length);
    if (ties) { const e = D[k - 1] + 1e-9; while (k < D.length && D[k] <= e) k++; }
    return { k, eff };
  }

  // similar: the traits to match on; the rest are pooled over.
  function income(m, h, similar = INCOME_TRAITS) {
    checkHousehold(h); checkSimilar(similar, INCOME_TRAITS);
    const { d, n } = m, x = traits(m, h), f = month(m, h).all, on = k => similar.includes(k), all = INCOME_TRAITS.every(on), X = (k, i) => d.h_x[FEAT.indexOf(k) * n + i], ids = [];
    const dw = [['log_size', on('size') ? 1.6 : 0], ['kids', on('size') ? .35 : 0], ['age', on('age') ? .05 : 0], ['earners', on('earners') ? .8 : 0], ['logp', on('prices') ? 4 : 0]];
    for (let i = 0; i < n; i++) if (d.h_w[i] > 0 && (!on('home') || (X('owned', i) === x.owned && X('renter', i) === x.renter))) ids.push(i);
    const g = nearest(ids, i => { let s = 0; for (const [k, c] of dw) s += c * Math.abs(X(k, i) - x[k]); return s; });
    const { k, eff } = reach(g.D, a => d.h_w[g.ids[a]], 200, 1, !all), j = g.ids.subarray(0, k), raw = Float64Array.from(j, i => d.h_w[i]), s = sum(raw), w = raw.map(v => v / s);
    const within = (t, r) => sum(w.filter((v, a) => Math.abs(X(t, j[a]) - x[t]) <= r));
    let size = 0;
    j.forEach((i, a) => { size += w[a] * Math.abs(X('log_size', i) - x.log_size); });
    const weak = eff < 200 - 1e-6 || (on('size') && size > Math.log(1.25)) || (on('age') && within('age', 15) < .7) || (on('earners') && within('earners', 1) < .7);
    const v = Float64Array.from(j, i => d.h_income[i] / f), q = quantiles(v, w, QS), pc = rank(v, h.income, w);
    let e = 0;
    for (let r = 0; r < REPS; r++) { const u = Float64Array.from(j, i => d.h_rep[r * n + i]); if (sum(u) > 0) e += (rank(v, h.income, u) - pc) ** 2; }
    return { yours: h.income, p10: q[0], p25: q[1], p50: q[2], p75: q[3], p90: q[4], percentile: weak ? null : pc, se: weak ? null : Math.sqrt(e / REPS), effect: effective(w), households: k, weak };
  }

  // own: amounts by name, null = unknown. The five copies of a family count once.
  function wealth(m, h, own, spent, similar = WEALTH_TRAITS) {
    checkHousehold(h); checkSimilar(similar, WEALTH_TRAITS); checkAmount('spent', spent);
    if (!own || typeof own !== 'object') throw new Error('own: give an object of balances by name.');
    Object.keys(own).forEach(k => { if (!ASSETS.includes(k) && !DEBTS.includes(k)) throw new Error(`own: unknown name ${k}.`); checkAmount(k, own[k]); });
    const { d } = m, N = d.s_w.length, ITEMS = m.meta.items, on = k => similar.includes(k), ties = !WEALTH_TRAITS.every(on), p = month(m, h);
    const y = {}, total = ks => ks.every(k => known(own[k])) ? sum(ks.map(k => own[k])) : null;
    ITEMS.forEach(k => { y[k] = known(own[k]) ? own[k] : null; });
    y.assets = total(ASSETS); y.debts = total(DEBTS); y.networth = y.assets === null || y.debts === null ? null : y.assets - y.debts;
    const inc = h.income * p.all * m.meta.to2025, low = +(inc < LOW), x = [Math.log(Math.max(inc, LOW)), low, h.age, Math.log(h.size)], ten = ['mortgage', 'owned', 'renter'].indexOf(h.tenure) + 1;
    const c = [on('income') ? 1.5 : 0, on('income') ? 2 : 0, on('age') ? .05 : 0, on('size') ? .5 : 0], ids = [];
    for (let i = 0; i < N; i++) if (!on('home') || d.s_ten[i] === ten) ids.push(i);
    const near = nearest(ids, i => { let s = 0; for (let t = 0; t < 4; t++) s += c[t] * Math.abs(d.s_x[t * N + i] - x[t]); return s; }, (a, b) => d.s_fam[a] - d.s_fam[b]);
    // Matches are chosen again for each set of weights; households with no weight are left out first.
    const match = weight => {
      const keep = []; near.ids.forEach((i, a) => { if (weight(i) > 0) keep.push(a); });
      const { k } = reach(Float64Array.from(keep, a => near.D[a]), a => weight(near.ids[keep[a]]), WEALTH_EFF, 5, ties);
      const j = Uint32Array.from(keep.slice(0, k), a => near.ids[a]), raw = Float64Array.from(j, weight), s = sum(raw);
      return { j, w: raw.map(v => v / s) };
    };
    const g = match(i => d.s_w[i]), part = test => sum(g.w.filter((v, a) => test(g.j[a]))), byFamily = new Map();
    g.j.forEach((i, a) => byFamily.set(d.s_fam[i], (byFamily.get(d.s_fam[i]) || 0) + g.w[a]));
    const effect = effective([...byFamily.values()]);
    const weak = effect < WEALTH_EFF - 1 || (on('income') && part(i => Math.abs(d.s_x[i] - x[0]) <= LOG2 && d.s_x[N + i] === low) < .7) || (on('age') && part(i => Math.abs(d.s_x[2 * N + i] - x[2]) <= 15) < .7);
    const debt = ITEMS.indexOf('debts') * N, value = (t, j) => Float64Array.from(j, i => d.s_y[t * N + i] / p.wealth), ratios = j => Float64Array.from(j, i => d.s_inc[i] > 0 ? d.s_y[debt + i] / d.s_inc[i] * 100 : Infinity);
    const ratio = h.income > 0 && y.debts !== null ? 100 * y.debts / h.income : null;
    const ranks = (j, w) => [...ITEMS.map((k, t) => y[k] === null ? null : rank(value(t, j), y[k], w)), ratio === null ? null : rank(ratios(j), ratio, w)];
    const main = ranks(g.j, g.w), copies = [], square = main.map(() => 0);
    for (let c = 1; c <= 5; c++) { const a = [...g.j.keys()].filter(a => d.s_imp[g.j[a]] === c); copies.push(ranks(a.map(b => g.j[b]), a.map(b => g.w[b]))); }
    const F = m.meta.families, R = d.s_rep.length / F;
    let done = 0;
    const table = {};
    ITEMS.forEach((k, t) => { const v = value(t, g.j), q = quantiles(v, g.w, QS); table[k] = { yours: y[k], p10: q[0], p25: q[1], p50: q[2], p75: q[3], p90: q[4], any: shareAny(v, g.w, a => a !== 0), percentile: weak ? null : main[t] }; });
    const rq = quantiles(ratios(g.j), g.w, [.25, .5, .75]);
    return {
      result: { table, ratio: { yours: ratio, p25: rq[0], p50: rq[1], p75: rq[2], percentile: weak ? null : main[ITEMS.length] }, months: spent > 0 && y.a_bank !== null ? y.a_bank / (spent / 12) : null, families: byFamily.size, effect, weak },
      reps: weak || main.every(v => v === null) ? 0 : R,
      margin(r) {
        const a = match(i => d.s_rep[(r - 1) * F + d.s_fam[i] - 1]);
        ranks(a.j, a.w).forEach((v, t) => { if (v !== null) square[t] += (v - main[t]) ** 2; });
        done++;
      },
      finish() {
        const se = main.map((v, t) => {
          if (v === null || weak || !done) return null;
          const c = copies.map(q => q[t]), mean = sum(c) / 5;
          return Math.sqrt(1.2 * sum(c.map(q => (q - mean) ** 2)) / 4 + square[t] / done);
        }), o = { ratio: se[ITEMS.length] };
        ITEMS.forEach((k, t) => { o[k] = se[t]; });
        return o;
      }
    };
  }

  root.Engine = { open, spending, income, wealth, asEntered, CATS, ASSETS, DEBTS, INCOME_TRAITS, WEALTH_TRAITS };
})(typeof module === 'object' ? module.exports : self);

// Trial engine: the spending model from docs/model.md, in plain JavaScript.
(function (root) {
  const K = { u8: Uint8Array, u16: Uint16Array, i32: Int32Array, f32: Float32Array, f64: Float64Array };

  function rng(a) {
    return () => {
      a = (a + 0x6D2B79F5) | 0;
      let t = Math.imul(a ^ (a >>> 15), 1 | a);
      t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
      return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
    };
  }

  // get(name) returns a promise of an ArrayBuffer.
  async function load(get, check) {
    const meta = JSON.parse(new TextDecoder().decode(await get('meta.json'))), d = {};
    const names = Object.keys(meta.parts).filter(k => check || !k.startsWith('check'));
    await Promise.all(names.map(async k => { d[k] = new K[meta.parts[k].type](await get(k + '.bin')); }));
    const T = meta.order.length * meta.trees;
    d.start = new Int32Array(T + 1);
    for (let t = 0; t < T; t++) d.start[t + 1] = d.start[t] + d.t_size[t];
    return { meta, d, n: meta.n, P: 10 + meta.order.length };
  }

  // Follow one tree from its first node to a leaf. Variable 255 marks a leaf.
  function drop(d, s, F, o) {
    let q = s, v;
    while ((v = d.t_var[q]) !== 255) q = F[o + v] <= d.t_split[q] ? q + 1 : s + d.t_right[q];
    return q;
  }

  // Drop every surveyed household down every tree, and list the households in each leaf.
  function prepare(m) {
    const { d, n, P } = m, T = m.meta.trees, F = new Float64Array(n * P);
    for (let i = 0; i < n; i++) {
      for (let j = 0; j < 10; j++) F[i * P + j] = d.h_x[j * n + i];
      for (let k = 0; k < 12; k++) F[i * P + 10 + k] = d.h_u[k * n + i];
    }
    const N = d.start[d.start.length - 1], leaf = new Int32Array(n);
    m.first = new Int32Array(N); m.count = new Int32Array(N); m.member = new Uint16Array(n * T * 12);
    for (let g = 0; g < T * 12; g++) {
      const s = d.start[g], e = d.start[g + 1];
      for (let i = 0; i < n; i++) { leaf[i] = drop(d, s, F, i * P); m.count[leaf[i]]++; }
      let c = g * n;
      for (let q = s; q < e; q++) { m.first[q] = c; c += m.count[q]; m.count[q] = 0; }
      for (let i = 0; i < n; i++) { const q = leaf[i]; m.member[m.first[q] + m.count[q]++] = i; }
      if (m.onleaf) m.onleaf(g, leaf);
    }
    return m;
  }

  // Simulated budgets in 2024 dollars, column by column. rep 0 = main weights, 1 to 44 = replicates.
  function simulate(m, x, draws, rep, seed) {
    const { d, n } = m, T = m.meta.trees, r = rng(seed), w = d.h_w.subarray(rep * n, (rep + 1) * n);
    const Y = new Float32Array(draws * 12), f = new Float64Array(m.P);
    for (let j = 0; j < 10; j++) f[j] = x[j];
    let sum = 0;
    for (let i = 0; i < n; i++) sum += d.h_w[i];
    const eps = rep ? 1e-9 * sum / n : 0;
    for (let z = 0; z < draws; z++) for (let k = 0; k < 12; k++) {
      const q = drop(d, d.start[k * T + Math.floor(r() * T)], f, 0), a = m.first[q], b = a + m.count[q];
      let s = 0;
      for (let j = a; j < b; j++) s += w[m.member[j]] + eps;
      let u = r() * s, j = a;
      while (j < b - 1 && (u -= w[m.member[j]] + eps) > 0) j++;
      const i = m.member[j];
      Y[k * draws + z] = d.h_y[k * n + i]; f[10 + k] = d.h_u[k * n + i];
    }
    return Y;
  }

  function percentiles(Y, draws, y, fac) {
    const out = [], tot = new Float64Array(draws);
    let yt = 0;
    const rank = (get, v) => {
      let c = 0;
      for (let z = 0; z < draws; z++) { const e = get(z); c += e < v ? 1 : e === v ? .5 : 0; }
      return 100 * c / draws;
    };
    for (let k = 0; k < 12; k++) {
      yt += y[k];
      for (let z = 0; z < draws; z++) tot[z] += Y[k * draws + z] / fac[k];
      out.push(rank(z => Y[k * draws + z] / fac[k], y[k]));
    }
    out.push(rank(z => tot[z], yt));
    out.middle = Float64Array.from(tot).sort()[draws >> 1];
    return out;
  }

  function margins(m, x, y, main) {
    const s = new Float64Array(13);
    for (let r = 1; r <= 44; r++)
      percentiles(simulate(m, x, 2000, r, r + 1), 2000, y, m.meta.factor).forEach((p, k) => { s[k] += (p - main[k]) ** 2; });
    return Array.from(s, v => 2 * Math.sqrt(v / 44));
  }

  root.Engine = { load, prepare, simulate, percentiles, margins };
})(typeof module === 'object' ? module.exports : window);

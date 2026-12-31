// "Compared with whom?" frame(t) draws the picture for any second t, the same way every time.
// Data: out/data.js (from the app's own model file). Clock: out/timing.js (from the recorded voice).
'use strict';
const W = 1920, H = 1080, cv = document.getElementById('c'), ctx = cv.getContext('2d', { alpha: false });
let g = ctx;
const INK = '#17313a', TEAL = '#0a5f73', BAR = '#98cad2', YOU = '#b5174f', HOT = '#ff4d8d', LAMP = '#ffd08a', PALE = '#d9ecee';

// ---------- tools ----------
const clamp = (v, a = 0, b = 1) => Math.min(b, Math.max(a, v)), mix = (a, b, k) => a + (b - a) * k;
const ease = k => { k = clamp(k); return k * k * k * (k * (6 * k - 15) + 10); }, out = k => 1 - (1 - clamp(k)) ** 3, prog = (t, a, d) => clamp((t - a) / d), run = (t, a, d) => ease((t - a) / d);
const seen = (t, a, b, i = .5, o = .5) => Math.min(ease((t - a) / i), 1 - ease((t - (b - o)) / o));
const hash = n => { let x = Math.imul(n + 1, 0x9E3779B1) ^ 0x5bd1e995; x = Math.imul(x ^ (x >>> 15), 0x85ebca6b); x = Math.imul(x ^ (x >>> 13), 0xc2b2ae35); return ((x ^ (x >>> 16)) >>> 0) / 4294967296; };
const rgb = h => h[0] === 'r' ? h.match(/\d+/g).map(Number) : [1, 3, 5].map(i => parseInt(h.slice(i, i + 2), 16)), blend = (a, b, k) => { const p = rgb(a), q = rgb(b); return `rgb(${p.map((v, i) => Math.round(mix(v, q[i], k))).join(',')})`; };
const L = id => TIMING.lines[id];
// The moment a word is spoken. nth counts repeats of the word in its line.
function at(id, word, nth = 0) { const l = L(id), k = l.words.filter(w => w[0].toLowerCase().replace(/[^a-z0-9'-]/g, '').startsWith(word)); if (!k[nth]) { console.warn('no word', id, word); return mix(l.start, l.end, .5); } return k[nth][1]; }
const DUR = TIMING.duration;
function text(s, x, y, size, o = {}) { g.save(); g.globalAlpha *= o.a ?? 1; g.font = `${o.w || 600} ${size}px "Public Sans"`; g.textAlign = o.al || 'center'; g.textBaseline = o.base || 'alphabetic'; g.letterSpacing = (o.ls ?? -.012 * size) + 'px'; if (o.shadow) { g.shadowColor = o.shadow; g.shadowBlur = o.blur || 24; } g.fillStyle = o.c || '#fff'; g.fillText(s, x, y); g.restore(); }
const width = (s, size, w = 600) => { g.save(); g.font = `${w} ${size}px "Public Sans"`; g.letterSpacing = -.012 * size + 'px'; const v = g.measureText(s).width; g.restore(); return v; };
const sheet = (w, h, draw) => { const c = document.createElement('canvas'); c.width = w; c.height = h; const k = g; g = c.getContext('2d'); draw(g); g = k; return c; };
const glow = col => sheet(128, 128, q => { const p = rgb(col).join(','), r = q.createRadialGradient(64, 64, 0, 64, 64, 64); [[0, 1], [.08, .75], [.2, .32], [.45, .09], [1, 0]].forEach(([s, a]) => r.addColorStop(s, `rgba(${p},${a})`)); q.fillStyle = r; q.fillRect(0, 0, 128, 128); });
const GLOW = { lamp: glow(LAMP), cool: glow('#9fe3ee'), hot: glow(HOT), white: glow('#ffffff') };
const spark = (s, x, y, r, a) => { if (a <= .004 || r <= 0) return; g.globalAlpha = Math.min(1, a); g.drawImage(s, x - r, y - r, 2 * r, 2 * r); };
const add = f => { g.save(); g.globalCompositeOperation = 'lighter'; f(); g.restore(); };

// ---------- sky ----------
const NIGHT = ['#020b10', '#062029', '#0d3a47', '#17596a'], DUSK = ['#04161e', '#0a3340', '#1b6274', '#58a0a8'], DAWN = ['#0b3f50', '#2b7f8f', '#9cc7c6', '#ffdcae'], BLACK = ['#010507', '#020a0e', '#04141a', '#072028'];
function sky(a, b, k, hor = 700) { const r = g.createLinearGradient(0, 0, 0, Math.max(200, hor)); [0, .45, .82, 1].forEach((s, i) => r.addColorStop(s, blend(a[i], b[i], k))); g.fillStyle = r; g.fillRect(0, 0, W, H); }
const STARS = Array.from({ length: 420 }, (_, i) => [hash(i * 7) * W, hash(i * 7 + 1) ** 1.4 * 800, .5 + hash(i * 7 + 2) * 1.3, hash(i * 7 + 3) * 6.28]);
function stars(t, a, hor = 700, dy = 0) { if (a <= 0) return; g.save(); g.fillStyle = '#dff3f6'; for (const [x, y, r, p] of STARS) { const yy = y + dy; if (yy > hor) continue; g.globalAlpha = a * (.35 + .3 * Math.sin(t * 1.3 + p)) * clamp((hor - yy) / 260); g.beginPath(); g.arc(x, yy, r, 0, 6.3); g.fill(); } g.restore(); }

// ---------- one house ----------
// x, y: the middle of its base. s: height. lit: 0..1.
function house(x, y, s, lit, o = {}) {
  const w = s * .92, eave = y - s * .56, wall = o.wall || '#0b2831', roof = o.roof || '#071d25', c = o.light || LAMP;
  g.save(); g.globalAlpha *= o.a ?? 1;
  g.fillStyle = roof; g.fillRect(x + w * .2, y - s * .98, w * .11, s * .3);
  g.fillStyle = wall; g.beginPath(); g.moveTo(x - w * .43, y); g.lineTo(x - w * .43, eave); g.lineTo(x, y - s * .97); g.lineTo(x + w * .43, eave); g.lineTo(x + w * .43, y); g.fill();
  g.strokeStyle = roof; g.lineWidth = s * .055; g.lineCap = 'round'; g.lineJoin = 'round'; g.beginPath(); g.moveTo(x - w * .52, eave + s * .05); g.lineTo(x, y - s); g.lineTo(x + w * .52, eave + s * .05); g.stroke();
  const win = (wx, wy, ww, wh) => { g.fillStyle = blend('#0a2027', c, lit); g.fillRect(wx, wy, ww, wh); if (s > 90) { g.strokeStyle = roof; g.lineWidth = s * .012; g.strokeRect(wx, wy, ww, wh); } };
  win(x - w * .33, y - s * .46, w * .4, s * .3);
  if (s > 60) { // a family at the window, a door, an attic light
    g.save(); g.beginPath(); g.rect(x - w * .33, y - s * .46, w * .4, s * .3); g.clip(); g.fillStyle = blend('#07181e', '#6b3a1e', lit * .9);
    const crowd = { 0: [], 1: [[-.13, .22, .036]], 3: [[-.24, .215, .034], [-.12, .235, .036], [-.015, .15, .029]], 4: [[-.27, .215, .032], [-.17, .235, .033], [-.075, .165, .028], [.01, .13, .026]] }[o.people ?? 3];
    for (const [px, ph, pr] of crowd) { const cx = x + w * px, hy = y - s * .16 - s * ph; g.beginPath(); g.arc(cx, hy, s * pr, 0, 6.3); g.fill(); g.beginPath(); g.ellipse(cx, hy + s * pr * 3.6, s * pr * 1.9, s * pr * 2.7, 0, 0, 6.3); g.fill(); }
    g.restore(); g.strokeStyle = roof; g.lineWidth = s * .011; g.beginPath(); g.moveTo(x - w * .13, y - s * .46); g.lineTo(x - w * .13, y - s * .16); g.moveTo(x - w * .33, y - s * .33); g.lineTo(x + w * .07, y - s * .33); g.stroke();
    g.fillStyle = blend('#061820', o.door || YOU, .85); g.fillRect(x + w * .17, y - s * .36, w * .16, s * .36); g.fillStyle = c; g.globalAlpha *= .9; g.beginPath(); g.arc(x + w * .295, y - s * .17, s * .01, 0, 6.3); g.fill();
    g.fillStyle = blend('#0a2027', c, lit * .8); g.beginPath(); g.arc(x, y - s * .69, s * .055, 0, 6.3); g.fill();
  }
  g.restore();
}

// ---------- the families: one light for each of the 4,360 ----------
const FAR = 2500, OUR = { Z: 760, X: 0 }, hill = (X, Z) => 13 * Math.sin(X * .0047 + 1.1) * Math.sin(Z * .0036) + 20 * Math.sin(Z * .0021 + X * .0016) + 5 * Math.sin(X * .017 + Z * .009);
const rise = v => v >= 0 ? 16 + 39 * Math.asinh(v) : -16 - 34 * Math.asinh(-v); // height on the slope for a net worth of v thousand dollars
const F = DATA.fam.map(([nw, rent, w, sim], i) => { const Z = 150 + (FAR - 150) * hash(i * 5) ** .8; let X = (hash(i * 5 + 1) - .5) * 2 * (Z * .98 + 160); if (Math.abs(X) < 34 && Z < OUR.Z + 60) X += (X < 0 ? -1 : 1) * 40; return { i, nw, rent, w, sim, X, Z, y: hill(X, Z), u: hash(i * 5 + 2), d: hash(i * 5 + 3), e: hash(i * 5 + 4), p: {} }; });
for (const [k, keep] of [['all', () => true], ['renters', f => f.rent], ['similar', f => f.sim]]) { const v = F.filter(keep).sort((a, b) => a.nw - b.nw || a.e - b.e), all = v.reduce((s, f) => s + f.w, 0); let c = 0; for (const f of v) { f.p[k] = (c + f.w / 2) / all; c += f.w; } }
const mean = F.reduce((s, f) => s + f.w, 0) / F.length; F.forEach(f => { f.s = clamp(Math.sqrt(f.w / mean), .34, 1.7); }); F.sort((a, b) => b.Z - a.Z);
F.filter(f => f.sim).sort((a, b) => a.nw - b.nw).forEach((f, i) => { f.lane = [0, 3, 1, 4, 2][i % 5]; });
const PCT = { all: DATA.groups.all.pct / 100, renters: DATA.groups.renters.pct / 100, similar: DATA.groups.similar.pct / 100 }, US = 69.8;
const LX = p => 150 + 1620 * p, BASE = 770;
const slope = (f, k) => k === 'similar' ? [LX(f.p[k]), BASE - 14 - f.lane * 58 - 16 * f.u] : [LX(f.p[k]), BASE - rise(f.nw) * (.05 + .95 * f.u)];

// The map: a tilted view of the United States. Places come from src/geo.py; the survey does not give them.
const mapXY = ([u, v]) => { const q = v / GEO.h, p = mix(.8, 1, q); return [W / 2 + (u - .5) * 1590 * p, 262 + 760 * (.84 * q + .16 * q * q)]; };
F.forEach(f => { f.m = mapXY(GEO.pts[f.i]); }); const HOME = mapXY(GEO.home);
const LAND = GEO.states.map(q => { const p = new Path2D(); for (const ring of q.rings) { ring.forEach((v, i) => { const [x, y] = mapXY(v); i ? p.lineTo(x, y) : p.moveTo(x, y); }); p.closePath(); } return { p, ca: q.ca }; });
// z: 0 = standing on the land, 1 = the whole country. One pull-back about the family's house, 40 times over.
function zoom(z, p) { const k = ease(z); return { z, hx: mix(p[0], HOME[0], k), hy: mix(p[1], HOME[1], k), map: Math.exp(mix(Math.log(40), 0, k)), land: Math.exp(-Math.log(40) * k), la: 1 - ease(z * 2.9), ma: ease((z - .04) / .36), p }; }
function country(q, a, ca) { if (a * q.ma <= 0) return; g.save(); g.translate(q.hx, q.hy); g.scale(q.map, q.map); g.translate(-HOME[0], -HOME[1]); g.lineJoin = 'round'; for (const l of LAND) { g.globalAlpha = a * q.ma; g.fillStyle = l.ca ? blend('#0d3947', '#5a2342', ca) : '#0d3947'; g.fill(l.p); g.strokeStyle = '#3f8494'; g.lineWidth = 1.5 / q.map; g.stroke(l.p); } const c = LAND.find(l => l.ca); g.globalAlpha = a * q.ma * ca; g.strokeStyle = HOT; g.lineWidth = 3.2 / q.map; g.stroke(c.p); g.restore(); }

// The camera over the land: our house stays where `sy` says while the camera backs away.
function camera(k) { const dist = Math.exp(mix(Math.log(17.5), Math.log(OUR.Z), k)), h0 = hill(OUR.X, OUR.Z), up = mix(3.4, 430, k ** 1.7), sy = mix(842, 700, ease(k)), f = 1000; return { cz: OUR.Z - dist, y: h0 + up, hor: sy - up * f / dist, f, cx: 5.6 * (1 - ease(k * 3)) }; }
const cast = (c, X, y, Z) => { const d = Z - c.cz; return d < 6 ? null : [W / 2 + (X - c.cx) * c.f / d, c.hor + (c.y - y) * c.f / d, c.f / d]; };
function ground(c, a, b) { // ridges from far to near
  for (let j = 0; j < 15; j++) { const Z = FAR * (1 - j / 15) ** 1.7 + c.cz + 9, col = blend(a, b, j / 14); g.fillStyle = col; g.beginPath(); g.moveTo(-10, H + 10); let any = false; for (let x = -10; x <= W + 40; x += 24) { const X = c.cx + (x - W / 2) * (Z - c.cz) / c.f, p = cast(c, X, hill(X, Z), Z); if (p) { g.lineTo(x, Math.min(p[1], H + 10)); any = true; } } g.lineTo(W + 40, H + 10); if (any) g.fill(); }
}
// morph: 0 = on the land, 1 = on the slope. lit(f): brightness.
function families(t, c, q, morph, from, to, flow, lit, big = 0) {
  const list = [];
  for (const f of F) {
    const b = lit(f); if (b <= .003 && morph > .5) continue;
    let x, y, s; const m = ease(clamp(morph * 1.5 - f.d * .5));
    if (q.la > 0 && morph <= 0) { const p = cast(c, f.X, f.y, f.Z); if (p) { const X = q.hx + (p[0] - q.p[0]) * q.land, Y = q.hy + (p[1] - q.p[1]) * q.land, S0 = 7.6 * p[2] * q.land; if (X > -90 && X < W + 90 && Y > -90 && Y - S0 < H) list.push([X, Y, S0, b * q.la, f, 0]); } }
    if (q.ma <= 0) continue; const w = q.ma;
    [x, y] = [q.hx + (f.m[0] - HOME[0]) * q.map, q.hy + (f.m[1] - HOME[1]) * q.map]; s = 5.2 * f.s;
    if (m > 0) { const A = f.p[from] === undefined ? null : slope(f, from), B = f.p[to] === undefined ? A : slope(f, to), k = ease(clamp(flow * 1.4 - f.d * .4)); if (!A) continue; const X = mix(A[0], B[0], k), Y = mix(A[1], B[1], k) - 46 * Math.sin(Math.PI * k) * (f.e + .2); x = mix(x, X, m); y = mix(y, Y, m) - 150 * Math.sin(Math.PI * m) * (.3 + f.e); s = mix(s, mix(9.5 * f.s, 46, big * (f.sim ? 1 : 0)), m); }
    if (x < -90 || x > W + 90 || y < -90 || y - s > H) continue;
    list.push([x, y, s, b * w, f, m]);
  }
  if (big > 0) list.sort((a, b) => a[1] - b[1]);
  for (const [x, y, s, b, f, m] of list) if (s > 13) house(x, y, s, b * .92, { a: m > .5 ? clamp(b * 1.6) : q.la, people: 0, door: '#1d4753', wall: m > .5 ? '#2f6473' : '#0b2831', roof: m > .5 ? '#1d4a57' : '#071d25' }); else if (s > 3.4 && q.ma <= 0) { g.fillStyle = '#08222b'; g.globalAlpha = q.la; g.fillRect(x - s * .4, y - s * .6, s * .8, s * .6); g.beginPath(); g.moveTo(x - s * .5, y - s * .55); g.lineTo(x, y - s); g.lineTo(x + s * .5, y - s * .55); g.fill(); g.globalAlpha = 1; }
  add(() => { for (const [x, y, s, b, f, m] of list) { const tw = b * (.86 + .14 * Math.sin(t * 2.1 + f.e * 50)); spark(m > .5 && f.nw < 0 && !big ? GLOW.cool : GLOW.lamp, x, y - s * .35, s > 13 ? s * 1.5 : clamp(s * 1.5, 4.2, 22), tw * (s > 13 ? .4 : .92)); if (s <= 13) { g.globalAlpha = Math.min(1, tw); g.fillStyle = '#ffe9c4'; const q = Math.max(1.3, s * .24); g.fillRect(x - q / 2, y - s * .42, q, q); } } });
}
// Our family: the one house with a red light over it.
function ours(t, x, y, s, a, beam = 0) { add(() => { spark(GLOW.hot, x, y - s * .45, s * 3.1, .75 * a); if (beam > 0) { const r = g.createLinearGradient(0, y - s, 0, y - s - 430 * beam); r.addColorStop(0, 'rgba(255,77,141,.75)'); r.addColorStop(1, 'rgba(255,77,141,0)'); g.globalAlpha = a; g.fillStyle = r; g.fillRect(x - 1.8, y - s - 430 * beam, 3.6, 430 * beam); } }); house(x, y, s, 1, { a, wall: YOU, roof: '#7d0c35', light: '#ffe1ea', door: '#ffffff' }); }
const OUTLINE = (() => { const r = []; for (let i = 0; i <= 60; i++) r.push(i / 60); return r; })();

function vignette() { const r = g.createRadialGradient(W / 2, H / 2, 520, W / 2, H / 2, 1180); r.addColorStop(0, 'rgba(0,0,0,0)'); r.addColorStop(1, 'rgba(0,0,0,.42)'); g.fillStyle = r; g.fillRect(0, 0, W, H); }
const ord = n => { const v = Math.round(n), q = v % 100; return v + (q > 10 && q < 14 ? 'th' : ['th', 'st', 'nd', 'rd'][v % 10] || 'th'); };

// ---------- 1 to 4: the family, the crowd, the title, the slope ----------
const T = {}; // the moments the picture turns on
function moments() {
  T.back = at('n04', 'compared') - .9; T.title = at('n04', 'compared') - .1; T.mapIn = T.title + 2.5; T.titleEnd = T.mapIn + 1.1;
  T.line = L('n05').end + .15; T.here = at('n06', 'here') - .1; T.r1 = at('n06', 'thirty-second') - .1; T.dark = at('n07', 'so') - .1; T.flow2 = L('n07').end + .1; T.r2 = at('n08', 'seventy') - .1;
  T.pick = at('n09', 'keep') + .2; T.flow3 = L('n09').end + .15; T.r3 = L('n10').start; T.three = L('n10').end + 1.25; T.turn = at('n11', 'only') - .1; T.spend = L('n12').start - 1.1; T.page = L('n13').start - 1.5;
  T.under = L('n19').start - 1.3; T.crowd = L('n21').start - 1.7; T.down = L('n21').end + .1; T.ask = at('n22', 'compared') - .1; T.end = L('n22').end + 2.1;
}
function counter(t, x, y, value, label, sub, a) { if (a <= 0) return; g.save(); g.globalAlpha *= a; text(ord(value), x, y, 118, { w: 800, shadow: 'rgba(2,11,16,.9)', blur: 30 }); text(label, x, y + 48, 33, { w: 600, c: '#ffd9e6', shadow: 'rgba(2,11,16,1)', blur: 16 }); if (sub) text(sub, x, y + 88, 26, { w: 400, c: PALE, shadow: 'rgba(2,11,16,1)', blur: 16 }); g.restore(); }
function sceneCrowd(t) {
  const k = ease((t - T.back) / (T.mapIn + 1.8 - T.back)), drift = run(t, L('n01').start - 3, 26) * .035, c = camera(clamp(k * .8 + drift)), m = prog(t, T.line, 3.5), flat = ease(m), p = cast(c, OUR.X, hill(OUR.X, OUR.Z), OUR.Z), q = zoom(prog(t, T.mapIn, 3.4), p), up = Math.max(flat, ease(q.z * 1.6));
  sky(NIGHT, BLACK, up * .45, mix(clamp(c.hor + 60, 200, 900), 1250, up)); stars(t, 1 - up * .5, mix(clamp(c.hor + 30, 0, 900), 900, up), -k * 60);
  if (q.la > 0) { g.save(); g.globalAlpha = 1 - ease(q.z * 2.6); ground(c, '#0f3f4c', '#04151b'); g.restore(); }
  country(q, 1 - ease(m * 1.7), run(t, L('n05').start - .6, .8) * (1 - run(t, at('n05', 'four') + .6, 1)));
  const wake = t - (T.title - .2), f2 = prog(t, T.flow2, 2.3), f3 = prog(t, T.flow3, 2.4), two = t >= T.flow3;
  families(t, c, q, m, two ? 'renters' : 'all', two ? 'similar' : 'renters', two ? f3 : f2, f => {
    const d = Math.hypot(f.X - OUR.X, f.Z - OUR.Z); let b = clamp((wake * 620 - d) / 160) ; b = Math.max(b, 0); if (q.z > 0) b = Math.max(b, ease(q.z * 3));
    if (!f.rent) b *= mix(1, .0, ease((t - T.dark - 1.35 * clamp(f.p.all) - .3 * f.e) / .5)); else if (!f.sim) b *= mix(1, 0, ease((t - T.pick - (T.flow3 - T.pick - .7) * f.e) / .5));
    return b * (f.sim && two ? 1.15 : 1);
  }, two ? f3 : 0);
  // our family
  const s0 = mix(7.6 * p[2], 24, ease(q.z)), mv = ease(clamp(m * 1.3 - .3)), pc = two ? mix(PCT.renters, PCT.similar, ease(f3)) : mix(PCT.all, PCT.renters, ease(f2)), top = mix(BASE - rise(US), BASE - 14 - 5 * 58 - 18, two ? ease(f3) : 0), sx = LX(pc), hop = 90 * Math.sin(Math.PI * ease(f2) * (two ? 0 : 1)) + 60 * Math.sin(Math.PI * ease(f3));
  const x = mix(q.hx, sx, mv), y = mix(q.hy, top, mv) - hop - 150 * Math.sin(Math.PI * mv), s = Math.max(mix(s0, two ? mix(34, 62, ease(f3)) : 34, mv), 14), red = ease((t - T.back - .3) / 1.6);
  if (red < 1) { add(() => spark(GLOW.lamp, x - s * .1, y - s * .3, s * 1.25, .36 * (1 - red))); house(x, y, s, 1, { a: 1 - red }); } if (red > 0) ours(t, x, y, s, red, mv);
  // the first numbers
  const dim = 1 - ease((t - T.back) / .7), put = (s, y, a, size, w, col) => text(s, 1085, y, size, { al: 'left', w, a: a * dim, c: col, shadow: 'rgba(1,8,12,.9)' });
  if (dim > 0) { const e = at('n02', 'hundred') - .3, sp = at('n02', 'seventy') - .2, cf = at('n02', 'cash') - .2, o = at('n02b', 'own') - .2, q = at('n02b', 'owe') - .2, z = at('n02b', 'sixty') - .1, nw = at('n02b', 'net') - .2, up = run(t, z, .7), low = 1 - .62 * run(t, o, .7);
    put('Cash flow', 196, run(t, cf, .5) * low, 38, 400, '#fff'); put('$110,000 earned, before taxes', 262, run(t, e, .5) * low, 50, 600, PALE); put('$75,100 spent', 332, run(t, sp, .5) * low, 50, 600, PALE);
    put('$105,000 owned', 462, run(t, o, .5) * (1 - .62 * up), 50, 600, PALE); put('$35,200 owed', 532, run(t, q, .5) * (1 - .62 * up), 50, 600, PALE);
    if (up > 0) { put('$69,800', 680 - 14 * (1 - up), up, 132, 800, '#fff'); put('Net worth', 738, run(t, nw, .5), 38, 400, '#fff'); } }
  // title
  const ta = seen(t, T.title, T.titleEnd, .7, .8); if (ta > 0) text('Compared with whom?', W / 2, 250 - 10 * run(t, T.title, 5), 138, { w: 800, a: ta, shadow: 'rgba(1,8,12,.85)', blur: 40 });
  const n5 = seen(t, at('n05', 'four') - .1, T.line + .2, .5, .5); if (n5 > 0) { text('4,360 real families', W / 2, 128, 78, { w: 800, a: n5, shadow: 'rgba(1,8,12,.95)', blur: 30 }); text('Federal Reserve Survey of Consumer Finances, 2025. It does not say where they live: places here are drawn by population.', W / 2, 178, 27, { w: 400, a: n5, c: PALE, shadow: 'rgba(1,8,12,1)' }); }
  // the scale under the slope
  const ax = ease(m * 2 - 1) * (1 - run(t, T.three, .7)); if (ax > 0) { g.save(); g.globalAlpha = ax; g.fillStyle = 'rgba(152,202,210,.55)'; g.fillRect(LX(0), BASE + 1, LX(1) - LX(0), 2); [0, 25, 50, 75, 100].forEach(v => { g.fillRect(LX(v / 100) - 1, BASE - 5, 2, 14); if (v === 50) text('The middle', LX(.5), mix(BASE + 285, BASE + 58, two ? ease(f3) : 0), 27, { w: 400, c: PALE }); }); const ly = mix(BASE + 285, BASE + 58, two ? ease(f3) : 0); text('Least net worth', LX(0), ly, 27, { al: 'left', w: 400, c: PALE }); text('Most net worth', LX(1), ly, 27, { al: 'right', w: 400, c: PALE }); const q = two ? 1 - ease(f3 * 3) : 1; if (q > 0) { text('Owe more than', LX(.125), BASE + 150, 27, { al: 'left', w: 500, c: '#9fe3ee', a: q }); text('they own', LX(.125), BASE + 184, 27, { al: 'left', w: 500, c: '#9fe3ee', a: q }); text('Higher: more net worth (compressed scale)', LX(0), 96, 27, { al: 'left', w: 400, c: PALE, a: q });
    for (const [v, l] of [[100, '$100k'], [1000, '$1M'], [100000, '$100M']]) { const yy = BASE - rise(v); g.globalAlpha = ax * q * .16; g.fillRect(LX(0), yy, LX(1) - LX(0), 1.5); g.globalAlpha = ax; text(l, LX(1) + 16, yy + 8, 24, { al: 'left', w: 400, c: PALE, a: q }); } } g.restore(); }
  const cx = v => clamp(LX(v), 330, 1590), gone = 1 - run(t, T.three, .6), ny = y - s - 235;
  const c1 = run(t, T.r1, .4) * (1 - run(t, T.dark, .5)), c2 = run(t, T.r2, .4) * (1 - run(t, T.pick, .5)), c3 = run(t, T.r3, .4) * gone;
  counter(t, cx(PCT.all), ny, 100 * PCT.all, 'of 100', 'among all U.S. families', c1); counter(t, cx(PCT.renters), ny, 100 * PCT.renters, 'of 100', 'among all U.S. renters', c2); counter(t, cx(PCT.similar), ny, 100 * PCT.similar, 'of 100, give or take 11', 'among 103 families like them', c3);
  const gone4 = 1 - run(t, T.r3 - .5, .5); if (t > T.pick && gone4 > 0) { let X = W / 2 - 700; for (const [w, l, wd] of [['renting', 'Renting', 240], ['age', 'About the same age', 400], ['income', 'Similar income', 340], ['size', 'Similar size', 280]]) { const k = run(t, at('n09', w) - .1, .35); if (k > 0) { g.save(); g.globalAlpha = k * gone4; g.fillStyle = 'rgba(152,202,210,.16)'; g.strokeStyle = BAR; g.lineWidth = 2; g.beginPath(); g.roundRect(X, 120 + 14 * (1 - k), wd, 76, 38); g.fill(); g.stroke(); text(l, X + wd / 2, 169 + 14 * (1 - k), 34, { w: 600 }); g.restore(); } X += wd + 47; } }
  if (t > T.here && t < T.r1 + .3) add(() => spark(GLOW.hot, x, y - s / 2, 60 + 260 * out((t - T.here) / .9), .6 * (1 - prog(t, T.here, .9))));
}
// "Their money never changed. Only the comparison did."
function sceneThree(t) {
  const a = run(t, T.three + .2, .8) * (1 - run(t, T.spend - .75, .7)); if (a <= 0) return; g.save(); g.globalAlpha = a; g.fillStyle = '#020b10'; g.fillRect(0, 0, W, H); g.fillStyle = 'rgba(152,202,210,.6)'; g.fillRect(LX(0), 651, LX(1) - LX(0), 3);
  text('least', LX(0), 700, 27, { al: 'left', w: 400, c: PALE }); text('most', LX(1), 700, 27, { al: 'right', w: 400, c: PALE });
  [['all', 'All U.S. families'], ['similar', 'Families like them'], ['renters', 'All renters']].forEach(([k, name], i) => { const b = run(t, T.three + .5 + i * .3, .6), x = LX(PCT[k]); g.save(); g.globalAlpha *= b; ours(t, x, 650, 118, b); g.globalAlpha = a * b; text('$69,800', x, 480, 46, { w: 700 }); const n = run(t, T.turn + i * .16, .4); g.globalAlpha = a * n; text(ord(100 * PCT[k]), x, 800, 92, { w: 800, c: '#ff86b0' }); text(name, x, 846, 30, { w: 500, c: PALE }); g.restore(); }); g.restore();
}
// The family's own year of spending, set against three kinds of household
function sceneSpend(t) {
  const a = run(t, T.spend, .8); if (a <= 0) return; g.save(); g.globalAlpha = a; sky(BLACK, NIGHT, .6, 900); stars(t, .5, 800);
  const X = v => 640 + 1090 * v / 200000, S = X(DATA.spent), [lone, own, four] = DATA.years, end = q => X(q[4]) + 30;
  const rows = [[300, 'Renting alone at 25', 'Ohio, $40,000 income', lone, at('n12', 'lot') - .1, 92, 1, 'A lot', S + 40, 'left'], [510, 'Our family', 'Renting in California, $110,000 income', own, at('n12', 'middle') - .4, 104, 0, 'Close to the middle', end(own.q), 'left'], [720, 'Family of four at 45', 'California, mortgage, $200,000 income', four, at('n12', 'lean') - .1, 116, 4, 'Lean', S - 40, 'right']];
  [0, 50000, 100000, 150000, 200000].forEach(v => { g.fillStyle = 'rgba(152,202,210,.2)'; g.fillRect(X(v) - 1, 240, 2, 590); text(v ? '$' + v / 1000 + 'k' : '$0', X(v), 872, 27, { w: 400, c: PALE }); }); text('Total spending in a year. Bar: the middle half of similar households. Line: the middle 80%.', X(0), 921, 27, { al: 'left', w: 400, c: PALE, a: .85 });
  rows.forEach(([y, n, sub, r, at0, s, people], i) => { const b = run(t, T.spend + .3, .7), c = run(t, T.spend + 1.1 + i * .25, .9), q = r.q; g.save(); g.globalAlpha *= b;
    if (people) { add(() => spark(GLOW.lamp, 330, y - 10, s * 1.5, .4 * b)); house(330, y + 38, s, 1, { door: '#58a0a8', people }); } else ours(t, 330, y + 38, s, b); g.globalAlpha = a * b; text(n, 330, y + 80, 31, { w: 700, c: people ? '#fff' : '#ff9dbf' }); text(sub, 330, y + 113, 24, { w: 400, c: PALE }); g.restore();
    if (c > 0) { g.globalAlpha = a * c; g.fillStyle = '#6f929b'; g.fillRect(X(q[0]), y - 2, (X(q[4]) - X(q[0])) * c, 4); g.fillStyle = BAR; g.fillRect(X(q[1]), y - 26, (X(q[3]) - X(q[1])) * c, 52); g.fillStyle = '#fff'; g.fillRect(X(q[2]) - 3, y - 40, 6, 80); g.globalAlpha = a; } });
  const m = run(t, at('n12', 'seventy') - .15, .8); if (m > 0) { g.globalAlpha = a * m; g.fillStyle = HOT; g.fillRect(S - 2, 236, 4, 594 * m); text('$75,100 a year', S, 200, 66, { w: 800, c: '#ff9dbf' }); g.globalAlpha = a; }
  for (const [y, , , r, at0, , , word, tx, al] of rows) { const k = run(t, at0, .5); if (k <= 0) continue; g.save(); g.globalAlpha = a * k; add(() => spark(GLOW.hot, S, y, 90, .8)); g.fillStyle = HOT; g.strokeStyle = '#fff'; g.lineWidth = 5; g.beginPath(); g.arc(S, y, 20, 0, 6.3); g.fill(); g.stroke(); text(word, tx, y + 8, 54, { w: 800, al }); text(ord(r.pct) + ' of 100', tx, y + 50, 30, { w: 500, c: PALE, al }); g.restore(); }
  g.restore();
}

// ---------- 5: the page itself ----------
const IMG = {}, S = 2.5; // S: picture pixels for each pixel of the page
const PANEL = { x: 210, y: 92, w: 1500, h: 896 };
let B = null;
const row = k => B[k], mid = b => b[1] + b[3] / 2;
let VIEWS = null, SCROLL = 0;
function views() { // [time it arrives, seconds it takes, centre x, centre y, width shown]
  const r = (k, w = 860) => [840, mid(B[k]), w], n = L('n14'), w = (x, j) => at('n14', x, j);
  T.type = L('n13').start + 1.2; T.typed = at('n14', 'finds') - .3; T.go = T.typed + .15; T.res = T.go + .55;
  T.click = at('n16', 'switch') + .05; T.weak = at('n17', 'too') - .5; T.priv = L('n18').start - .7;
  VIEWS = [[T.page, .01, 560, 330, 1080], [T.type - .4, 1.4, 262, 330, 505], [T.typed - 1.4, 1.4, 330, 640, 700], [T.res, .02, 640, 400, 1280], [w('income') - .8, .8, 790, 165, 690], [w('groceries') - .6, .7, ...r('food_home')], [w('rent') - .55, .6, ...r('housing')], [w('savings') - .75, .95, ...r('a_bank')], [w('debts') - .5, .55, ...r('debts')],
    [L('n15').start - .5, .9, 840, mid(B.a_bank), 850], [L('n16').start - 1.6, .9, 830, B.wealth[1] + 128, 820], [L('n17').start - .35, .8, 760, mid(B.wealthBig) + 18, 620]];
}
function view(t) { let v = VIEWS[0].slice(2); for (const [a, d, ...z] of VIEWS) { const k = ease((t - a) / d); if (k <= 0) break; v = v.map((q, i) => i === 2 ? Math.exp(mix(Math.log(q), Math.log(z[i]), k)) : mix(q, z[i], k)); } return v; }
function cursor(x, y, press) { g.save(); g.translate(x, y); g.scale(1.7 - .2 * press, 1.7 - .2 * press); g.shadowColor = 'rgba(0,0,0,.45)'; g.shadowBlur = 8; g.shadowOffsetY = 3; g.fillStyle = '#fff'; g.strokeStyle = INK; g.lineWidth = 1.6; g.beginPath(); [[0, 0], [0, 25], [6, 19.5], [10.5, 29], [15, 27], [10.6, 17.7], [18.5, 17.5]].forEach((p, i) => i ? g.lineTo(...p) : g.moveTo(...p)); g.closePath(); g.fill(); g.stroke(); g.restore(); }
function scenePage(t) {
  const inn = run(t, T.page, 1.25), pr = run(t, T.priv, 1.3), away = run(t, T.under, 1.2); if (inn <= 0 || away >= 1) return;
  g.save(); g.globalAlpha = Math.min(1, inn * 2.2) * (1 - away); sky(DAWN, NIGHT, .1 + .9 * pr, 1080); stars(t, pr * .8 * (1 - away), 1000); vignette(); g.globalAlpha = Math.min(1, inn * 2.2);
  // the survey comes to you: lights stream into the page
  if (pr > 0) add(() => { for (let i = 0; i < 1500; i++) { const cyc = (t * .24 + hash(i)) % 1, ang = hash(i + 9e3) * 6.283, d0 = 1250, k = cyc ** 1.35, r = mix(d0, 60, k), x = W / 2 + Math.cos(ang) * r * 1.05, y = 540 + Math.sin(ang) * r * .78; spark(GLOW.lamp, x, y, 9 + 7 * hash(i + 77), pr * (1 - away) * .85 * Math.min(1, cyc * 6) * (1 - k ** 8)); } });
  const z = mix(1, .54, pr), lift = -1150 * away, P = { w: PANEL.w * z * mix(.9, 1, inn), h: PANEL.h * z * mix(.9, 1, inn) }; P.x = W / 2 - P.w / 2; P.y = 540 - P.h / 2 + 60 * (1 - inn) + lift;
  const bar = 46 * z; g.save(); g.shadowColor = 'rgba(2,20,27,.6)'; g.shadowBlur = 70; g.shadowOffsetY = 26; g.fillStyle = '#fff'; g.beginPath(); g.roundRect(P.x, P.y - bar, P.w, P.h + bar, 16 * z); g.fill(); g.restore();
  g.save(); g.beginPath(); g.roundRect(P.x, P.y - bar, P.w, P.h + bar, 16 * z); g.clip(); g.fillStyle = '#e3eced'; g.fillRect(P.x, P.y - bar, P.w, bar); [0, 1, 2].forEach(i => { g.fillStyle = '#b7c9cd'; g.beginPath(); g.arc(P.x + (26 + 24 * i) * z, P.y - bar / 2, 7 * z, 0, 6.3); g.fill(); }); g.fillStyle = '#fff'; g.beginPath(); g.roundRect(P.x + 110 * z, P.y - bar + 8 * z, 620 * z, 30 * z, 15 * z); g.fill(); text('apollostream.github.io/ce-baskets', P.x + 130 * z, P.y - bar + 30 * z, 19 * z, { al: 'left', w: 500, c: '#4a6169' });
  g.beginPath(); g.rect(P.x, P.y, P.w, P.h); g.clip(); g.fillStyle = '#fff'; g.fillRect(P.x, P.y, P.w, P.h);
  const V = view(t), sc = P.w / V[2], vh = P.h / sc, limit = t < T.res ? (t < T.typed ? 880 : 1300) : 3521; let x0 = clamp(V[0] - V[2] / 2, 0, 1280 - V[2]), y0 = clamp(V[1] - vh / 2, 0, Math.max(0, limit - vh)); if (V[2] >= 1280) x0 = 0;
  const px = (x, y) => [P.x + (x - x0) * sc, P.y + (y - y0) * sc], pic = (im, ox, oy, sx, sy, w, h, al = 1) => { if (al <= 0) return; g.globalAlpha = al * Math.min(1, inn * 2.2); const [a, b] = px(ox + sx, oy + sy); g.drawImage(im, sx * S, sy * S, w * S, h * S, a, b, w * sc, h * sc); g.globalAlpha = Math.min(1, inn * 2.2); };
  const piece = (im, h, oy = 0, al = 1) => { const a = clamp(y0 - oy, 0, h), b = clamp(y0 + vh - oy + 2, 0, h); if (b > a) pic(im, 0, oy, 0, a, 1280, b - a, al); };
  g.imageSmoothingQuality = 'high';
  if (t < T.res) { const n = B.typed.length, k = clamp((t - T.type) / (T.typed - .9 - T.type)), j = Math.min(n - 1, Math.floor(k * n)); if (t < T.typed - .9) piece(IMG['type' + String(j).padStart(2, '0')], 880); else piece(IMG.typed_all, 1300); }
  else {
    const flip = run(t, T.click + .12, .35), a = run(t, T.res, .5); piece(IMG.nodots, 3521);
    // each row shows its dot when the story reaches it
    const show = (b, t0, pop) => { const k = run(t, t0, .28); if (k > 0) pic(IMG.full, 0, 0, b[0], b[1], b[2], b[3], k); };
    const S0 = B.spending[1] + 120, S1 = B.budgets[1]; for (let y = S0, i = 0; y < S1; y += 50, i++) show([B.spending[0], y, B.spending[2], Math.min(50, S1 - y)], at('n14', 'groceries') - .45 + i * .06);
    const w0 = B.wealth[1] + 330; for (let y = w0, i = 0; y < 3521; y += 50, i++) show([B.wealth[0], y, B.wealth[2], Math.min(50, 3521 - y)], at('n14', 'savings') - .3 + i * .04);
    if (flip > 0) piece(IMG.flipped, B.wealth[3], B.wealth[1], flip);
    if (a < 1) piece(IMG.typed_all, 1300, 0, 1 - a);
    // light up the row being spoken about
    const lamp = (b, s, e, pad = 4) => { const k = seen(t, s, e, .25, .25); if (k <= 0) return; const [x, y] = px(B.spending[0] - 10, b[1] - pad), w = (B.spending[2] + 20) * sc, h = (b[3] + 2 * pad) * sc; g.save(); g.globalAlpha = k; g.strokeStyle = YOU; g.lineWidth = 4; g.beginPath(); g.roundRect(x, y, w, h, 8); g.stroke(); g.restore(); };
    const w = x => at('n14', x); lamp(B.incomeBig, w('income') - .1, w('groceries') - .5, 8); lamp(B.food_home, w('groceries') - .05, w('rent') - .45); lamp(B.housing, w('rent') - .05, w('savings') - .6); lamp(B.a_bank, w('savings') - .02, w('debts') - .4); lamp(B.debts, w('debts') - .02, L('n15').start - .3);
    // what the bar and the dot are
    { const w = x => at('n14', x), FC = [[w('groceries') - .35, 'food_home'], [w('rent') - .4, 'housing'], [w('savings') - .6, 'a_bank'], [w('debts') - .35, 'debts'], [L('n15').start - .4, 'a_bank']]; let r0 = [B.food_home[1], B.food_home[1] + B.food_home[3]]; for (const [s0, key] of FC) { const k = ease((t - s0) / .4); r0 = [mix(r0[0], B[key][1], k), mix(r0[1], B[key][1] + B[key][3], k)]; }
      const k = seen(t, FC[0][0], L('n16').start - 1.5, .4, .4); if (k > 0) { const y = clamp(px(0, r0[0] - 2)[1], P.y, P.y + P.h), y2 = clamp(px(0, r0[1] + 2)[1], P.y, P.y + P.h); g.save(); g.globalAlpha = k * mix(.72, .93, run(t, L('n15').start - .1, .5)); g.fillStyle = '#fff'; g.fillRect(P.x, P.y, P.w, y - P.y); g.fillRect(P.x, y2, P.w, P.y + P.h - y2); g.restore(); } }
    const q = L('n15'), e = L('n16').start - 1.6, call = (b, s, label, dy) => { const k = seen(t, s, e, .4, .3); if (k <= 0) return; const [x, y] = px(b[0] + b[2] / 2, dy < 0 ? b[1] - 3 : b[1] + b[3] + 3); g.save(); g.globalAlpha = k; g.strokeStyle = INK; g.lineWidth = 3; g.beginPath(); g.moveTo(x, y); g.lineTo(x, y + dy); g.stroke(); const wd = width(label, 34, 700) + 44; g.fillStyle = dy < 0 ? INK : YOU; g.beginPath(); g.roundRect(x - wd / 2, y + dy + (dy < 0 ? -58 : 0), wd, 58, 6); g.fill(); text(label, x, y + dy + (dy < 0 ? -18 : 40), 34, { w: 700 }); g.restore(); };
    call(B.a_bank_bar, q.start + .15, 'The middle half of households like yours', -74); call(B.a_bank_dot, at('n15', 'dot') - .1, 'You', 74);
    const [mx, my] = px(B.home_all[0] + 9, B.home_all[1] + 9), ck = run(t, T.click - 1.15, 1), ca = seen(t, T.click - 1.2, T.click + 1.5, .3, .5); if (ca > 0) { g.save(); g.globalAlpha = ca; if (t > T.click) { g.strokeStyle = YOU; g.lineWidth = 5; g.globalAlpha = ca * (1 - prog(t, T.click, .6)); g.beginPath(); g.arc(mx, my, 12 + 70 * out((t - T.click) / .6), 0, 6.3); g.stroke(); g.globalAlpha = ca; } cursor(mx + 330 * (1 - ck), my + 260 * (1 - ck), t > T.click - .08 && t < T.click + .12 ? 1 : 0); g.restore(); }
    // how sure it is
    const sure = seen(t, at('n17', 'sure') - .5, T.weak + .1, .35, .3); if (sure > 0) { const [x, y] = px(B.wealthBig[0] + 382, B.wealthBig[1] - 2), w2 = 164 * sc; g.save(); g.globalAlpha = sure; g.strokeStyle = YOU; g.lineWidth = 5; g.beginPath(); g.roundRect(x, y, w2, (B.wealthBig[3] + 2) * sc, 8); g.stroke(); g.restore(); }
    const wk = run(t, T.weak, .5) * (1 - run(t, T.priv - .25, .35)); if (wk > 0) { g.save(); g.globalAlpha = wk; const im = IMG.weak, iw = 830, k = 1420 / iw * z, ih = 321, X = W / 2 - 710 * z, Y = 540 - ih * k / 2 + 40 * (1 - wk); g.fillStyle = 'rgba(225,239,240,.97)'; g.fillRect(P.x, P.y, P.w, P.h); g.shadowColor = 'rgba(2,20,27,.4)'; g.shadowBlur = 40; g.fillStyle = '#fff'; g.fillRect(X - 14, Y - 14, 1420 * z + 28, ih * k + 28); g.shadowBlur = 0; g.drawImage(im, 440 * S, 0, iw * S, ih * S, X, Y, 1420 * z, ih * k); g.restore(); }
  }
  g.restore();
  if (t < T.res && t > T.typed - 1.1) { const [x, y] = px(B.go[0] + B.go[2] * .62, B.go[1] + B.go[3] * .55), k = run(t, T.typed - 1.1, .95); cursor(x + 380 * (1 - k), y + 200 * (1 - k), t > T.go - .06 ? 1 : 0); }
  { const k = seen(t, at('n16', 'homeowners') - .2, T.weak - .2, .4, .3); if (k > 0) { g.save(); g.globalAlpha = k; const l = 'Homeowners with a similar income are back in the crowd', wd = width(l, 36, 700) + 60; g.fillStyle = INK; g.beginPath(); g.roundRect(W / 2 - wd / 2, 992, wd, 66, 8); g.fill(); text(l, W / 2, 1037, 36, { w: 700 }); g.restore(); } }
  { const k = seen(t, T.weak + .2, T.priv - .1, .4, .3); if (k > 0) { g.save(); g.globalAlpha = k; const l = 'Example: a very unusual household', wd = width(l, 36, 700) + 60; g.fillStyle = INK; g.beginPath(); g.roundRect(W / 2 - wd / 2, 992, wd, 66, 8); g.fill(); text(l, W / 2, 1037, 36, { w: 700 }); g.restore(); } }
  // your numbers stay inside
  if (pr > .3) { const k = (pr - .3) / .7 * (1 - away); g.save(); g.globalAlpha = k; g.strokeStyle = HOT; g.lineWidth = 5; g.shadowColor = HOT; g.shadowBlur = 34; g.beginPath(); g.roundRect(P.x - 9, P.y - bar - 9, P.w + 18, P.h + bar + 18, 22); g.stroke(); g.restore(); const c = seen(t, at('n18', 'your') - .2, T.under + .2, .5, .4); text('Works with your internet off, once the survey has downloaded', W / 2, 928, 34, { w: 500, a: c, shadow: 'rgba(2,11,16,1)', blur: 20 }); }
  g.restore();
}

// ---------- 6: under the hood, a forest of the model's own 720 trees ----------
const TREE = {};
// Draw one of the model's trees. Its shape is the fitted tree's own: every fork is a real split, every light a real leaf.
function tree(q, str, x, y, size, grow, o = {}) {
  let i = 0; const cut = o.depth || 99, L0 = size * .2, lights = [];
  const count = []; { const st = []; for (let j = str.length - 1; j >= 0; j--) { const leaf = str.charCodeAt(j) < 97; count[j] = leaf ? 1 : st.pop() + st.pop(); st.push(count[j]); } }
  const walk = (x0, y0, ang, len) => {
    const j = i++, code = str.charCodeAt(j), leaf = code < 97, dep = (code & 31) - 1, k = clamp(grow * 13 - dep), x1 = x0 + Math.sin(ang) * len * k, y1 = y0 - Math.cos(ang) * len * k;
    if (k > 0 && dep <= cut) { q.lineWidth = Math.max(.55, size * .0125 * Math.sqrt(count[j] / count[0])); q.beginPath(); q.moveTo(x0, y0); q.lineTo(x1, y1); q.stroke(); if (leaf && k >= 1) lights.push([x1, y1]); }
    if (leaf) return; const a = count[i], tot = count[j], share = a / tot, sp = mix(.62, .34, clamp(dep / 9)) * (dep ? 1 : .9), nl = c => len * mix(.62, .93, Math.sqrt(c / tot));
    walk(x1, y1, ang * .94 - sp * (1.25 - share), nl(a)); const b = count[i]; walk(x1, y1, ang * .94 + sp * (.25 + share), nl(b));
  };
  q.strokeStyle = o.c || '#8fc9d3'; q.lineCap = 'round'; walk(x, y, 0, L0); return lights;
}
function plant() { // sprites for the far trees; the near ones are grown live
  TREE.far = DATA.trees.map((s, i) => { const w = 300, h = 210; return sheet(w, h, q => { q.globalAlpha = .75; const l = tree(q, s, w / 2, h - 2, 150, 1, { c: '#5fa7b3' }); q.globalCompositeOperation = 'lighter'; for (const [x, y] of l) { if (hash(i * 31 + Math.round(x * 7 + y * 13)) < .3) continue; q.globalAlpha = .55; q.drawImage(GLOW.lamp, x - 4, y - 4, 8, 8); } }); });
  TREE.at = DATA.trees.map((s, i) => { const Z = 330 + 1900 * hash(i * 3 + 500) ** .75; return { i, Z, X: (hash(i * 3 + 501) - .5) * 2 * (Z * 1.02 + 60), d: hash(i * 3 + 502) }; }).sort((a, b) => b.Z - a.Z);
}
const NEAR = [[3, 330, 1010, 640], [241, 1610, 1030, 720], [500, 980, 985, 430]];
function sceneForest(t) {
  const a = run(t, T.under + .15, .9), leave = run(t, T.crowd, 1.5); if (a <= 0 || leave >= 1) return; g.save(); g.globalAlpha = a; const go = (t - T.under) * 13, c = { cz: go - 40, y: 150 + 24, hor: 400, f: 1000, cx: 26 * Math.sin((t - T.under) * .16) };
  sky(NIGHT, BLACK, .35, 560); stars(t, .8, 470); ground(c, '#0c3440', '#030f14');
  for (const q of TREE.at) { const p = cast(c, q.X, hill(q.X, q.Z), q.Z); if (!p) continue; const k = out((t - T.under - .5 - (1 - q.Z / 2300) * 1.6 - q.d * .8) / 1.7), h = 92 * p[2] * (.75 + .5 * q.d); if (k <= 0 || p[0] < -h * 1.2 || p[0] > W + h * 1.2 || h < 3) continue; g.globalAlpha = a * clamp(1.15 - q.Z / 3600); g.drawImage(TREE.far[q.i], p[0] - h, p[1] - 1.4 * h * k + 2, 2 * h, 1.4 * h * k); }
  const fade = 1;
  for (const [i, x, y, size] of NEAR) { const gr = ease((t - T.under - .6) / 3.6); if (gr <= 0) continue; const X = x + (x - W / 2) * (t - T.under) * .012; g.globalAlpha = a * fade; const l = tree(g, DATA.trees[i], X, y, size * (1 + (t - T.under) * .008), gr, { c: '#a9dbe3' }); add(() => l.forEach(([lx, ly], j) => spark(GLOW.lamp, lx, ly, 11, a * fade * (.62 + .3 * Math.sin(t * 3 + j))))); }
  { const q = run(t, T.under + 1.9, .7), r = g.createLinearGradient(0, 0, 0, 380); r.addColorStop(0, 'rgba(1,8,12,.85)'); r.addColorStop(.6, 'rgba(1,8,12,.7)'); r.addColorStop(1, 'rgba(1,8,12,0)'); g.globalAlpha = a * q; g.fillStyle = r; g.fillRect(0, 0, W, 380); }
  const w = seen(t, T.under + 2.1, at('n19', 'surveys') - .5, .6, .4), e = run(t, at('n19', 'surveys') - .2, .6) * (1 - leave), o = { shadow: 'rgba(1,8,12,1)', blur: 30 }; g.globalAlpha = a;
  text("A forest of the model's own 720 decision trees", W / 2, 150, 44, { w: 600, a: w, ...o });
  text('Read the mathematics', W / 2, 118, 38, { w: 400, a: e, c: PALE, ...o }); text('github.com/apollostream/ce-baskets/blob/main/docs/model.md', W / 2, 182, 50, { w: 700, a: e, ...o });
  g.restore();
}

// ---------- 7: the right crowd, and the close ----------
function sceneClose(t) {
  const a = run(t, T.crowd + .2, 1.3); if (a <= 0) return; g.save(); g.globalAlpha = 1; const k = prog(t, T.crowd, T.end + 9 - T.crowd), c = camera(mix(.8, .06, run(t, T.down + 1, T.ask + 2 - T.down - 1))), p = cast(c, OUR.X, hill(OUR.X, OUR.Z), OUR.Z), q = zoom(1 - prog(t, T.down, 3), p), up = ease(q.z * 1.6), dawn = run(t, T.down + 1, T.end + 3 - T.down - 1), buf = 1 - a;
  sky(NIGHT, DAWN, dawn * .9, mix(clamp(c.hor + 40, 240, 900), 1250, up)); if (up > 0) { g.globalAlpha = up; sky(NIGHT, BLACK, .45, 1250); g.globalAlpha = 1; } stars(t, (1 - dawn * .75) * (1 - up * .5), mix(c.hor + 30, 900, up)); if (q.la > 0) { g.globalAlpha = 1 - ease(q.z * 2.6); ground(c, blend('#12495a', '#3c7f88', dawn), blend('#04151b', '#0a2f3a', dawn)); g.globalAlpha = 1; } country(q, 1, 0);
  const foc = run(t, at('n21', 'right') - 1, 1.6); families(t, c, q, 0, 'all', 'all', 0, f => (f.sim ? 1 : mix(.8, .24, foc)) * a);
  if (foc > 0 && q.z > 0) add(() => { for (const f of F) if (f.sim) spark(GLOW.lamp, q.hx + (f.m[0] - HOME[0]) * q.map, q.hy + (f.m[1] - HOME[1]) * q.map, 34, foc * q.ma * .75); });
  ours(t, q.hx, q.hy, Math.max(20, mix(7.6 * p[2], 24, ease(q.z))), 1, .55 * a * ease(q.z));
  if (buf > 0) { g.globalAlpha = buf; g.fillStyle = '#020b10'; g.fillRect(0, 0, W, H); g.globalAlpha = 1; }
  const e = run(t, T.end, .9), ti = run(t, T.ask, .7); text('Compared with whom?', W / 2, mix(262, 300, e), 142, { w: 800, a: ti, shadow: 'rgba(1,14,20,.75)', blur: 44 });
  if (e > 0) { g.globalAlpha = e; g.fillStyle = 'rgba(2,14,20,.84)'; g.fillRect(0, 0, W, H); g.globalAlpha = 1; text('Compared with whom?', W / 2, 300, 142, { w: 800, a: e }); text('Try it with your own household', W / 2, 398, 40, { w: 500, a: e }); text('apollostream.github.io/ce-baskets', W / 2, 474, 70, { w: 700, a: e, c: '#ffd9e6' }); text('Free and private. Nothing to install.', W / 2, 530, 34, { w: 400, a: e, c: PALE });
    const cr = run(t, T.end + 3.6, .9); ['Conceived by Michael L. Thompson. Written, drawn, scored and voiced by Claude.', 'Code and documentation: github.com/apollostream/ce-baskets', 'The family is fictional. The surveyed households are real and anonymous. Not financial advice.', 'Data: Federal Reserve Board, Survey of Consumer Finances, 2025; Bureau of Labor Statistics, Consumer Expenditure Surveys and', 'Consumer Price Index; Bureau of Economic Analysis; Census Bureau (map). None of these agencies has reviewed or endorsed this film.', 'Synthetic voice: Chatterbox. Instruments: Salamander Grand Piano V3 by Alexander Holm, CC BY 3.0 (creativecommons.org/licenses/by/3.0),', 'adapted; VSCO-2 Community Edition and VCSL, Versilian Studios; University of Iowa Musical Instrument Samples.'].forEach((s, i) => text(s, W / 2, 656 + i * 42 + (i > 1 ? 10 : 0) + (i > 2 ? 12 : 0) + (i > 4 ? 10 : 0), i > 1 ? 25 : 30, { w: i > 1 ? 400 : 600, a: cr, c: i > 1 ? PALE : '#fff', ls: 0 })); }
  g.restore();
}

function frame(t) {
  g = ctx; g.setTransform(1, 0, 0, 1, 0, 0); g.globalAlpha = 1; g.globalCompositeOperation = 'source-over'; g.fillStyle = '#010507'; g.fillRect(0, 0, W, H);
  if (t < T.spend + .9) { if (t < T.three + 1.05) sceneCrowd(t); sceneThree(t); } if (t >= T.spend && t < T.page + .8) { sceneSpend(t); if (t >= T.page) vignette(); }
  if (t >= T.under - .1 && t < T.crowd + 1.6) { sceneForest(t); if (t <= T.under + 1.3) vignette(); } if (t >= T.page && t < T.under + 1.3) scenePage(t); if (t >= T.crowd) sceneClose(t);
  g.globalAlpha = 1; if (t < T.page || t > T.under + 1.3) vignette(); const black = Math.max(1 - run(t, .3, 2.2), run(t, DUR - 3.4, 3)); if (black > 0) { g.globalAlpha = black; g.fillStyle = '#000'; g.fillRect(0, 0, W, H); g.globalAlpha = 1; }
}
window.ready = (async () => {
  await Promise.all([400, 500, 600, 700, 800].map(w => document.fonts.load(`${w} 40px "Public Sans"`))); if (!document.fonts.check('800 40px "Public Sans"')) throw new Error('font');
  B = await (await fetch('out/app/boxes.json')).json(); const get = async (k, u) => { const i = new Image(); i.src = u; await i.decode(); IMG[k] = i; };
  await Promise.all([...B.typed.map((_, i) => 'type' + String(i).padStart(2, '0')), 'typed_all', 'full', 'nodots', 'flipped', 'weak'].map(k => get(k, `out/app/${k}.png`)));
  moments(); views(); plant(); return true;
})();

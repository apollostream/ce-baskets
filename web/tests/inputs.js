// node web/tests/inputs.js : the engine refuses entries that it would otherwise answer wrongly. Needs only web/data/model.pack.
const fs = require('fs'), path = require('path'), zlib = require('zlib'), { Engine: E } = require('../engine.js');
const raw = zlib.gunzipSync(fs.readFileSync(path.join(__dirname, '../data/model.pack'))), m = E.open(raw.buffer.slice(raw.byteOffset, raw.byteOffset + raw.length));
const H = { income: 85000, state: 'OH', tenure: 'renter', size: 3, kids: 1, age: 42, earners: 2, urban: true, end_year: 2026, end_month: 11 };
const blank = E.CATS.map(() => null), at = (i, v) => blank.map((b, k) => k === i ? v : b), without = k => { const h = { ...H }; delete h[k]; return h; };
let failed = 0;
const report = (ok, text) => { if (!ok) failed++; console.log(`${ok ? 'ok  ' : 'FAIL'} ${text}`); };
const refuses = (name, f, says) => { let e = null; try { f(); } catch (x) { e = x; } report(e && e.message.includes(says), `refuses ${name}: ${e ? e.message : 'no error'}`); };
const takes = (name, f) => { let e = null; try { f(); } catch (x) { e = x; } report(!e, `accepts ${name}${e ? ': ' + e.message : ''}`); };

// Every calculation checks the household.
const calls = { income: h => E.income(m, h), spending: h => E.spending(m, h, blank), wealth: h => E.wealth(m, h, {}, null) };
for (const [k, f] of Object.entries(calls)) { refuses(`a misspelled home type, ${k}`, () => f({ ...H, tenure: 'rent' }), 'tenure'); takes(`a good household, ${k}`, () => f(H)); }
for (const [k, v] of [['income', -1], ['income', NaN], ['income', Infinity], ['income', '85000'], ['size', 0], ['size', 31], ['size', 2.5], ['kids', -1], ['kids', 3], ['age', 17], ['age', 111], ['earners', 4], ['earners', -1], ['urban', 'yes'], ['urban', 1]])
  refuses(`${k} of ${JSON.stringify(v)} (${v})`, () => E.income(m, { ...H, [k]: v }), k);
for (const k of ['income', 'tenure', 'size', 'kids', 'age', 'earners', 'urban']) refuses(`a household without ${k}`, () => E.income(m, without(k)), k);
refuses('an unknown state', () => E.income(m, { ...H, state: 'XX' }), 'state'); refuses('a month without prices', () => E.income(m, { ...H, end_year: 2019 }), 'month'); refuses('no household', () => E.income(m), 'household');
for (const h of [{ income: 0 }, { size: 1, kids: 0, earners: 0 }, { size: 30, kids: 29, earners: 30 }, { age: 18 }, { age: 110 }, { urban: false }, { income: 1e12 }]) takes(JSON.stringify(h), () => E.income(m, { ...H, ...h }));

// Spending amounts
refuses('11 amounts', () => E.spending(m, H, blank.slice(1)), '12'); refuses('amounts by name', () => E.spending(m, H, { housing: 5 }), '12');
refuses('negative spending', () => E.spending(m, H, at(2, -5)), 'housing'); refuses('spending as text', () => E.spending(m, H, at(0, '5')), 'food_home'); refuses('spending that is not a number', () => E.spending(m, H, at(0, NaN)), 'food_home');
takes('zeros', () => E.spending(m, H, blank.map(() => 0))); takes('1.2e13 a year, which the form can send', () => E.spending(m, H, at(2, 1.2e13)));

// Assets, debts and total spending
refuses('a misspelled asset', () => E.wealth(m, H, { a_bnk: 5 }, null), 'a_bnk'); refuses('a total, which the engine works out', () => E.wealth(m, H, { networth: 5 }, null), 'networth');
refuses('a negative debt', () => E.wealth(m, H, { d_cards: -5 }, null), 'd_cards'); refuses('an asset as text', () => E.wealth(m, H, { a_bank: '5' }, null), 'a_bank'); refuses('no list of balances', () => E.wealth(m, H, null, null), 'own');
refuses('negative total spending', () => E.wealth(m, H, {}, -1), 'spent');
takes('balances left out, null or 0', () => E.wealth(m, H, { a_bank: 0, d_cards: null }, 0)); takes('total spending left out', () => E.wealth(m, H, {}));

// Traits to match on
refuses('an unknown trait, income', () => E.income(m, H, ['sise']), 'sise'); refuses('an income-only trait, net worth', () => E.wealth(m, H, {}, null, ['earners']), 'earners'); refuses('a trait that is not in a list', () => E.income(m, H, 'size'), 'list');
takes('no traits at all', () => { E.income(m, H, []); E.wealth(m, H, {}, null, []); });
console.log(failed ? `${failed} failed` : 'all passed'); process.exit(failed ? 1 : 0);

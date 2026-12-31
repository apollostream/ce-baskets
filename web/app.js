// The page: form, results and saving. All calculations are in engine.js, run by worker.js.
(function () {
  'use strict';
  const CATS = ['food_home', 'food_away', 'housing', 'utilities', 'vehicles', 'transport_other', 'health', 'entertainment', 'clothing_care', 'education_childcare', 'contributions', 'other'];
  const LAB = { food_home: 'Groceries', food_away: 'Dining out', housing: 'Housing payment', utilities: 'Utilities and phone', vehicles: 'Vehicle purchases', transport_other: 'Other transportation', health: 'Healthcare', entertainment: 'Entertainment',
    clothing_care: 'Clothing and personal care', education_childcare: 'Education and childcare', contributions: 'Gifts and donations', other: 'Everything else', total: 'Total', rest: 'Total without vehicle purchases' };
  const HELP = { food_home: 'Supermarket bills, including household supplies.', food_away: 'Restaurants, takeout, school meals, food on trips.', housing: 'Rent; or mortgage interest, property tax, home insurance and repairs. Leave out mortgage principal.',
    utilities: 'Electricity, gas, water, trash, phone. Internet goes in everything else.', vehicles: 'Always for the whole 12 months: car, truck or motorcycle price less trade-in. Not loan payments, campers or boats.', transport_other: 'Fuel, insurance, repairs, loan interest, leases, fares, flights.',
    health: 'Premiums you pay, visits, dental, drugs, supplies.', entertainment: 'Streaming, cable, events, hobbies, pets, sports, books. Also campers, boats and RVs.', clothing_care: 'Clothes, shoes, laundry, haircuts.',
    education_childcare: 'Tuition, supplies, student loan interest, daycare, deposits to education savings (529) accounts.', contributions: 'Charity, church, child support, support for others.', other: 'Internet, furnishings, home services, alcohol, tobacco, hotels, life insurance, fees, credit card interest.' };
  const OWN = { a_home: ['Home', 'What your main home would sell for. $0 if you rent.'], a_vehicles: ['Vehicles', 'What your cars, trucks, campers and boats would sell for.'], a_bank: ['Bank accounts', 'Checking, savings, money market accounts and CDs.'],
    a_retirement: ['Retirement accounts', '401(k), 403(b), IRA and similar balances. Not traditional pensions or Social Security.'], a_investments: ['Other investments', 'Stocks, bonds, mutual funds, trusts, annuities and cash value of life insurance, outside retirement accounts.'],
    a_other: ['Other property and assets', 'Second homes at full value; land, rental buildings and businesses after subtracting what is owed on them; valuables.'], d_home: ['Mortgage and home equity', 'What you still owe on your main home, including home equity loans.'],
    d_vehicles: ['Vehicle loans', 'What you still owe on cars, trucks and other vehicles.'], d_student: ['Student loans', 'What you still owe.'], d_cards: ['Credit card balances', "Only what you carry over after the last payment, not this month's charges."],
    d_other: ['Other debts', 'Loans on second homes, personal loans, credit lines, buy now, pay later, loans from a retirement plan.'] };
  const WROWS = ['networth', 'assets', 'debts', ...Object.keys(OWN)], WLAB = Object.assign({ networth: 'Net worth', assets: 'All assets', debts: 'All debts' }, ...Object.entries(OWN).map(([k, v]) => ({ [k]: v[0] })));
  const TRAITS = { income: { size: 'size', age: 'ages', home: 'home type', earners: 'number of earners', prices: 'local prices' }, wealth: { age: 'age', income: 'income', home: 'home type', size: 'size' } };
  const STATES = 'AL Alabama,AK Alaska,AZ Arizona,AR Arkansas,CA California,CO Colorado,CT Connecticut,DE Delaware,DC District of Columbia,FL Florida,GA Georgia,HI Hawaii,ID Idaho,IL Illinois,IN Indiana,IA Iowa,KS Kansas,KY Kentucky,LA Louisiana,ME Maine,MD Maryland,MA Massachusetts,MI Michigan,MN Minnesota,MS Mississippi,MO Missouri,MT Montana,NE Nebraska,NV Nevada,NH New Hampshire,NJ New Jersey,NM New Mexico,NY New York,NC North Carolina,ND North Dakota,OH Ohio,OK Oklahoma,OR Oregon,PA Pennsylvania,RI Rhode Island,SC South Carolina,SD South Dakota,TN Tennessee,TX Texas,UT Utah,VT Vermont,VA Virginia,WA Washington,WV West Virginia,WI Wisconsin,WY Wyoming'.split(',').map(s => [s.slice(0, 2), s.slice(3)]);
  const MONTHS = 'January February March April May June July August September October November December'.split(' ');
  const FIRST = 2020 * 12 + 11, LAST = 2026 * 12 + 10; // the months the price data cover: December 2020 to November 2026
  const FAMILY = { income: 110000, state: 'CA', tenure: 'renter', size: 3, kids: 1, age: 45, earners: 2, urban: true, ending: '2026-11', per: '1', food_home: 9600, food_away: 5200, housing: 27600, utilities: 5400, vehicles: 0, transport_other: 8800, health: 3900, entertainment: 3100,
    clothing_care: 2400, education_childcare: 1500, contributions: 600, other: 7000, a_home: 0, a_vehicles: 22000, a_bank: 18000, a_retirement: 65000, a_investments: 0, a_other: 0, d_home: 0, d_vehicles: 0, d_student: 31000, d_cards: 4200, d_other: 0 };
  // Percentile and margin of the family's net worth. web/tests/page.py checks these against the engine.
  const PUZZLE = [['All U.S. families', 32, 1, 'Among all U.S. families', 'They look like they are falling behind.'], ['All renters', 77, 3, 'Among all U.S. renters', 'Now they look comfortably ahead.'],
    ['Families like them', 57, 11, 'Among renters of similar age, income and size', 'They are close to the middle. Their money never changed; only the comparison did.']];
  const KEY = 'compare-my-household:v1', $ = id => document.getElementById(id);

  // ---------- small tools ----------
  function el(tag, props, ...kids) {
    const e = document.createElement(tag);
    for (const [k, v] of Object.entries(props || {})) if (v !== null && v !== undefined && v !== false) {
      if (k === 'class') e.className = v; else if (k.startsWith('on')) e.addEventListener(k.slice(2), v); else if (k === 'checked' || k === 'value') e[k] = v; else e.setAttribute(k, v === true ? '' : v);
    }
    return put(e, ...kids);
  }
  function put(e, ...kids) { e.append(...kids.flat(2).filter(c => c !== null && c !== undefined && c !== false)); return e; }
  const at = (e, left, width) => { e.style.left = left + '%'; if (width !== undefined) e.style.width = width + '%'; return e; };
  const usd = v => v === null ? '' : (Math.round(v) < 0 ? '-' : '') + '$' + Math.abs(Math.round(v)).toLocaleString('en-US');
  const pct = v => v === null ? '' : v > 0 && v < 1 ? 'under 1%' : Math.round(v) + '%';
  const ordinal = p => { const n = Math.round(p), t = n % 100; return n + (t >= 11 && t <= 13 ? 'th' : ['th', 'st', 'nd', 'rd'][n % 10] || 'th'); };
  const listing = (v, last) => v.length < 2 ? v.join('') : v.slice(0, -1).join(', ') + ' ' + last + ' ' + v[v.length - 1];
  const margin = se => Math.max(1, Math.round(2 * se));
  const number = s => { const t = String(s).trim().replace(/[$,\s]/g, ''); return t === '' ? null : /^-?(\d+\.?\d*|\.\d+)$/.test(t) ? +t : NaN; };
  const yearly = (k, per) => k === 'vehicles' ? 1 : +per;

  // 100 houses in order. `near`: how many places the true position may be off, or null while unknown.
  function street(box, p, near) {
    const you = Math.min(100, Math.max(1, Math.round(p)));
    while (box.children.length < 100) box.append(el('i'));
    [...box.children].forEach((h, i) => { const n = i + 1; h.className = n === you ? 'you' : near && Math.abs(n - you) <= near ? 'maybe' : n < you ? 'less' : ''; });
    box.setAttribute('role', 'img'); box.setAttribute('aria-label', `100 houses in order; this household is number ${you}`);
  }

  // ---------- the puzzle ----------
  function puzzle(j) { const [, p, m, who, so] = PUZZLE[j]; street($('demo-street'), p, m); $('demo-say').replaceChildren(who + ', they are at the ', el('strong', {}, ordinal(p) + ' percentile'), `, give or take ${m}. ${so}`); }
  PUZZLE.forEach(([name], j) => $('demo-choices').append(el('label', {}, el('input', { type: 'radio', name: 'puzzle', checked: j === 0, onchange: () => puzzle(j) }), el('span', {}, name))));
  puzzle(0);

  // ---------- the form ----------
  const inputs = {};
  function row(k, label, help, control, cls) {
    const box = el('div', { class: 'box' + (cls && cls.includes('usd') ? ' usd' : '') }, control);
    inputs[k] = control; control.id = 'e-' + k;
    if (help) control.setAttribute('aria-describedby', 'h-' + k);
    return el('div', { class: 'row' + (cls && cls.includes('wide') ? ' wide' : '') }, el('label', { for: 'e-' + k }, label), box, help && el('span', { class: 'help', id: 'h-' + k }, help), el('span', { class: 'err', id: 'x-' + k }));
  }
  const box = () => el('input', { type: 'text', inputmode: 'decimal' });
  const select = opts => el('select', {}, opts.map(([v, t]) => el('option', { value: v }, t)));
  const ends = []; for (let t = LAST; t >= FIRST; t--) ends.push([`${Math.floor(t / 12)}-${t % 12 + 1}`, `${MONTHS[t % 12]} ${Math.floor(t / 12)}`]);
  const urban = el('input', { type: 'checkbox', checked: true });
  put($('f-household'), 
    row('income', 'Income before taxes', 'For the whole household, per year.', box(), 'usd'),
    row('state', 'State', null, select([['', 'Choose'], ...STATES]), 'wide'),
    row('tenure', 'Home', null, select([['', 'Choose'], ['renter', 'Rent'], ['mortgage', 'Own, with a mortgage'], ['owned', 'Own, no mortgage']]), 'wide'),
    row('size', 'People in the household', 'Including you.', box()), row('kids', 'Of those, under 18', null, box()), row('age', 'Your age', null, box()), row('earners', 'People with earnings', 'Anyone who worked for pay in the 12 months.', box()),
    row('ending', '12 months ending', 'The period your income and spending cover.', select(ends), 'wide'), el('label', { class: 'tick' }, urban, 'Urban or suburban area'));
  inputs.urban = urban;
  const per = ['1', '12'].map(v => el('input', { type: 'radio', name: 'per', value: v, checked: v === '1' })), filledBox = el('div');
  put($('f-spent'), el('div', { class: 'radios', role: 'radiogroup', 'aria-label': 'Amounts are' }, el('label', {}, per[0], 'Yearly amounts'), el('label', {}, per[1], 'Monthly amounts')),
    el('p', { class: 'note' }, "Leave blank anything you don't know. Blank is not zero."), filledBox, CATS.map(k => row(k, LAB[k], HELP[k], box(), 'usd')));
  put($('f-own'), el('p', { class: 'note' }, "Balances today, not monthly or yearly amounts. Leave blank anything you don't know; enter 0 for none. Net worth needs every box."),
    Object.entries(OWN).map(([k, [l, t]]) => [k === 'a_home' && el('h3', {}, 'Own'), k === 'd_home' && el('h3', {}, 'Owe'), row(k, l, t, box(), 'usd')]).flat(),
    el('p', {}, el('button', { type: 'button', class: 'plain', onclick: () => { Object.keys(OWN).forEach(k => { if (number(inputs[k].value) === null) inputs[k].value = '0'; }); changed(); } }, 'Set blank boxes here to 0')));
  const same = el('input', { type: 'checkbox' }), save = el('input', { type: 'checkbox' }), status = el('p', { class: 'note status', role: 'status' }), savedBox = el('div');
  put($('f-end'), el('label', { class: 'tick' }, same, 'Compare spending only with households paying about what I pay for housing'), el('button', { class: 'go' }, 'Compare'), status, el('label', { class: 'tick' }, save, 'Save my entries in this browser'), savedBox);

  const getPer = () => per[1].checked ? '12' : '1', setPer = v => { per[+(v === '12')].checked = true; };
  const FIELDS = ['income', 'state', 'tenure', 'size', 'kids', 'age', 'earners', 'ending', ...CATS, ...Object.keys(OWN)];
  const readForm = () => Object.assign({ urban: urban.checked, per: getPer() }, ...FIELDS.map(k => ({ [k]: inputs[k].value })));
  function writeForm(v) { FIELDS.forEach(k => { if (v[k] !== undefined && v[k] !== null) { const o = inputs[k], s = String(v[k]); if (o.tagName !== 'SELECT' || [...o.options].some(q => q.value === s)) o.value = s; } }); urban.checked = v.urban !== false; setPer(String(v.per)); }

  function problem(k, text) { $('x-' + k).textContent = text || ''; if (text) inputs[k].setAttribute('aria-invalid', 'true'); else inputs[k].removeAttribute('aria-invalid'); }
  // Returns the entries as numbers, or null after marking what to fix.
  function readEntries() {
    const v = {}, bad = [], fail = (k, t) => { problem(k, t); bad.push(k); };
    FIELDS.forEach(k => problem(k));
    for (const k of FIELDS) {
      if (k === 'state' || k === 'tenure') { v[k] = inputs[k].value; if (!v[k]) fail(k, 'Choose one.'); continue; }
      if (k === 'ending') { v[k] = inputs[k].value; continue; }
      const n = v[k] = number(inputs[k].value), count = ['size', 'kids', 'age', 'earners'].includes(k);
      if (Number.isNaN(n)) fail(k, 'Enter a number, such as 9600.');
      else if (n === null) { if (k === 'kids') v[k] = 0; else if (count || k === 'income') fail(k, k === 'income' ? 'Enter your household income. Only this section is required.' : 'Enter a number.'); }
      else if (n < 0) fail(k, OWN[k] ? 'Enter assets and debts as positive amounts.' : 'This cannot be negative.');
      else if (n > 1e12) fail(k, 'This number is too large.');
      else if (count && !Number.isInteger(n)) fail(k, 'Enter a whole number.');
      else if (k === 'size' && (n < 1 || n > 30)) fail(k, 'Enter 1 to 30.');
      else if (k === 'age' && (n < 18 || n > 110)) fail(k, 'Enter 18 to 110.');
    }
    if (!bad.length && v.kids >= v.size) fail('kids', 'This must be less than the number of people.');
    if (!bad.length && v.earners > v.size) fail('earners', 'This cannot be more than the number of people.');
    if (!bad.includes('housing') && same.checked && !(v.housing > 0)) fail('housing', 'Enter a housing payment above $0 to compare on housing cost.');
    if (bad.length) { reveal(bad[0]); inputs[bad[0]].focus(); return null; }
    const p = getPer(), [y, m] = v.ending.split('-').map(Number);
    return { h: { income: v.income, state: v.state, tenure: v.tenure, size: v.size, kids: v.kids, age: v.age, earners: v.earners, urban: urban.checked, end_year: y, end_month: m },
      spend: CATS.map(k => v[k] === null ? null : v[k] * yearly(k, p)), own: Object.fromEntries(Object.keys(OWN).map(k => [k, v[k]])), examples: CATS.filter(isExample) };
  }

  // ---------- the two sections that fold away ----------
  function reveal(k) { const d = inputs[k].closest('details'); if (d) d.open = true; }
  // Say on each bar what is inside, so that nothing is hidden without a trace.
  function drawCounts() {
    const n = ks => ks.filter(k => inputs[k].value.trim() !== '').length, text = (a, all) => a ? `${a} of ${all} entered` : 'Nothing entered', copied = CATS.filter(isExample).length, own = Object.keys(OWN);
    $('n-spent').textContent = copied === 12 ? 'Example budget' : text(n(CATS), 12) + (copied ? `, ${copied} from the example budget` : '');
    $('n-own').textContent = text(n(own), own.length);
  }
  function addSpending() { const k = CATS.find(c => inputs[c].value.trim() === '') || CATS[0]; reveal(k); inputs[k].scrollIntoView({ block: 'center' }); inputs[k].focus({ preventScroll: true }); }

  // ---------- amounts copied from an example budget ----------
  let filled = null; // { now, old, per, oldPer, name }
  const isExample = k => !!filled && filled.per === getPer() && number(inputs[k].value) === filled.now[k];
  function fill(j) {
    const budget = answers.spending.result.budgets[j], p = getPer(), now = {};
    CATS.forEach((k, c) => { now[k] = Math.round(budget[c] / yearly(k, p)); });
    filled = { now, per: p, name: ['lower', 'middle', 'higher'][j], old: filled ? filled.old : Object.fromEntries(CATS.map(k => [k, inputs[k].value])), oldPer: filled ? filled.oldPer : p };
    CATS.forEach(k => { inputs[k].value = String(now[k]); });
    shown = { set: 1 + j + (p === '12' ? 3 : 0), examples: CATS, drop: false }; drawFilled(); drawSpending(); keep();
    say(`Filled with the ${filled.name} example budget.`);
  }
  function undo() { CATS.forEach(k => { inputs[k].value = filled.old[k]; }); setPer(filled.oldPer); filled = null; if (shown) shown = { set: 0, examples: asked.examples, drop: true }; drawFilled(); if (answers.spending) drawSpending(); keep(); say('Restored your amounts.'); }
  function drawFilled() { if (filled) $('spent').open = true; drawCounts(); filledBox.replaceChildren(...(filled ? [el('div', { class: 'warn' }, `Filled with the ${filled.name} example budget. Replace each amount with your own, then press Compare. Amounts you leave unchanged show as hollow dots, and their percentiles carry an asterisk.`, el('button', { type: 'button', class: 'plain', onclick: undo }, 'Undo and restore what I had'))] : [])); }

  // ---------- saving, off unless the box is ticked ----------
  let timer = null, savedAt = null, restored = false;
  function drawSaved(text) {
    const when = savedAt && new Date(savedAt).toLocaleString('en-US', { month: 'short', day: 'numeric', hour: 'numeric', minute: '2-digit', second: '2-digit' });
    savedBox.replaceChildren(el('p', { class: 'note' }, text || (!savedAt ? 'Not saved. Tick the box to save now and after every change.' : restored ? `Restored your entries saved ${when}.` : save.checked ? `Saved ${when}.` : `Saving is off. Your last save is kept: ${when}.`)),
      ...(savedAt ? [el('button', { type: 'button', class: 'plain', onclick: forget }, 'Delete saved entries')] : []));
  }
  function store() { try { const now = Date.now(); localStorage.setItem(KEY, JSON.stringify({ at: now, entries: readForm(), filled })); savedAt = now; restored = false; drawSaved(); } catch (e) { drawSaved('This browser did not allow saving. Private windows often block it.'); } }
  function keep() { clearTimeout(timer); if (save.checked) timer = setTimeout(store, 600); }
  function forget() { clearTimeout(timer); try { localStorage.removeItem(KEY); } catch (e) { /* nothing stored */ } savedAt = null; restored = false; save.checked = false; drawSaved('Saved entries deleted. What is on the page stays until you reload.'); }
  save.addEventListener('change', () => { if (save.checked) store(); else { clearTimeout(timer); drawSaved(); } });
  addEventListener('pagehide', () => { if (timer && save.checked) { clearTimeout(timer); store(); } });

  // ---------- the worker ----------
  let worker = null, state = 'idle', waiting = null, next = 0;
  const ids = {}, answers = { income: null, spending: null, wealth: null };
  let asked = null, shown = null, compared = '';
  const say = t => { status.textContent = t; };
  function load() {
    if (state === 'loading' || state === 'ready') return;
    state = 'loading';
    if (worker) worker.terminate();
    // Started from a blob, the worker is held to this page's rule against outside connections.
    const url = f => JSON.stringify(new URL(f, location.href).href), src = URL.createObjectURL(new Blob([`importScripts(${url('engine.js')},${url('worker.js')})`], { type: 'text/javascript' }));
    worker = new Worker(src); worker.onmessage = hear; worker.onerror = () => failed(); worker.postMessage({ type: 'load', url: new URL('data/model.pack', location.href).href });
  }
  function failed(old) { state = 'idle'; waiting = null; say(old ? 'This browser is too old to run the page. Update it, or try another one.' : 'The survey data did not download. Check your connection and press Compare again.'); if (!answers.spending) drawStart(); }
  function hear(e) {
    const q = e.data;
    if (q.type === 'progress') { if (waiting) say(`Downloading the survey data: ${(q.got / 1e6).toFixed(1)}${q.total ? ' of ' + (q.total / 1e6).toFixed(1) : ''} MB. This happens once per visit.`); return; }
    if (q.type === 'ready') { state = 'ready'; if (waiting) { const w = waiting; waiting = null; w(); } return; }
    if (q.type === 'failed') return failed(q.old);
    if (ids[q.kind] !== q.id) return;
    if (q.type === 'refused') { answers[q.kind] = { error: q.message }; if (q.kind === 'spending') say(''); }
    if (q.type === 'answer') answers[q.kind] = { result: q.result, margins: null };
    if (q.type === 'margins') answers[q.kind].margins = q.margins;
    draw[q.kind]();
    if (q.kind === 'spending') say(q.type === 'answer' && !q.result.weak ? 'Working out the margins.' : '');
  }
  function ask(kind, extra) { ids[kind] = ++next; worker.postMessage(Object.assign({ kind, id: next, h: asked.h }, extra)); }
  const similar = { income: Object.keys(TRAITS.income), wealth: Object.keys(TRAITS.wealth) };
  const askIncome = () => ask('income', { similar: similar.income });
  const askWealth = () => { const s = asked.spend; ask('wealth', { own: asked.own, similar: similar.wealth, spent: asked.examples.length || s.includes(null) ? null : s.reduce((a, b) => a + b, 0) }); };

  function compare() {
    const q = readEntries();
    if (!q) { say('Fix the marked entries, then press Compare.'); return; }
    asked = q; compared = JSON.stringify([readForm(), same.checked]);
    const go = () => { say('Comparing.'); shown = { set: 0, examples: q.examples, drop: false }; build(); ask('spending', { spend: q.spend, givenHousing: same.checked }); askIncome(); askWealth();
      if (matchMedia('(max-width: 1080px)').matches) { $('results').scrollIntoView(); $('results').focus({ preventScroll: true }); } };
    if (state === 'ready') return go();
    waiting = go; say('Getting the survey data ready.'); load();
  }
  function changed() { drawCounts(); $('try-line').hidden = FIELDS.some(k => k !== 'ending' && inputs[k].value); keep(); if (compared && state === 'ready') { const now = JSON.stringify([readForm(), same.checked]) !== compared; if (now) say('Entries changed. Press Compare to update the results.'); } }
  $('form').addEventListener('submit', e => { e.preventDefault(); compare(); });
  $('form').addEventListener('input', e => { if (e.target === save) return; const k = e.target.id.slice(2); if (e.target.id && $('x-' + k)) problem(k); changed(); });
  $('form').addEventListener('focusin', load, { once: true });
  $('try').addEventListener('click', () => { writeForm(FAMILY); $('own').open = $('spent').open = true; changed(); compare(); });

  // ---------- results ----------
  const part = {};
  function drawStart() { $('results').replaceChildren(el('section', { class: 'start' }, el('h2', {}, 'Your comparison appears here'), el('p', {}, 'Only the first section of the form is required. You will see the usual range for each kind of spending even if you leave the amounts blank.'), el('p', {}, 'Add what you own and owe to see where your net worth falls.'))); }
  function switches(kind, askAgain) {
    return el('div', { class: 'switches' }, Object.entries(TRAITS[kind]).map(([k, name]) => { const pick = on => () => { similar[kind] = Object.keys(TRAITS[kind]).filter(t => t === k ? on : similar[kind].includes(t)); askAgain(); }, was = similar[kind].includes(k), id = kind + '-' + k;
      return el('fieldset', {}, el('legend', {}, name[0].toUpperCase() + name.slice(1)), el('div', { class: 'radios' }, el('label', {}, el('input', { type: 'radio', name: id, value: 'similar', checked: was, onchange: pick(true) }), 'Similar'), el('label', {}, el('input', { type: 'radio', name: id, value: 'all', checked: !was, onchange: pick(false) }), 'All'))); }));
  }
  let unit = 'usd';
  function build() { // the fixed parts; the changing parts are filled in by draw
    if (part.income) { ['income', 'spending', 'wealth'].forEach(k => part[k].classList.add('old')); return; }
    ['income', 'spendHead', 'spending', 'budgets', 'wealth', 'care'].forEach(k => { part[k] = el('div'); });
    const units = [['usd', 'Dollars'], ['pct', 'Percent of total spending']].map(([v, t]) => el('label', {}, el('input', { type: 'radio', name: 'unit', value: v, checked: v === unit, onchange: () => { unit = v; drawSpending(); } }), t));
    $('results').replaceChildren(
      el('section', { id: 'r-income' }, el('h2', {}, 'Income'), el('p', { class: 'note' }, 'Compare with households that are similar to yours, or with all of them, on each trait.'), switches('income', askIncome), part.income),
      el('section', { id: 'r-spending' }, part.spendHead, el('div', { class: 'radios', role: 'radiogroup', 'aria-label': 'Show spending and budgets as' }, units), part.spending),
      el('section', { id: 'r-budgets' }, el('h2', {}, 'Three whole budgets from households like yours'), el('p', { class: 'note' }, 'Simulated yearly budgets near the lower quarter, middle and upper quarter of total spending. They add up, unlike a list of averages.'), part.budgets, el('p', { class: 'note' }, 'The buttons copy a budget into the form, as a starting point to edit. These are examples of what similar households spend, not targets.')),
      el('section', { id: 'r-wealth' }, el('h2', {}, 'Net worth and debt'), el('p', { class: 'note' }, 'Compare with families that are similar to yours, or with all of them, on each trait.'), switches('wealth', askWealth), part.wealth),
      el('section', { id: 'r-care' }, el('h2', {}, 'Read this with care'), part.care));
  }
  const among = (kind, who) => { const on = similar[kind], n = TRAITS[kind], a = Object.keys(n).filter(k => on.includes(k)).map(k => n[k]), b = Object.keys(n).filter(k => !on.includes(k)).map(k => n[k]); return a.length ? `Among U.S. ${who} of similar ${listing(a, 'and')}${b.length ? ', with any ' + listing(b, 'or') : ''}.` : `Among all U.S. ${who}.`; };
  function verdict(what, p, se) {
    const s = p > 99 ? ['above the 99th percentile', ''] : p < 1 ? ['below the 1st percentile', ''] : [ordinal(p) + ' percentile', se === null ? '' : ` (give or take ${margin(se)})`];
    const box = el('div', { class: 'street small' }); street(box, p, se === null ? null : margin(se));
    return [el('p', { class: 'big' }, `Your ${what} is ${p > 99 || p < 1 ? '' : 'at the '}`, el('strong', {}, s[0]), s[1] + '.'), box, el('p', { class: 'note' }, 'Each house is one in 100, from the least to the most. Red is you.', se === null ? '' : ' Pink is where you could be, given the margin.')];
  }
  const weakNote = t => el('div', { class: 'warn' }, el('strong', {}, 'Weak comparison. '), t);

  function drawIncome() {
    const a = answers.income, i = a.result; part.income.classList.remove('old');
    if (a.error) { part.income.replaceChildren(el('p', { class: 'warn' }, a.error)); return; }
    part.income.replaceChildren(...(i.percentile === null ? [el('p', { class: 'big' }, 'Too few similar households to rank your income. Try switching a trait to All.')] : verdict('income', i.percentile, i.se)),
      el('p', {}, `${among('income', 'households')} The middle one has ${usd(i.p50)}; the middle half have ${usd(i.p25)} to ${usd(i.p75)}.`));
  }

  // Rows of range charts with their numbers. scale: value to 0..100. rows: { name, r, se, rank, example, star, sum }
  function ranges(rows, scale, ticks, fmt, heads, any) {
    const grid = () => ticks.map(t => at(el('span', { class: 'g' + (t[0] === 0 ? ' zero' : '') }), scale(t[0])));
    const cell = (c, ...k) => el('div', { class: 'c-' + c, role: 'cell' }, ...k), head = (c, ...k) => el('div', { class: 'c-' + c, role: 'columnheader' }, ...k), rr = 'rr' + (any ? ' six' : '');
    const axis = el('div', { class: 'track axis', 'aria-hidden': 'true' }, ticks.map(t => { const x = scale(t[0]); return at(el('span', { class: x < 6 ? 'first' : x > 94 ? 'last' : '' }, t[1]), x); }));
    return el('div', { class: 'ranges', role: 'table', 'aria-label': heads.title }, el('div', { class: rr + ' head', role: 'row' }, head('name'), head('track', axis), head('you', heads.you), head('mid', 'Middle', el('small', {}, 'and middle half')), any && head('any', 'Have any'), head('rank', heads.rank)),
      rows.map(q => {
        const r = q.r, empty = r.p25 === 0 && r.p75 === 0 && !r.yours, t = el('div', { class: 'track', 'aria-hidden': 'true' }, grid());
        if (empty) t.append(el('span', { class: 't-none' }, `${Math.round(100 - r.any)}% had none`));
        else { const x = [r.p10, r.p25, r.p50, r.p75, r.p90].map(scale); t.append(at(el('span', { class: 't-line' }), x[0], x[4] - x[0]), at(el('span', { class: 't-bar' }), x[1], x[3] - x[1]), at(el('span', { class: 't-mid' }), x[2])); if (r.yours !== null) t.append(at(el('span', { class: 't-you' + (q.example ? ' ex' : '') }), scale(r.yours))); }
        const p = r.percentile, none = r.yours === 0 && r.any < 99.5 && !q.signed, star = q.star ? ' *' : '';
        const rank = p === null ? [] : none ? [`none, like ${Math.round(100 - r.any)}%${star}`] : [p > 99 ? 'above 99' : p < 1 ? 'below 1' : String(Math.round(p)), q.se === null ? '' : el('small', {}, ` (±${margin(q.se)})`), star];
        return el('div', { class: rr + (q.sum ? ' sum' : ''), role: 'row', 'data-item': q.key }, el('div', { class: 'c-name', role: 'rowheader' }, q.name), cell('track', t), cell('you', fmt(r.yours)), cell('mid', fmt(r.p50), el('small', {}, `${fmt(r.p25)} to ${fmt(r.p75)}`)), any && cell('any', q.signed ? '' : Math.round(r.any) + '%'),
          el('div', { class: 'c-rank', role: 'cell', 'data-before': none ? '' : 'Percentile ' }, ...rank));
      }));
  }
  const keyList = ex => el('ul', { class: 'keys' }, [['bar', 'Middle half'], ['line', '10th to 90th percentile'], ['mid', 'Middle'], ['you', 'You'], ...(ex ? [['ex', 'Amount from the example budget']] : [])].map(([c, t]) => el('li', {}, el('b', { class: 'k-' + c }), t)));

  // Why dots are missing, and what to do about it. Nothing when every category has an amount.
  function spendingHint(share, drop) {
    const hint = (...k) => [el('p', { class: 'hint' }, ...k)], go = t => el('button', { type: 'button', class: 'link', onclick: addSpending }, t);
    if (drop && CATS.some(k => inputs[k].value.trim() !== '')) return hint('Your own amounts are back in the form. Press Compare to see where they fall.');
    const blank = drop ? CATS : CATS.filter((k, c) => !shown.set && asked.spend[c] === null), see = share ? 'your percentages' : 'your total';
    if (!blank.length) return [];
    if (blank.length === 12) return hint('These are the usual ranges for households like yours. ', go('Add your spending'), ' to see where you fall. Not sure what you spend? Start from an ', el('a', { href: '#r-budgets' }, 'example budget'), ' and edit it.');
    return hint(go(blank.length === 1 ? 'Fill in the last category' : `Fill in the other ${blank.length} categories`), blank.length === 1 ? ` (${LAB[blank[0]].toLowerCase()})` : '', ` to see ${see}.`);
  }

  function drawSpending() {
    const a = answers.spending; part.spending.classList.remove('old');
    if (a.error) { part.spendHead.replaceChildren(el('h2', {}, 'Spending')); part.spending.replaceChildren(el('p', { class: 'warn' }, a.error)); part.budgets.replaceChildren(); part.care.replaceChildren(); return; }
    const s = a.result, share = unit === 'pct', fmt = share ? pct : usd, ex = shown.examples, drop = shown.drop && ex.length > 0;
    const budget = shown.set ? budgetEntries(s.budgets[(shown.set - 1) % 3], shown.set > 3 ? 12 : 1) : null;
    const items = share ? CATS : [...CATS, 'total', 'rest'];
    const rows = items.map((k, i) => {
      const c = share ? 14 + i : i, sum = i > 11, hide = drop && (share || sum || ex.includes(k)), t = s.table[c], yours = hide ? null : budget ? budget[c] : t.yours, p = hide ? null : s.percentile[shown.set][c];
      return { key: k, name: LAB[k], sum, r: Object.assign({}, t, { yours, percentile: p }), se: hide || !a.margins ? null : a.margins[shown.set][c], example: !drop && (ex.includes(k) || (sum && ex.length === 12)), star: !drop && ex.length > 0 && (share || sum || ex.includes(k)) };
    });
    const top = Math.max(...rows.map(q => Math.max(q.r.p90, q.r.yours || 0))), stars = rows.some(q => q.star && q.r.percentile !== null);
    const max = share ? Math.min(100, Math.max(40, top * 1.05)) : Math.max(1e5, top * 1.15), scale = share ? v => Math.min(100, 100 * v / max) : v => 100 * Math.log(Math.max(v, 100) / 100) / Math.log(max / 100);
    const ticks = share ? [0, 20, 40, 60, 80, 100].filter(t => t <= max).map(t => [t, t + '%']) : [[100, '≤ $100'], [1000, '$1k'], [10000, '$10k'], [100000, '$100k'], [1e6, '$1M'], [1e7, '$10M'], [1e8, '$100M']].filter(t => t[0] <= max);
    part.spendHead.replaceChildren(el('h2', {}, s.givenHousing ? 'Spending, among similar households paying about your housing cost' : 'Spending'),
      ...(s.weak ? [weakNote(`Few surveyed households resemble yours (about ${Math.round(s.effect)} after weighting), so percentiles are hidden and the ranges are rough.`)] : []));
    part.spending.replaceChildren(...spendingHint(share, drop), keyList(!drop && ex.length), ranges(rows, scale, ticks, fmt, { title: 'Spending', you: share ? 'You, share of total' : 'You, per year', rank: 'Your percentile' }),
      el('p', { class: 'note' }, share ? "Percentages are of each household's own total, so the middle values do not add to 100." : 'Each step on the scale multiplies dollars.', stars ? ' * Uses example amounts.' : ''));
    const B = s.budgets.map(b => { const t = b.reduce((x, y) => x + y, 0); return { v: share ? b.map(v => 100 * v / t) : b, t }; }), three = f => B.map(b => el('td', {}, f(b)));
    part.budgets.replaceChildren(el('table', { class: 'budgets' }, el('thead', {}, el('tr', {}, el('th', {}, ''), ['Lower', 'Middle', 'Higher'].map(t => el('th', { scope: 'col' }, t)))), el('tbody', {}, CATS.map((k, c) => el('tr', {}, el('th', { scope: 'row' }, LAB[k]), three(b => fmt(b.v[c])))),
      el('tr', { class: 'sum' }, el('th', { scope: 'row' }, share ? 'Total in dollars' : 'Total'), three(b => usd(b.t))), el('tr', {}, el('th', {}), [0, 1, 2].map(j => el('td', {}, el('button', { type: 'button', class: 'plain', id: 'fill' + (j + 1), 'aria-label': `Use the ${['lower', 'middle', 'higher'][j]} budget`, onclick: () => fill(j) }, ['Use lower', 'Use middle', 'Use higher'][j])))))));
    part.care.replaceChildren(el('ul', {}, [`About ${Math.round(s.effect)} similar households in the 2022-2024 survey support the spending comparison, after weighting.`, 'Local prices are state averages. A costly city and a cheap rural area in one state look the same here.',
      'Survey households forget some spending. If you track every dollar, you may look like a higher spender than you are.', 'Dollars are for your own 12 months. Loan principal, income taxes and retirement saving are not in the total.',
      'Income taxes are left out because the survey stopped including them in 2024, and its earlier figures were estimates, not what households reported. Property tax is inside the housing payment, and sales tax is inside each purchase.', 'A percentile shows what similar households do, not what is affordable or wise.'].map(t => el('li', {}, t))));
  }
  // An example budget as the form holds it, as 12 amounts, two totals and 12 shares.
  function budgetEntries(b, p) { const y = b.map((v, c) => { const q = yearly(CATS[c], p); return Math.round(v / q) * q; }), t = y.reduce((x, z) => x + z, 0); return [...y, t, t - y[4], ...y.map(v => 100 * v / t)]; }

  function drawWealth() {
    const a = answers.wealth; part.wealth.classList.remove('old');
    if (a.error) { part.wealth.replaceChildren(el('p', { class: 'warn' }, a.error)); return; }
    const s = a.result, h = asked.h, o = asked.own, nw = s.table.networth, r = s.ratio, se = k => a.margins ? a.margins[k] : null, w = v => Math.asinh(v / 1000);
    const note = h.tenure === 'renter' && (o.a_home > 0 || o.d_home > 0) ? 'You chose Rent but entered a home value or mortgage. Change Home in the form if you own your home.' : h.tenure === 'owned' && o.d_home > 0 ? 'You chose Own, no mortgage but entered a mortgage. Change Home in the form.' : h.tenure === 'mortgage' && o.d_home === 0 ? 'You chose Own, with a mortgage but entered $0 owed on it. Change Home in the form if it is paid off.' : null;
    const rows = WROWS.map(k => ({ key: k, name: WLAB[k], sum: k === 'networth', signed: k === 'networth', r: s.table[k], se: se(k), example: false, star: false }));
    const all = rows.flatMap(q => [q.r.p10, q.r.p90, q.r.yours || 0]), lo = w(Math.min(0, ...all)) - .25, hi = w(Math.max(1e5, ...all)) + .3, scale = v => 100 * (w(v) - lo) / (hi - lo);
    let last = -99; const ticks = [[-1e6, '-$1M'], [-1e5, '-$100k'], [-1e4, '-$10k'], [0, '$0'], [1e4, '$10k'], [1e5, '$100k'], [1e6, '$1M'], [1e7, '$10M'], [1e8, '$100M'], [1e9, '$1B']].filter(([v]) => { const x = scale(v); if (x < 0 || x > 100 || (x - last < 15 && v !== 0)) return false; last = x; return true; });
    const ratio = r.yours === null ? null : el('p', {}, `Your debts are ${Math.round(r.yours).toLocaleString('en-US')}% of your yearly income${r.percentile === null ? '' : `, higher than about ${Math.round(r.percentile)}% of these families${a.margins ? ` (give or take ${margin(a.margins.ratio)})` : ''}`}. The middle family's are ${Math.round(r.p50)}%; the middle half run from ${Math.round(r.p25)}% to ${Number.isFinite(r.p75) ? Math.round(r.p75) : 'over 1,000'}%.`);
    const items = [note && el('div', { class: 'warn' }, note), s.weak && weakNote('Too few families in the wealth survey resemble yours, so percentiles are hidden and the ranges are rough. Try switching a trait to All.'), ...(nw.percentile === null ? [] : verdict('net worth', nw.percentile, se('networth'))),
      nw.yours === null && el('p', {}, 'To see your net worth, open "What you own and owe" in the form and fill in every box.'),
      el('p', {}, among('wealth', 'families')), keyList(false), ranges(rows, scale, ticks, usd, { title: 'Net worth and debt', you: 'You', rank: 'Your percentile' }, true),
      el('p', { class: 'note' }, 'Equal steps multiply dollars; amounts below zero mean owing more than is owned.'), ratio, s.months !== null && el('p', {}, `Your bank accounts would cover about ${s.months.toLocaleString('en-US', { maximumFractionDigits: 1 })} months of the spending you entered.`),
      el('ul', { class: 'note' }, [`From ${s.families.toLocaleString('en-US')} families in the Federal Reserve's 2025 Survey of Consumer Finances. These are not the households in the spending comparison.`, 'The survey file has no location, so an expensive area is compared with the whole country. This matters most for home value and mortgage.',
        'Dollars are adjusted for general inflation since 2025, not for changes in house or stock prices.', 'Traditional pensions and future Social Security are not counted. Percentiles are least reliable for low incomes.'].map(t => el('li', {}, t)))];
    part.wealth.replaceChildren(...items.filter(Boolean));
  }
  const draw = { income: drawIncome, spending: drawSpending, wealth: drawWealth };

  // ---------- start ----------
  drawStart();
  try { const v = JSON.parse(localStorage.getItem(KEY)); if (v && v.entries) { writeForm(v.entries); filled = v.filled || null; savedAt = v.at; restored = true; save.checked = true; drawFilled(); $('own').open = Object.keys(OWN).some(k => inputs[k].value !== ''); $('spent').open = CATS.some(k => inputs[k].value !== ''); changedQuiet(); } } catch (e) { /* storage blocked or empty */ }
  drawSaved(); drawCounts();
  function changedQuiet() { $('try-line').hidden = FIELDS.some(k => k !== 'ending' && inputs[k].value); }
})();

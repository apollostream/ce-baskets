[README](../README.md) · [Methods](methods.md) · [Model](model.md) · [The page](../web/README.md)

# Using the engine in another app

`web/engine.js` holds every calculation of the page and nothing of its looks. It has no dependencies, makes no network requests and stores nothing. It needs one data file, `model.pack`, and runs in a browser, a web worker or Node. R is not needed.

This page describes the engine as it is now. It is not a versioned package, and names or results may change. **Copy `engine.js` and `model.pack` together, from the same commit,** and note which commit that was.

**Contents:** [Before you start](#before-you-start) · [Example](#example) · [Loading](#loading) · [The household](#the-household) · [Income](#income) · [Spending](#spending) · [Net worth and debts](#net-worth-and-debts) · [Showing the results](#showing-the-results) · [Speed](#speed) · [The data file](#the-data-file) · [Porting and checking](#porting-and-checking)

## Before you start

- **The engine refuses bad entries.** It throws an error that names the field: for example, for a misspelled home type, a negative amount, text in place of a number, or an unknown asset. It can't tell that a plausible number is wrong, such as a monthly amount given as yearly. Its messages are for developers, so check entries in your own form too. Copies of `engine.js` from before January 2027 did not do this.
- **Blank means unknown; 0 means none.** Pass `null` for unknown. Never turn a blank into 0.
- **It covers households in the United States only.**
- **A percentile of `null` is an answer.** It means that the amount was unknown, or that too few similar households were found. Don't replace it with a number.
- **Keep entries on the user's device** if you can. Everything runs there, so nothing has to be sent.

## Example

Save as `example.js` in the top folder of the repository and run `node example.js`. The household is fictional.

```js
const fs = require('fs'), zlib = require('zlib');
const { Engine } = require('./web/engine.js');

// Load: unzip the file, then pass its bytes as an ArrayBuffer of their own.
const raw = zlib.gunzipSync(fs.readFileSync('web/data/model.pack'));
const model = Engine.open(raw.buffer.slice(raw.byteOffset, raw.byteOffset + raw.length));

const household = { income: 85000, state: 'OH', tenure: 'renter', size: 3, kids: 1, age: 42, earners: 2,
  urban: true, end_year: 2026, end_month: 11 };

// Income: one call.
const income = Engine.income(model, household);
console.log('income percentile', Math.round(income.percentile));

// Spending: percentiles at once, then the margins, one replicate at a time.
const amounts = { food_home: 7200, food_away: 3600, housing: 14400, utilities: 4800, vehicles: 0, transport_other: 5400,
  health: 4200, entertainment: 2400, clothing_care: 1500, education_childcare: 900, contributions: 1200, other: null };
const spending = Engine.spending(model, household, Engine.CATS.map(k => amounts[k]));
for (let r = 1; r <= spending.reps; r++) spending.margin(r);
const margins = spending.finish();
Engine.CATS.forEach((k, i) => {
  const p = spending.result.percentile[0][i], se = margins[0][i];
  console.log(k, p === null ? 'no percentile' : `${Math.round(p)} (±${Math.max(1, Math.round(2 * se))})`);
});

// Net worth and debts: the same pattern, with amounts by name.
const wealth = Engine.wealth(model, household, { a_bank: 9000, d_cards: 2500 }, 48000);
for (let r = 1; r <= wealth.reps; r++) wealth.margin(r);
const wealthMargins = wealth.finish();
console.log('bank percentile', Math.round(wealth.result.table.a_bank.percentile), 'standard error', wealthMargins.a_bank.toFixed(1));
```

## Loading

`model.pack` is not in git. Build it with `./rebuild.sh`, or download the published copy as the [quick start](../README.md#quick-start) shows. `sha256sum -c data-raw/model.pack.sha256` tells you whether it is the version this commit describes.

`Engine.open(buffer)` takes the **uncompressed** contents as an `ArrayBuffer` and returns the model, which you pass to every other call. It throws an error if the file's format number is not 1. Open it once and keep it.

- **Node:** `require('./engine.js').Engine`, as above.
- **Browser or worker:** load `engine.js` as a classic script or with `importScripts`; it defines a global `Engine`. Unzip the file with `DecompressionStream('gzip')`. [`web/worker.js`](../web/worker.js) does all of this, and is the better starting point for a page, because it keeps the calculations from freezing it.

`model.meta.states` lists the 51 states, with `id` and `name`. `model.meta.months` lists the months that the 12-month period can end in, with `y` and `m`.

## The household

Every call takes the same object. The engine refuses anything outside these limits, which are the ones the page's form applies.

| Field | Meaning | Limits |
|---|---|---|
| `income` | Income before taxes over the 12 months, in dollars | 0 or more |
| `state` | Two-letter code, such as `'OH'`; `'DC'` is included | One of `meta.states` |
| `tenure` | `'renter'`, `'mortgage'` (owns, with a mortgage) or `'owned'` (owns, no mortgage) | Exactly one of these |
| `size` | People in the household | Whole number, 1 to 30 |
| `kids` | Of those, under 18 | Whole number, less than `size` |
| `age` | Age of the person answering | Whole number, 18 to 110 |
| `earners` | People who worked for pay in the 12 months | Whole number, 0 to `size` |
| `urban` | Urban or suburban area | `true` or `false` |
| `end_year`, `end_month` | Last month of the 12 months, as numbers | One of `meta.months`: December 2020 to November 2026 |

**Dollars:** amounts go in, and come back, in the dollars of the user's own period. The engine does the price conversions.

## Income

`Engine.income(model, household, similar)` returns the finished answer, margin included.

`similar` lists the traits to match on. Leave it out to match on all of `Engine.INCOME_TRAITS`: `size`, `age`, `home`, `earners`, `prices`. Traits left out of the list are ignored in matching.

| Result | Meaning |
|---|---|
| `yours` | The income entered |
| `p10`, `p25`, `p50`, `p75`, `p90` | Incomes of similar households at those percentiles |
| `percentile` | 0 to 100, or `null` if `weak` |
| `se` | Standard error of the percentile, in points, or `null` if `weak` |
| `households`, `effect` | Households matched, and how many they are worth after weighting |
| `weak` | `true` if too few similar households were found |

## Spending

`Engine.spending(model, household, spend, givenHousing)`

- **`spend`:** 12 **yearly** amounts, 0 or more or `null`, in the order of `Engine.CATS`: `food_home`, `food_away`, `housing`, `utilities`, `vehicles`, `transport_other`, `health`, `entertainment`, `clothing_care`, `education_childcare`, `contributions`, `other`. What belongs in each is explained [in the README](../README.md#using-the-page); housing excludes mortgage principal, for example.
- **`givenHousing`:** `true` also matches on the housing payment. It throws an error if that payment is not above 0, or if no similar household pays about that much.

It returns an object with the first answers in `result`, and the means to work out the margins:

| Part | Meaning |
|---|---|
| `result` | The answers, ready at once |
| `reps` | How many replicates the margins need: 44, or 0 if the answer is weak |
| `margin(r)` | Adds replicate `r`. Call it once for each `r` from 1 to `reps` |
| `finish()` | Returns the standard errors, in points. Call it after the last replicate |

Results come as lists of **26 measures**: positions 0 to 11 are the categories in `Engine.CATS` order, 12 is the total, 13 is the total without vehicle purchases, and 14 to 25 are the categories as a percent of total spending. The total and the percents need all 12 amounts, and position 13 needs all but vehicles; otherwise yours is `null`.

| In `result` | Meaning |
|---|---|
| `table[k]` | For measure `k`: `yours`, `p10` to `p90`, and `any`, the percent of similar households that spent anything on it |
| `percentile[0][k]` | The user's percentile, or `null` |
| `percentile[1]` to `[3]` | The same for the three example budgets, rounded to whole dollars a year |
| `percentile[4]` to `[6]` | The same for the example budgets, rounded to whole dollars a month |
| `budgets` | Three whole example budgets of 12 amounts, near the lower quarter, middle and upper quarter of total spending |
| `effect`, `weak` | Effective number of real surveyed households like this one; `weak` is `true` when there are too few |
| `givenHousing`, `drawsUsed` | Whether housing was matched, and the effective number of simulated budgets used |

`finish()` has the same shape as `percentile`: `finish()[0][k]` is the standard error for the user's measure `k`.

`Engine.asEntered(budget, per)` rounds a budget to whole dollars a year (`per` = 1) or a month (`per` = 12). The result is still yearly, and vehicles always stay whole dollars a year.

The simulation uses fixed seeds, so the same question always gets the same answer.

## Net worth and debts

`Engine.wealth(model, household, own, spent, similar)`

- **`own`:** an object of today's balances, **all 0 or more, debts included**. Assets are `a_home`, `a_vehicles`, `a_bank`, `a_retirement`, `a_investments`, `a_other`; debts are `d_home`, `d_vehicles`, `d_student`, `d_cards`, `d_other`. An item left out is unknown.
- **`spent`:** total yearly spending, used only for `months`. Use `null` if unknown.
- **`similar`:** traits to match on, as for income, from `Engine.WEALTH_TRAITS`: `age`, `income`, `home`, `size`.

It returns `result`, `reps`, `margin(r)` and `finish()`, used as for spending. `reps` is 100, or 0 if the answer is weak or no amount was given.

| In `result` | Meaning |
|---|---|
| `table[name]` | `yours`, `p10` to `p90`, `any` (percent of similar families where it is not 0) and `percentile`. Names are the 11 items plus `assets`, `debts` and `networth` |
| `ratio` | Debts as a percent of yearly income: `yours`, `p25`, `p50`, `p75`, `percentile`. `p` values can be `Infinity`, because some families have no income |
| `months` | Months of spending covered by `a_bank`, or `null` |
| `families`, `effect`, `weak` | Families matched, their effective number, and whether there were too few |

`assets` needs all six assets, `debts` all five debts, and `networth` both. `finish()` returns standard errors by the same names, plus `ratio`.

## Showing the results

The page follows these rules, and another app should have a reason to depart from them:

- **Margins:** show twice the standard error, rounded, and at least 1 point.
- **Ends of the range:** say "above the 99th" or "below the 1st" percentile, without a margin.
- **Zeros:** ties count half, so an amount of 0 that everyone shares gets percentile 50. For a user with 0, say how many similar households also have none (100 − `any`) rather than giving the percentile.
- **Weak answers:** when `weak` is `true`, show no percentile. `table` still holds amounts, but they come from too few or poorly matched households.
- **Meaning:** a percentile says what similar households do, not what is affordable or wise. [Limits](../README.md#limits) lists what else to tell people.

## Speed

On one desktop computer with Node, opening the model took about 0.5 seconds, the first spending answer 0.1 seconds and its margins 0.6 seconds. The uncompressed file is 17 MB, and the opened model takes more memory than that. Phones will be slower; see the [page's checks](../web/README.md#checks).

To keep a page responsive, run the replicates one at a time and let other work in between, as `web/worker.js` does.

## The data file

`model.pack` is one gzip file, written by [`data-raw/build_web.R`](../data-raw/build_web.R). Uncompressed, in order:

1. a 4-byte integer, the length of the header
2. the header, as JSON, padded with spaces so that the arrays start at a multiple of 8 bytes
3. the arrays, each starting at a multiple of 8 bytes

All numbers are little-endian. In the header, `parts` gives each array's `type` (`u8`, `u16`, `f32`, `f64`), start `at` in bytes after the header, and number of values `n`. Tables are stored column by column.

| Header field | Contents |
|---|---|
| `format` | 1. Raise it in `build_web.R` and `engine.js` whenever the layout changes |
| `n`, `families` | 7,801 surveyed households (spending) and 4,360 families (wealth) |
| `trees` | Trees per category, 60 |
| `order` | The 12 categories in **model order**, which differs from `Engine.CATS` |
| `items` | The 14 wealth measures, in the order of `s_y` |
| `months` | For each ending month, the factors that turn its dollars into 2024 dollars (`all`, and `f` by category in model order) and into 2025 dollars (`wealth`) |
| `states` | `id`, `name`, and `logp`, the log of the local price level (0 = national average) |
| `to2025` | Turns 2024 dollars into 2025 dollars |

| Array | Contents |
|---|---|
| `t_size` | Nodes in each of the 720 trees: 60 for each category, in model order |
| `t_var`, `t_split`, `t_right` | For each node: the variable tested (255 = leaf), the split value, and the position of the right child within its tree. The left child is the next node; go left if the value is at or below the split |
| `h_x` | Ten traits of each household: `log_inc`, `low`, `log_size`, `kids`, `age`, `earners`, `owned`, `renter`, `urban`, `logp` |
| `h_y`, `h_u` | Yearly spending by category, in 2024 dollars, and the transformed amounts the trees test, both in model order |
| `h_w`, `h_rep`, `h_income` | Survey weights, the 44 replicate weights, and income in 2024 dollars |
| `s_y`, `s_inc` | The 14 wealth measures, and income, in 2025 dollars |
| `s_x`, `s_ten` | Log income, low-income flag, age and log size; home type (1 mortgage, 2 owned, 3 renter) |
| `s_w`, `s_fam`, `s_imp` | Weight, family number, and which of the family's five copies this is |
| `s_rep` | 100 replicate weights, one row per family |

Variables 0 to 9 in `t_var` are the ten traits. Variables 10 to 21 are the categories already simulated, in model order. [The model in equations](model.md#2-spending-model) explains how the trees are used.

The file holds records from the public-use survey files, not only model settings. Credit the [surveys](../README.md#sources) in anything you build from it.

## Porting and checking

To rewrite the engine in another language, read the arrays above and follow [the equations](model.md). Then compare with the R answers, as [`web/tests/check.js`](../web/tests/check.js) does:

- **Income, net worth and the trees** use no random numbers in the engine, so they should agree to rounding.
- **Spending** is simulated, so a different random number generator gives slightly different answers. Gaps should look like simulation noise; `check.js` has the tolerances.

The commands, and the results to expect, are in [`web/README.md`](../web/README.md#checks). R's answers are in `web/tests/reference/`, so the comparison needs only `model.pack`. The check of the trees also needs a file from the full R build.

If you change a calculation here, change it in `R/` too and compare the two. [`CLAUDE.md`](../CLAUDE.md) has the rules for each kind of change.

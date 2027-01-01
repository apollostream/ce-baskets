# Net worth and debt: design

*Written before the tool was built and kept as a record. The [README](../../README.md) and the [methods page](../methods.md) describe the current version.*

**Purpose.** Show where a household's net worth, debts and assets fall among similar households. Approved by the author on 2026-12-31.

**Source.** Survey of Consumer Finances 2025 (Federal Reserve): summary extract, 999 replicate weights, and family size (X7001) from the full public file. The Consumer Expenditure Survey was rejected: about 4 in 10 retirement balances and 3 in 10 bank balances have no usable amount.

**Items.** Exhaustive and non-overlapping, so they add up to the Fed's totals.

- Assets: home (HOUSES); vehicles (VEHIC); bank (LIQ + CDS); retirement (RETQLIQ); investments (NMMF + STOCKS + BOND + SAVBND + OTHMA + CASHLI); other (OTHFIN + ORESRE + NNRESRE + BUS + OTHNFIN).
- Debts: home (MRTHEL); vehicles (VEH_INST); student (EDN_INST); credit cards (CCBAL); other (RESDBT + OTHLOC + OTH_INST + ODEBT; the Fed counts buy now, pay later inside OTH_INST).

**Similar.** Candidates: nearest households on age, income, owning or renting (with or without a mortgage) and family size; and a quantile forest on the same traits. No state is available.

**Scales.** Log income and log size, as before. Net worth can be zero or negative, so it uses the inverse hyperbolic sine, which acts like a log for large amounts of either sign.

**Checks, in order.**

1. Reproduce the Fed's 2025 median net worth by group, and the share holding each item. Pass: every median within one published standard error, and the item totals equal the Fed's totals.
2. Set aside a random 20% of families (all five imputed copies together). Choose the method and tuning by 5-fold cross-validation on the other 80%. Score: quantile loss on the scale asinh(dollars / 1,000), averaged over net worth, assets, debts and the 11 items, each divided by its training spread.
3. Use the simple nearest-household method unless the forest beats it by more than two standard errors.
4. Score the chosen method once on the 20%. The section ships only if it beats the whole-nation distribution by more than two standard errors, and the 80% range for net worth covers 75% to 85%.

**Error.** Fed formula: square root of 6/5 of the variance between imputed copies plus the replicate-weight variance.

**Dollars.** Entries are for today and are converted to 2025 dollars with the all-items CPI. This does not track house or stock prices.

**Privacy.** Same as spending: entries stay on this computer and are saved only on request.

## What this document does not settle

- How much the lack of location shifts home value and mortgage percentiles.
- Whether to add an estimated value for traditional pensions. The Fed's measure leaves it out.
- How to join this with spending for one household. The two surveys interview different people.

## How this breaks

- Items stop adding up to the Fed's totals: `tests/testthat/test-wealth.R`.
- Copies of one family fall on both sides of a split: `tests/testthat/test-wealth.R`.
- Negative net worth is dropped or logged: `tests/testthat/test-wealth.R`.
- Too few matches still give a percentile: `tests/testthat/test-wealth.R`.

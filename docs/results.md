[README](../README.md) · [Methods](methods.md) · [Model](model.md) · [Spending results](results.md) · [BLS check](reproduction-2024.md) · [Net worth](wealth.md)

# Spending results

**In short:** comparing with similar households beats the whole-nation range by 18%. The Bayesian network adds a real but small 0.7% on top of a simple nearest-household comparison.

Error is measured by quantile loss, a proper scoring rule ([Gneiting and Raftery][gneiting]), averaged over total spending and the 12 categories.

## The choice, made before the test

Everything here used only households whose last interview was before 2024.

![Four spending models compared: the continuous network has the lowest error](figures/models.png)

*Cross-validation, against the first version of the nearest-household method.*

- **Joint candidate:** the continuous Bayesian network, a chain of [quantile regression forests][qrf] (60 trees, minimum node 30, 200 draws). It scored 1.35% better than the first baseline. The [distributional forest][drf] reached 1.00%, and the network with binned amounts was 2.7% worse at best. Data: `cv_models.csv`.
- **Baseline:** most similar households, tuned on the same folds (`BASE_DW` in `R/compare.R`).
- **Prices:** match on the local price level, without deflating income or spending. Data: `cv_prices.csv`.
- **Rule:** the network ships only if it beats the baseline on 2024 households by more than twice the standard error.

## The 2024 test, run once (2,525 households)

- **Decision: the network ships.** Main score 0.674 against 0.679, 0.72% better; difference -0.0049, standard error 0.0017 (2.9 standard errors; the rule needed 2).
- **Size of the gain:** small. The simple comparison is nearly as good.
- **Calibration:** the 80% range for total spending held the true value 79.3% of the time; the 50% range, 48.1%.
- **Against the whole-nation distribution:** 18.2% better. Data: `vs_nation.csv`.

## Where the ranges are too narrow

![Share of unseen households inside the 80% range, by group](figures/coverage.png)

*Red: below 76%. Data: `coverage_by_group.csv`; net worth from the [second test](wealth.md).*

For total spending, the 80% range covers only 71.9% of households with incomes under $20,000, and 75.2% in the South. Read percentiles for these groups with extra care.

## Does the network's lead hold up?

These checks were run after the decision.

![The network's lead over nearest households under five choices](figures/sensitivity.png)

*Data: `sensitivity.csv`.*

- **States:** some state codes are withheld and had to be drawn at random. The lead holds with other draws, and with disclosed states only.
- **2025-26 households:** the lead points the same way, but is only 1.9 standard errors.
- **Missing months:** four-interview households have complete 12-month records, so the BLS missing-month factors, which repair calendar-month totals, do not apply to them.
- **Fewer interviews:** using households with two or more interviews moves the total's percentiles by under 1%. Half of those are also full-year households; the review found that households with only two or three interviews differ by up to about 1.9%. Data: `two_interview_check.csv`.

[gneiting]: https://doi.org/10.1198/016214506000001437
[qrf]: https://jmlr.org/papers/v7/meinshausen06a.html
[drf]: https://arxiv.org/abs/2005.14458

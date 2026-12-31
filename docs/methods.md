[README](../README.md) · [Methods](methods.md) · [Model](model.md) · [Spending results](results.md) · [BLS check](reproduction-2024.md) · [Net worth](wealth.md)

# Methods

The equations, algorithms and settings are in [The model in equations](model.md).

**Question.** Among American households like this one, where do income, total spending and each category fall?

## Data and unit

- **Spending and income:** [BLS Consumer Expenditure Interview microdata][pumd], 2021-2025. The Diary is used only to reproduce published tables, because it samples different households.
- **Prices:** [BEA state price parities][rpp]; category price indexes from the BLS public API ([details](../data-raw/SOURCES.md)).
- **Unit:** households with four interviews, so 12 months of spending. Short windows overstate differences between households, because many purchases are infrequent ([Coibion, Gorodnichenko and Koustas][coibion]).
- **Count:** 5,334 households ending before 2024 and 2,552 ending in 2024, before dropping the 1% with no cash rent or in student housing.
- **Weights:** these households are reweighted, by year, to match everyone interviewed on tenure, region, size, age and income. Owners are 72% of them unweighted and 65% after, equal to the full sample.

Net worth uses a different survey; see [Net worth](wealth.md).

## What makes a comparison fair

Each bar shows how much worse the predictions get when fewer traits are matched, compared with matching on all of them. Using the whole nation is worst. For spending, income does most of the work.

![Extra prediction error when matching on fewer traits](figures/traits.png)

*Cross-validation on the training years. Data: `cv_ablate.csv`, `wealth_cv.csv`.*

## Local prices

![Effect of three ways to use local prices](figures/prices.png)

*Data: `cv_prices.csv`.*

- **Used:** match households in similar-cost places. It cut the error by 0.3% overall and 3.1% for housing.
- **Rejected:** dividing income by a price index made predictions worse, for BEA's all-items parity and for one weighted by household type.
- **Caution:** state prices are coarse, so this does not show that city-level costs are unimportant. Price differences between places are especially large for low-income households ([Diamond and Moretti][diamond]).

## Log scales

![Household income on a plain scale and on a log scale](figures/log-income.png)

*Income in 2024 dollars, above $5,000.*

Incomes differ by multiples, so the distance between two households is measured on a log scale. Data: `cv_scale.csv`.

- **Household size:** log beat plain size.
- **Income:** log tied with plain dollars and with the inverse hyperbolic sine, so it was kept as the default.
- **Very low income:** real income under $5,000 is a flagged group, because a log is misleading there.

## The spending model

![Four spending models compared: the continuous network has the lowest error](figures/models.png)

*Cross-validation on the training years, against the first version of the nearest-household method. Data: `cv_models.csv`.*

- **Continuous Bayesian network (used):** a chain of [quantile regression forests][qrf], fitted with [ranger][ranger] in a [fixed order](model.md#the-chain). Each category depends on the traits and on the categories before it. Its arrows describe prediction, not cause.
- **[Distributional random forest][drf]:** close behind. It ignored its survey-weight option in a direct check, so weights were applied to its matches.
- **Network with binned amounts** ([bnlearn][bnlearn]): worse, with ranges that were too narrow.

## Percentiles and margins

- **Percentiles** are simulated from the network, fitted to all 2022-2024 households.
- **Income** is ranked among similar households, without using income to find them.
- **Spending margins** are two standard errors from the [44 replicate weights][se], then doubled. An independent review refitted the trees for four household types and found errors about twice as large (median). The factor is approximate.
- **Not in the margins:** the spread from imputed incomes and drawn states, which the design had promised.
- **Hidden percentiles:** below 100 effective similar households, about 15% of household types. With the housing option, that count includes only households paying about the same for housing. The income rank is also hidden when under 70% of matches are within 15 years of age, or within one earner.

## Switching traits

For income, and for net worth and debt, each trait can be set to "similar" or "all". "All" drops the trait from the matching, and everyone exactly as close as the last match is included, so setting every trait to "all" uses the whole sample. Accuracy was tested only with every trait set to "similar".

## Limits

- State-level prices only.
- Survey underreporting, weak coverage of top incomes, and topcoded values.
- Groceries include household supplies; education includes deposits to education savings accounts; campers and boats are in entertainment.
- Phone prices are separated from other utilities only when converting to and from the user's dollars.
- Loan principal, income taxes and retirement saving are not in the total.
- Results have not been compared with the Personal Finance Data or BiggerPockets tools.

[pumd]: https://www.bls.gov/cex/pumd.htm
[se]: https://www.bls.gov/cex/ce-standarderrors.htm
[rpp]: https://www.bea.gov/data/prices-inflation/regional-price-parities-state-and-metro-area
[coibion]: https://www.nber.org/papers/w23357
[diamond]: https://www.nber.org/papers/w29533
[qrf]: https://jmlr.org/papers/v7/meinshausen06a.html
[ranger]: https://www.jstatsoft.org/article/view/v077i01
[drf]: https://arxiv.org/abs/2005.14458
[bnlearn]: https://www.jstatsoft.org/article/view/v035i03

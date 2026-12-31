[README](../README.md) · [Methods](methods.md) · [Model](model.md) · [Spending results](results.md) · [BLS check](reproduction-2024.md) · [Net worth](wealth.md)

# Net worth and debt: method and results

**Data.** [Survey of Consumer Finances 2025][scf] (Federal Reserve), public file: 4,360 families, five imputed copies each. Items follow the Fed's [definitions][macro]. Amounts are in 2025 dollars and are converted to the user's month with the all-items price index.

![Net worth ranges by age for owners and renters](figures/networth-age.png)

*Owners and renters differ far more than age groups do. That is why home type is always part of the default comparison.*

## Check against the Fed

Median net worth for all families, six age groups, owners and renters is within 0.11 [published standard errors][setab]. The 11 items add up to the Fed's total assets and debts for every record.

![Our median net worth against the Fed's published medians](figures/fed-check.png)

*Data: `wealth_reproduction.csv`.*

## Method

The nearest families of the same home type (rent, own with a mortgage, own without), on log income, age and log family size, widened to 60 effective families. Net worth can be zero or negative, so errors are scored on the inverse hyperbolic sine scale, a known choice for wealth ([Pence][pence]).

**Choice by cross-validation, on 80% of families** (`wealth_cv.csv`), against 100 nearest families:

| Method | Error |
|---|---|
| Whole nation | 46.5% worse |
| Age only | 41.0% worse |
| Income only | 24.7% worse |
| Home type only | 15.5% worse |
| Quantile forest | 0.1% to 0.2% worse |
| **60 nearest families (used)** | **0.5% better** |

The traits chart in [Methods](methods.md) compares with the method used, so its figures are slightly higher.

## Test on the other 20% (872 families)

- **Error:** 33.8% lower than the whole-nation distribution (difference -0.248, standard error 0.007).
- **80% range for net worth:** held the true value 81.3% of the time.
- **Weak spots:** 70.4% for incomes under $40,000, 74.8% for renters, 76.6% for people under 35, 77.7% for people 65 and older. The chart is in [Spending results](results.md#where-the-ranges-are-too-narrow).

If the percentiles are right, each tenth of the scale should hold about 10% of families. The shares run from 8% to 12%, with no lean to either end.

![Share of unseen families given each tenth of the percentile scale](figures/pit.png)

**This test was run twice.** In the first run, total assets had loaded in a wrong number format, so one of the 14 scored items was meaningless. A unit test found it. The data were fixed, cross-validation was repeated and chose the same method, and the test was repeated on the same families. The first run gave 32.7% and the same coverage.

## The comparison group changes the answer

![One family's net worth percentile against four comparison groups: 57, 64, 77 and 32](figures/same-family.png)

*A fictional California renter household of three with $110,000 of income.*

## Margins, hidden percentiles and limits

- **Margins:** two standard errors by the [Fed's formula][codebook]: 6/5 of the variance between imputed copies plus variance over 100 of the 999 replicate weights, choosing the matches again each time.
- **Hidden percentiles:** when under 70% of matches are within 15 years of age, or under 70% are within a factor of two in income.
- **Limits:** no location in the file; no adjustment for house or stock prices since 2025; no traditional pensions or future Social Security. These families are not the households in the spending comparison. This part has had no independent review.

[scf]: https://www.federalreserve.gov/econres/scfindex.htm
[codebook]: https://www.federalreserve.gov/econres/files/codebk2025.txt
[macro]: https://www.federalreserve.gov/econres/files/bulletin.macro.txt
[setab]: https://www.federalreserve.gov/econres/files/2025_tables1_2_stderrs.xlsx
[pence]: https://doi.org/10.2202/1538-0645.1430

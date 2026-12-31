# Net worth and debt: method and results

**Data.** Survey of Consumer Finances 2025 (Federal Reserve), public file: 4,360 families, five imputed copies each. In 2025 dollars; converted to the user's month with the all-items CPI.

**Check against the Fed.** Median net worth for all families, six age groups, owners and renters is within 0.11 published standard errors (`docs/wealth_reproduction.csv`). The 11 items add up to the Fed's total assets and debts for every record.

**Method.** The nearest families of the same home type (rent, own with a mortgage, own without), on log income, age and log family size, widened to 60 effective families.

**Choice by cross-validation, on 80% of families** (`docs/wealth_cv.csv`, loss against 100 nearest families):

- whole nation: 46.5% worse
- age only: 41.0% worse
- income only: 24.7% worse
- home type only: 15.5% worse
- quantile forest: 0.1% to 0.2% worse
- 60 nearest families: 0.5% better, chosen

**Test on the other 20% (872 families).** 33.8% better than the whole-nation distribution (difference -0.248, standard error 0.007). The 80% range for net worth held the true value 81.3% of the time.

- **Weak spots:** 70.4% for incomes under $40,000, 74.8% for renters, 76.6% for people under 35, 77.7% for people 65 and older.

**This test was run twice.** In the first run, total assets had loaded in a wrong number format, so one of the 14 scored items was meaningless. A unit test found it. The data were fixed, cross-validation was repeated and chose the same method, and the test was repeated on the same families. The first run gave 32.7% and the same coverage.

**Margins.** Two standard errors by the Fed's formula: 6/5 of the variance between imputed copies plus variance over 100 of the 999 replicate weights, choosing the matches again each time.

**Hidden percentiles.** Hidden when under 70% of matches are within 15 years of age, or under 70% are within a factor of two in income.

**Limits.** No location in the file; no adjustment for house or stock prices since 2025; no traditional pensions or future Social Security. These families are not the households in the spending comparison.

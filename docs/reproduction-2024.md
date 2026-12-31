[README](../README.md) · [Methods](methods.md) · [Model](model.md) · [Spending results](results.md) · [BLS check](reproduction-2024.md) · [Net worth](wealth.md)

# Reproducing the published 2024 tables

Before any modelling, the published BLS averages were rebuilt from the [microdata][pumd]. If they did not match, nothing after them could be trusted.

![Our 2024 averages against the BLS tables, line by line](figures/bls-check.png)

*Each dot is one of 76 spending lines. Shaded: within 1%.*

**Method:** the BLS sample program: integrated Interview and Diary means with [44 replicate weights][se], against Tables 1101 and 1800. Code: `data-raw/run_reproduction.R`.

- **Total spending:** $78,560 here, $78,535 published (0.03% apart).
- **All households:** 100 of 103 lines within 1%. That count includes income lines, which the chart leaves out.
- **Regions and income quintiles:** totals within 1.4%. Of 927 lines, 11 differ by more than one published standard error; the largest differs by 1.8. BLS says topcoded values preserve means only for the full sample, and some region codes are suppressed.

## The three lines outside 1%

| Line | Gap | In standard errors | Explanation |
|---|---|---|---|
| Medical services | +2.2% | 0.5 | Attributed to topcoding; these items carry topcode flags |
| Cash contributions | -1.1% | 0.1 | Attributed to topcoding; these items carry topcode flags |
| Major appliances | -3.2% ($12) | 0.7 | **Unexplained** |

For major appliances, three causes were checked and ruled out: topcoding flags, the October 2026 revision, and Diary records under other appliance codes. The plan said an open line stops the project. Work continued because the gap is $12 in $78,535, is under one standard error, and sits inside the "everything else" category. This was a judgment by the builder.

## An error this check caught

Items asked of only a quarter of households need a factor of 4. Before that fix, Miscellaneous was 26% low.

The same kind of check for net worth is in [Net worth](wealth.md).

[pumd]: https://www.bls.gov/cex/pumd.htm
[se]: https://www.bls.gov/cex/ce-standarderrors.htm

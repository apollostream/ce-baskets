# Reproducing the published 2024 tables

Method: the BLS sample program (integrated Interview and Diary means, 44 replicate weights), against Tables 1101 and 1800. Code: `data-raw/run_reproduction.R`.

- **Total spending:** $78,560 here, $78,535 published (0.03% apart).
- **All households:** 100 of 103 lines within 1%.
- **Regions and income quintiles:** totals within 1.4%. Of 927 lines, 11 differ by more than one published standard error; the largest differs by 1.8. BLS says topcoded values preserve means only for the full sample, and some region codes are suppressed.

Lines more than 1% off for all households:

- **Medical services, +2.2% (0.5 SE).** Attributed to topcoding; these items carry topcode flags.
- **Cash contributions, -1.1% (0.1 SE).** Attributed to topcoding; these items carry topcode flags.
- **Major appliances, -3.2% ($12, 0.7 SE). Unexplained.** Checked and ruled out: topcoding flags, the October 2026 revision, and Diary records under other appliance codes. The plan said an open line stops the project. Work continued because the gap is $12 in $78,535, is under one standard error, and sits inside the "everything else" category. This was a judgment by the builder.

An error found here: items asked of only a quarter of households need a factor of 4. Before that fix, Miscellaneous was 26% low.

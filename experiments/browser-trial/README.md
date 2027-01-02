# Browser trial (2026-12-31)

Can the app run entirely in a web page? This trial covers the spending model, its margins, and the size of all the data.

| Question | Result |
|---|---|
| Download | 6.9 MB compressed, net worth data included |
| Tree placements against ranger | 5,616,720 checked, 0 different |
| Percentiles against the R app | 4 households, 13 items each: largest gap 2.1 points, consistent with simulation noise |
| Setup after download | 0.5 s; 2.6 s with the processor slowed 6 times |
| One comparison with margins | 0.4 s; 3.3 s slowed 6 times (R: 4 to 11 s) |

Not covered: income and net worth calculations, the housing option, example budgets, the page itself, and real phones.

Leaf membership is not in the download. The browser rebuilds it by dropping every household down every tree. Split points need full precision: at single precision, 42 placements differed.

Run, after a [rebuild](../../README.md#rebuilding-from-the-source-data): `./rs.sh experiments/browser-trial/export.R`, then `node experiments/browser-trial/check.js` and `.venv/bin/python experiments/browser-trial/speed.py` ([setup](../../web/README.md#checks)).

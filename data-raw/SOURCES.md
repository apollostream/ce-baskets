# Data sources

The price files are in git. The survey files are not: download them yourself, and keep the filenames exactly as shown, because the code looks for them by name.

## Prices: `data/prices/` (retrieved 2026-12-30)

- `data/prices/SARPP_STATE_2008_2025.csv`: BEA regional price parities by state, from https://apps.bea.gov/regional/zip/SARPP.zip
- `data/prices/cpi_raw.json`: CPI-U, U.S. city average, not seasonally adjusted, 2020 to November 2026, from the BLS public API (https://api.bls.gov/publicAPI/v1/timeseries/data/). Series IDs are in `CPI_SERIES` in `R/prices.R`.
- October 2025 CPI was never collected and stays missing.
- Check: the 2024 all-items average is 313.689, the figure in the BLS release of October 29, 2026.
- `data/prices/cpi_phone_raw.json`: CPI-U telephone services (CUUR0000SEED), same source.

## Consumer Expenditure Surveys: `data/raw/` (retrieved 2026-12-30)

BLS refuses scripted downloads, so open each address in a browser. The microdata files are also linked from https://www.bls.gov/cex/pumd.htm; the two 2024 tables are in a different part of the site. Leave the zip files zipped.

| File | Contents | Read by the code? | Address |
|---|---|---|---|
| `intrvw21.zip` | Interview survey, 2021, CSV | Yes | https://www.bls.gov/cex/pumd/data/comma/intrvw21.zip |
| `intrvw22.zip` | Interview survey, 2022, CSV | Yes | https://www.bls.gov/cex/pumd/data/csv/intrvw22.zip |
| `intrvw23.zip` | Interview survey, 2023, CSV | Yes | https://www.bls.gov/cex/pumd/data/csv/intrvw23.zip |
| `intrvw24.zip` | Interview survey, 2024, CSV | Yes | https://www.bls.gov/cex/pumd/data/csv/intrvw24.zip |
| `intrvw25.zip` | Interview survey, 2025, CSV | Yes | https://www.bls.gov/cex/pumd/data/csv/intrvw25.zip |
| `diary21.zip` | Diary survey, 2021, CSV | Yes | https://www.bls.gov/cex/pumd/data/comma/diary21.zip |
| `diary22.zip` | Diary survey, 2022, CSV | Yes | https://www.bls.gov/cex/pumd/data/csv/diary22.zip |
| `diary23.zip` | Diary survey, 2023, CSV | Yes | https://www.bls.gov/cex/pumd/data/csv/diary23.zip |
| `diary24.zip` | Diary survey, 2024, CSV | Yes | https://www.bls.gov/cex/pumd/data/csv/diary24.zip |
| `diary25.zip` | Diary survey, 2025, CSV | Yes | https://www.bls.gov/cex/pumd/data/csv/diary25.zip |
| `stubs.zip` | Hierarchical grouping ("stub") files | Yes | https://www.bls.gov/cex/pumd/stubs.zip |
| `cu-income-quintiles-before-taxes-2024.xlsx` | Published 2024 table by income quintile | Yes, for `run_reproduction.R` | https://www.bls.gov/cex/tables/calendar-year/mean-item-share-average-standard-error/cu-income-quintiles-before-taxes-2024.xlsx |
| `cu-region-1-year-average-2024.xlsx` | Published 2024 table by region | Yes, for `run_reproduction.R` | https://www.bls.gov/cex/tables/calendar-year/mean-item-share-average-standard-error/cu-region-1-year-average-2024.xlsx |
| `ce-pumd-interview-diary-dictionary.xlsx` | Variable names and codes | No, reference only | https://www.bls.gov/cex/pumd/ce-pumd-interview-diary-dictionary.xlsx |
| `CE-Integrated-Mean-and-SE-2025-Adjusted.zip` | Integrated means and standard errors, 2025 | No, not used | https://www.bls.gov/cex/pumd/CE-Integrated-Mean-and-SE-2025-Adjusted.zip |

The addresses are the ones recorded by the browser when the files were downloaded, except those of `diary23.zip`, `diary24.zip` and `diary25.zip`, which were confirmed by opening them in a browser on 2027-01-02. Note that the 2021 files are in `comma/`, not `csv/`.

## Survey of Consumer Finances 2025: `data/raw/scf/` (retrieved 2026-12-31)

All are linked from https://www.federalreserve.gov/econres/scfindex.htm. The addresses were checked on 2027-01-02, and the files there had the same sizes as the ones used here. Leave the zip files zipped.

| File | Contents | Read by the code? | Address |
|---|---|---|---|
| `scfp2025excel.zip` | Summary variables, CSV | Yes | https://www.federalreserve.gov/econres/files/scfp2025excel.zip |
| `scf2025s.zip` | Full public data, Stata version | Yes | https://www.federalreserve.gov/econres/files/scf2025s.zip |
| `scf2025rw1s.zip` | Replicate weights, Stata version | Yes | https://www.federalreserve.gov/econres/files/scf2025rw1s.zip |
| `2025_tables1_2_stderrs.xlsx` | Published tables 1 and 2 with standard errors | Yes, for the check in `build_wealth.R` | https://www.federalreserve.gov/econres/files/2025_tables1_2_stderrs.xlsx |
| `codebk2025.txt` | Codebook | No, reference only | https://www.federalreserve.gov/econres/files/codebk2025.txt |
| `bulletin.macro.txt` | Definitions of the summary variables | No, reference only | https://www.federalreserve.gov/econres/files/bulletin.macro.txt |
| `scf2025_tables_public_real_historical.xlsx` | Published historical tables | No, reference only | https://www.federalreserve.gov/econres/files/scf2025_tables_public_real_historical.xlsx |

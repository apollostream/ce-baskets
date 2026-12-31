# Price data sources (retrieved 2026-12-30)

- `data/prices/SARPP_STATE_2008_2025.csv`: BEA regional price parities by state, from https://apps.bea.gov/regional/zip/SARPP.zip
- `data/prices/cpi_raw.json`: CPI-U, U.S. city average, not seasonally adjusted, 2020 to November 2026, from the BLS public API (https://api.bls.gov/publicAPI/v1/timeseries/data/). Series IDs are in `CPI_SERIES` in `R/prices.R`.
- October 2025 CPI was never collected and stays missing.
- Check: the 2024 all-items average is 313.689, the figure in the BLS release of October 29, 2026.
- `data/prices/cpi_phone_raw.json`: CPI-U telephone services (CUUR0000SEED), same source.
- `data/raw/scf/` (not committed): Survey of Consumer Finances 2025 files `scfp2025excel.zip`, `scf2025s.zip`, `scf2025rw1s.zip`, `codebk2025.txt`, `bulletin.macro.txt`, `scf2025_tables_public_real_historical.xlsx`, `2025_tables1_2_stderrs.xlsx`, from https://www.federalreserve.gov/econres/scfindex.htm, retrieved 2026-12-31.

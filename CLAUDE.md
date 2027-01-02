# Notes for Claude Code

This tool compares a U.S. household's income, spending, debts and net worth with similar households. `README.md` explains what it does; `docs/methods.md` and `docs/model.md` explain how.

## What is current

- `R/` and `data-raw/`: **current.** They turn the survey files into the models and hold the reference version of every calculation. New survey data enter here.
- `web/`: **current.** The public page. `web/engine.js` repeats the calculations of `R/answer.R` and `R/wealth.R` in JavaScript. `docs/engine.md` describes its inputs, outputs and data file; update it when they change.
- `app/` and `start.sh`: **retired.** The original R page. Nothing else uses it. Don't add features to it, and don't take its retirement as a reason to remove R code elsewhere.
- `docs/design/`: **history.** Written before the tool was built. Not instructions.

## Rules

- **Don't open `private/`.** It can hold someone's real finances.
- **Don't run `publish_web.sh` unless asked.** It replaces the live page.
- **Work out which kind of change it is:**
  - Looks, wording, controls, or another way to show the same numbers: `web/` only. Leave R alone.
  - A new or changed calculation: both `web/engine.js` and `R/`. Then compare them with `web/tests/reference.R` and `web/tests/check.js`, adding the new number to both files. Without this, nothing independent checks the JavaScript.
  - A new category, trait, model or survey year: R first, then `data-raw/build_web.R`, then the JavaScript, then compare.
  - Never `app/`.
- **Blank means unknown; 0 means none.** Never fill a blank with 0.
- **Entries must not leave the browser.** Keep the content security policy in `web/index.html`, and add no outside scripts, fonts or analytics.
- **Don't script downloads from www.bls.gov.** It refuses them. Ask the user to download the files by hand.
- **The 2024 test was run once, on purpose.** So was the net worth test, apart from one rerun after a loading error. `data-raw/final.R` and `data-raw/wealth_final.R` refuse to run unless `ONE_TIME_TEST=new-sample` is set. Set it only for a new held-out sample that the user has agreed to. Don't set it, call `final_test()` directly, or delete a saved result to get another try.

## Running and testing

- **Page only:** follow the README's quick start. Then `.venv/bin/python web/tests/page.py` tests it. `web/README.md` says how to install Playwright and which Node version the other checks use. No R is needed.
- **R:** `rs.sh` and `run_tests.sh` expect micromamba at `.tools/bin/micromamba` and the environment in `.renv/`. Neither they nor the survey files are in git; see "Rebuilding" in the README.
- **Setup:** `./setup_r.sh` installs the exact versions in `environment.linux-64.lock`. After changing `environment.yml`, test in a new environment and export the lock file again.
- **Rebuild everything:** `./rebuild.sh` checks for the survey files, builds the models and `model.pack`, and runs the R tests. It replaces earlier results, but never runs the one-time tests.
- **R against JavaScript:** the commands are in `web/README.md`. `check.js` needs only `model.pack`; `reference.R`, which makes R's answers again, needs the built data.
- **On GitHub:** `.github/workflows/check.yml` runs the JavaScript and page tests on every push to `main`.

## When new data come out

BLS adds a year of spending data annually. The Federal Reserve repeats its wealth survey every three years. Survey years are written into the code, so a new file is not picked up by itself.

1. **Spending files:** extend the years in `R/load.R`, `R/baskets.R` and `data-raw/build_cache.R`. Check the new dictionary for changed codes.
2. **Reproduce first:** match the newly published BLS tables with `data-raw/run_reproduction.R` before fitting anything.
3. **Test on a new year:** `R/split.R` trains on households ending before 2024 and tests on 2024. Agree with the user which new year to hold out, before looking at its results. The shipped model is then refitted on training and test years together.
4. **Dollars:** spending is matched in 2024 dollars and wealth in 2025 dollars. Search for both years in `R/` and `data-raw/` before changing either.
5. **Prices:** update the files in `data/prices/` (sources in `data-raw/SOURCES.md`). The last month allowed is also set in `web/app.js` (`LAST`), and the last year in `data-raw/build_web.R`.
6. **Wealth files:** names and the base year are in `R/wealth.R` and `data-raw/build_wealth.R`. Match the Fed's published tables first.
7. **Checksums:** build with `./rebuild.sh --new-data`. Once the results are checked, update `data-raw/survey-files.sha256` and `data-raw/model.pack.sha256`, run `web/tests/reference.R` again, put the new `model.pack` in a new release (ask the user first) and its address in `.github/workflows/check.yml`. Also update the file lists in `rebuild.sh` and `data-raw/SOURCES.md`.
8. **Words and numbers:** update the years in `web/index.html`, `web/app.js`, the README and `docs/`, the opening example (`PUZZLE` in `web/app.js`) and the charts.
9. **The film:** `video/kit/rebuild.sh` downloads the live `model.pack` and checks its checksum. Before publishing new data, save the old file somewhere permanent and point the script to it.

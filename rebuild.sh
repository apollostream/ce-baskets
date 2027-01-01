#!/usr/bin/env bash
# Rebuild the models and the page's data file from the survey files, then run the R tests.
# Replaces the results in data/derived/, web/data/model.pack and docs/wealth_reproduction.csv.
# Never runs the one-time 2024 test or the net worth test, and never touches their saved results.
set -euo pipefail
cd "$(dirname "$0")"

missing=()
for f in .tools/bin/micromamba .renv/bin/Rscript .renv/lib/R/library/drf/DESCRIPTION \
  data/raw/{intrvw,diary}{21,22,23,24,25}.zip data/raw/stubs.zip \
  data/raw/cu-income-quintiles-before-taxes-2024.xlsx data/raw/cu-region-1-year-average-2024.xlsx \
  data/raw/scf/{scfp2025excel,scf2025s,scf2025rw1s}.zip data/raw/scf/2025_tables1_2_stderrs.xlsx
do [ -s "$f" ] || missing+=("$f"); done
if [ ${#missing[@]} -gt 0 ]; then
  echo "Missing (see \"Rebuilding\" in README.md and data-raw/SOURCES.md):" >&2
  printf '  %s\n' "${missing[@]}" >&2; exit 1
fi

mkdir -p data/derived/web_check web/data
for s in run_reproduction build_cache build_baskets build_model build_wealth build_web; do
  echo "== $s"; t=$SECONDS; ./rs.sh "data-raw/$s.R"; echo "   $((SECONDS - t)) s"
done
echo "== tests"; ./run_tests.sh
echo "Done. ./start_web.sh shows the page; web/README.md has the checks of the JavaScript against R."

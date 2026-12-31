#!/usr/bin/env bash
cd "$(dirname "$0")" && MAMBA_ROOT_PREFIX=.tools/mamba .tools/bin/micromamba run -p ./.renv \
  Rscript -e 'testthat::test_dir("tests/testthat", stop_on_failure = TRUE)'

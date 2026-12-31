#!/usr/bin/env bash
# Run an R script (or -e expression) in the project's environment.
cd "$(dirname "$0")" && MAMBA_ROOT_PREFIX=.tools/mamba exec .tools/bin/micromamba run -p ./.renv Rscript "$@"

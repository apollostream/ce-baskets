#!/usr/bin/env bash
# Create the exact R environment this project was tested with, in .tools/ and .renv/. For 64-bit Linux, including WSL.
set -euo pipefail
cd "$(dirname "$0")"
[ "$(uname -sm)" = "Linux x86_64" ] || { echo "This lock file is for 64-bit Linux (x86_64). Elsewhere, start from environment.yml." >&2; exit 1; }
[ ! -e .renv ] || { echo ".renv already exists. Move it away first if you want a new one." >&2; exit 1; }
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
get() { # file, SHA-256, addresses to try in turn
  local f="$t/$1" sum="$2" u; shift 2
  for u in "$@"; do if curl -fsSL -o "$f" "$u" && echo "$sum  $f" | sha256sum -c --quiet; then return; fi; done
  echo "Could not get a file with the expected checksum: $f" >&2; return 1
}
if [ ! -x .tools/bin/micromamba ]; then
  get micromamba.tar.bz2 ac4e93e4e20c41525042e7c789efc6a3a615a954dfed52afebe83ddafe4199ad \
    https://conda.anaconda.org/conda-forge/linux-64/micromamba-2.10.0-1.tar.bz2
  mkdir -p .tools; tar -xjf "$t/micromamba.tar.bz2" -C .tools bin/micromamba
fi
# CRAN moves a version to Archive/ when a newer one appears.
get drf_1.3.1.tar.gz 6b3e9bf28d636fa9be012602883e236723813ec7be19b5e5d64a33251455279d \
  https://cran.r-project.org/src/contrib/drf_1.3.1.tar.gz \
  https://cran.r-project.org/src/contrib/Archive/drf/drf_1.3.1.tar.gz
export MAMBA_ROOT_PREFIX=.tools/mamba
.tools/bin/micromamba create -y -p ./.renv -f environment.linux-64.lock
MAKEFLAGS="-j$(nproc)" .tools/bin/micromamba run -p ./.renv R CMD INSTALL "$t/drf_1.3.1.tar.gz"
echo "Done. Next: download the survey files (data-raw/SOURCES.md), then ./rebuild.sh"

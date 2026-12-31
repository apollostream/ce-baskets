#!/usr/bin/env bash
# Publish web/ (without tests and notes) to the gh-pages branch, as one commit that replaces the last one.
set -euo pipefail
cd "$(dirname "$0")"; test -s web/data/model.pack
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
cp -r web/index.html web/app.css web/app.js web/engine.js web/worker.js web/icon.svg web/fonts web/data LICENSE "$t"; touch "$t/.nojekyll"
export GIT_INDEX_FILE="$t.index"; repo="$PWD"; (cd "$t" && GIT_DIR="$repo/.git" GIT_WORK_TREE="$t" git add -A -f .); tree=$(git write-tree); rm -f "$GIT_INDEX_FILE"; unset GIT_INDEX_FILE
c=$(git commit-tree "$tree" -m "Published page, from $(git rev-parse --short HEAD)")
git push --force origin "$c:refs/heads/gh-pages"; git ls-tree -r --long "$c"

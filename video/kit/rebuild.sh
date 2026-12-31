#!/usr/bin/env bash
# Rebuild the film from a fresh copy of this repository. Needs the "What Remains" repository beside it, prepared for sound:
#   git clone https://github.com/apollostream/what-remains && cd what-remains/video/feature && bash kit/fetch_samples.sh && bash kit/setup.sh sound
#   WR=/path/to/what-remains/video/feature  JOBS=4  bash video/kit/rebuild.sh
# Also needs uv, Node.js, ffmpeg and curl. Downloads: the app's data file, two Census files, and a browser for drawing. Made and tested on Linux.
# The narration is the finished recording (kit/narration); see the README to record it again. Drawing needs roughly 1 GB of memory for each job.
set -euo pipefail
: "${WR:?Set WR to the folder video/feature of the What Remains repository}"; WR="$(cd "$WR" && pwd)"; cd "$(dirname "$0")/.."; export WR JOBS="${JOBS:-4}" PYTHONDONTWRITEBYTECODE=1 OMP_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1
export CE_WEB_PORT="${CE_WEB_PORT:-7790}" FILM_PORT="${FILM_PORT:-7795}"; SOUND="$WR/out/venv/bin/python"; [ -x "$SOUND" ] || { echo "Run kit/setup.sh sound in $WR first" >&2; exit 1; }
say() { echo "$(date +%T) $*"; }; mkdir -p out/geo out/voice/takes ../web/data
say "Python and browser for the picture"; [ -x out/venv/bin/python ] || uv venv -q --python 3.12 out/venv; uv pip install -q --python out/venv/bin/python -r kit/requirements-picture.txt; export PY="$PWD/out/venv/bin/python"; "$PY" -m playwright install chromium-headless-shell > /dev/null
say "downloads"; [ -s ../web/data/model.pack ] || curl -sS -f -L -o ../web/data/model.pack https://apollostream.github.io/ce-baskets/data/model.pack
echo "a67619b81e2dc7f8ccc44bd474234b6c7774f27a4ebe92d85d6b059843d15f0e  ../web/data/model.pack" | sha256sum -c --quiet
[ -s out/geo/CenPop2020_Mean_CO.txt ] || curl -sS -f -o out/geo/CenPop2020_Mean_CO.txt https://www2.census.gov/geo/docs/reference/cenpop2020/county/CenPop2020_Mean_CO.txt
[ -s out/geo/cb_2023_us_state_20m.zip ] || curl -sS -f -o out/geo/cb_2023_us_state_20m.zip https://www2.census.gov/geo/tiger/GENZ2023/shp/cb_2023_us_state_20m.zip
(cd out/geo && sha256sum -c --quiet ../../kit/geo.sha256)
say "narration and clock"; "$SOUND" - <<'E'
import glob, os, shutil, soundfile as sf
for f in glob.glob("kit/narration/*.flac"):
    d = "out/voice/takes/" + os.path.basename(f)[:-5] + ".wav"
    if not os.path.exists(d): x, sr = sf.read(f, dtype="int32"); sf.write(d, x, sr, subtype="PCM_24"); shutil.copy(f[:-5] + ".wav.json", d + ".json")
E
"$SOUND" src/timing.py | tail -1
mkdir -p out/page && git -C .. archive bb2e645 web | tar -x -C out/page && mkdir -p out/page/web/data && cp ../web/data/model.pack out/page/web/data/      # the page as it was when it was filmed
python3 -m http.server "$CE_WEB_PORT" --bind 127.0.0.1 --directory out/page/web > /dev/null 2>&1 & A=$!; python3 -m http.server "$FILM_PORT" --bind 127.0.0.1 --directory .. > /dev/null 2>&1 & B=$!; trap 'kill $A $B 2>/dev/null' EXIT; sleep 1
kill -0 $A && kill -0 $B || { echo "A port is in use: set CE_WEB_PORT and FILM_PORT to free ones" >&2; exit 1; }
say "families, trees, map and pictures of the page"; node src/data.js > /dev/null & X=$!; "$PY" src/geo.py & Y=$!; "$PY" src/footage.py & Z=$!; wait $X; wait $Y; wait $Z
"$PY" render.py moments out/moments.json
say "score (several minutes)"; "$SOUND" src/score.py > out/score.log 2>&1 || { tail out/score.log; exit 1; }
say "mix"; "$SOUND" src/mix.py > out/mix.log 2>&1 || { tail out/mix.log; exit 1; }
say "every frame"; ./build.sh; say "done: video/out/compared-with-whom.mp4"

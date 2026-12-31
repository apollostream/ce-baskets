# The film: "Compared with whom?"

A film of about three minutes about why a household should be compared with similar households, and about the [browser page](https://apollostream.github.io/ce-baskets/) that does it. Conceived by Michael L. Thompson; written, drawn, scored and voiced by Claude. [Watch it on YouTube](https://youtu.be/SHuCsplsJK8).

## What is real in it

| In the film | Where it comes from |
|---|---|
| 4,360 lights | One for each family in the Federal Reserve Board's Survey of Consumer Finances, 2025. The survey does not say where its families live: on the map they are placed at random by county population (U.S. Census Bureau, 2020), and in the neighborhood they are invented. On the slope, left to right is each family's rank in net worth, counted with survey weights, and height is net worth on a compressed scale. |
| 32nd, 77th, 57th | The app's own answers for the same family among all families (32, give or take 1), all renters (77, give or take 3) and the 103 most similar families (57, give or take 11) |
| $110,000 and $75,100 | The example family's yearly income before taxes and its total spending, as entered in the app. Income tax is not part of spending, so the difference is not what the family saves |
| 720 trees | The fitted model: each fork is a split, each tip a leaf. Three are drawn large. They belong to the spending model; the net worth ranks do not use them |
| $75,100 a year: 97th, 44th, 8th | Where the example family's total spending falls among households like three: a 25-year-old who rents alone in Ohio on $40,000 (97, give or take 4), the family itself (44, give or take 10), and a family of four in California with a mortgage on $200,000 (8, give or take 4). The middle 80% of each: $23,415 to $58,256; $54,029 to $123,359; $77,971 to $180,702 |
| The page | Pictures of the real page with the example family entered |

The family is fictional. The voice is synthetic.

## Build it

Everything the film needs is in this repository, in [What Remains](https://github.com/apollostream/what-remains) (whose [`video/feature`](https://github.com/apollostream/what-remains/tree/main/video/feature) folder has the orchestra sampler), or downloaded by the scripts and checked. You need Linux, [uv](https://docs.astral.sh/uv/), Node.js, ffmpeg, git and curl, and about 6 GB of disk.

```bash
git clone https://github.com/apollostream/what-remains
git clone https://github.com/apollostream/ce-baskets
(cd what-remains/video/feature && bash kit/fetch_samples.sh && bash kit/setup.sh sound)     # instrument recordings, 2.2 GB, and Python
WR=what-remains/video/feature bash ce-baskets/video/kit/rebuild.sh                          # -> ce-baskets/video/out/compared-with-whom.mp4
```

The narration in [`kit/narration/`](kit/narration/) is the finished recording. On December 31, 2026 these commands were run on fresh copies of both repositories, on the computer that made the film, and the result was the published film, byte for byte. It took about 15 minutes after the downloads. Another computer, with other versions of ffmpeg or the graphics library, may give a file that differs in small ways.

[`kit/rebuild.sh`](kit/rebuild.sh) runs these steps, which can also be run one at a time to change something. `PY` is `video/out/venv/bin/python`; `WR` is an absolute path to What Remains' `video/feature`.

```bash
node video/src/data.js                                  # survey families and trees, from web/data/model.pack
$PY video/src/footage.py                                # pictures of the page (serve it first with ./start_web.sh)
$PY video/src/geo.py                                    # the map
$WR/out/venv/bin/python video/src/timing.py             # the clock and the captions; the takes are never slowed or stretched
python3 -m http.server 7795 --bind 127.0.0.1 &
$PY video/render.py moments video/out/moments.json      # cue times, from the picture
$WR/out/venv/bin/python video/src/score.py              # the music
$WR/out/venv/bin/python video/src/mix.py
PY=$PY video/build.sh                                   # every frame, then the film
```

To change the words, edit `src/narration.json`, run `bash kit/setup.sh voice` in What Remains, delete that line's files from `kit/narration/` and `out/voice/takes/`, then record it. The number is a seed: another number gives another reading. The first run downloads the voice and speech recognition models.

```bash
$WR/out/venv_tts/bin/python video/src/record.py 7 --only n12
```

`src/film.js` draws the picture: `frame(t)` gives the same image for the same second every time. `$PY video/src/sheet.py NAME n06+2 n10:end` draws stills by narration line.

## Credits

- Data: Board of Governors of the Federal Reserve System, Survey of Consumer Finances; U.S. Bureau of Labor Statistics, Consumer Expenditure Surveys and Consumer Price Index; U.S. Bureau of Economic Analysis, regional price parities; U.S. Census Bureau, 2020 centers of population and cartographic boundaries. None of these agencies has reviewed or endorsed the film.
- Piano: Salamander Grand Piano V3 by Alexander Holm, [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/), adapted.
- Other instruments: VSCO 2 Community Edition and Versilian Community Sample Library, Versilian Studios (CC0); University of Iowa Musical Instrument Samples, Lawrence Fritts.
- Voice: [Chatterbox](https://github.com/resemble-ai/chatterbox), Resemble AI (MIT License), with the synthetic narrator of [What Remains](https://github.com/apollostream/what-remains) as its reference (that narrator was made with [Kokoro](https://huggingface.co/hexgrad/Kokoro-82M), Apache License 2.0).
- Type: Public Sans (SIL Open Font License).

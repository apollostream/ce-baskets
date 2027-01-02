# The page

A plain web page that repeats the calculations in `R/`, which remain the reference. All calculations run in the visitor's browser. Published at https://apollostream.github.io/ce-baskets/

```bash
./rs.sh data-raw/build_web.R      # pack the models and survey data into web/data/model.pack (7.1 MB, not in git)
./start_web.sh                    # then open http://127.0.0.1:7790
./publish_web.sh                  # replace the published copy
```

| File | Contents |
|---|---|
| `engine.js` | The calculations, the same method as `R/answer.R` and `R/wealth.R`. [How to use it in another app](../docs/engine.md) |
| `worker.js` | Runs them away from the page: answers first, margins after |
| `app.js`, `index.html`, `app.css` | Form, results, saving |
| `fonts/` | Public Sans, under the SIL Open Font License |

## Changing the page

| Change | Where |
|---|---|
| Looks, wording, buttons, or another way to show the same numbers | `web/` only |
| A new or changed calculation from data the page already has | `engine.js` and the matching code in `R/`, then compare the two (see [Checks](#checks)) |
| A new spending category, trait, model or survey year | R first: refit, run `data-raw/build_web.R` to rebuild `model.pack`, then update the JavaScript and compare |

The page would run without the matching R code, but then nothing independent would check its numbers. The old R page in `app/` never needs updating.

## Privacy

- The content security policy in `index.html` blocks connections to any other site. The worker is started from a blob so that the same policy covers it.
- The survey data downloads when the form is first used. After that the page makes no requests.
- Entries are saved only if the visitor ticks the box, in that browser's local storage. Pages on the same host name share that storage.

## Checks

`check.js` and `inputs.js` need [Node](https://nodejs.org/); version 24 is the one tested. `page.py` needs Python 3, Playwright and the copy of Chromium that Playwright downloads. To install Playwright in `.venv/` and get its browser, once:

```bash
python3 -m venv .venv
.venv/bin/pip install playwright==1.66.1
.venv/bin/playwright install chromium     # if the browser then lacks system libraries: sudo .venv/bin/playwright install-deps chromium
```

Then, from the top folder of the repository:

```bash
./rs.sh web/tests/reference.R     # answers from R; about 5 minutes, using 5 processor cores
node web/tests/check.js           # compare; or one part: exact, spending, housing
node web/tests/inputs.js          # the engine refuses bad entries; needs only model.pack
.venv/bin/python web/tests/page.py   # behaviour in Chromium
```

R's answers are in `web/tests/reference/`, so `check.js` needs only `model.pack`. Run `reference.R` again after any change to the R calculations, the models or the data, and commit what it writes. It also makes the file for the check of the trees, which is too large for git; without it that one check is skipped.

GitHub runs `inputs.js`, `check.js` and `page.py` on every push to `main` and every pull request ([`check.yml`](../.github/workflows/check.yml)), with the data file from the release it names. It does not run the R tests, which need the survey files.

Results on 2026-12-31:

| Compared with the R app | Result |
|---|---|
| Tree leaves | 5,616,720 placements, none different |
| Income and net worth, 60 random households | Same to rounding, margins included |
| Spending percentiles, 60 random households (706 values) | Typical gap 0.89 of the expected simulation noise; largest 2.2 points |
| Housing option, 10 households (226 values) | Typical gap 0.94 of the expected noise; largest 5.1 points |
| Spending margins | 100% of the R app's on average; 98% with the housing option |

With the processor slowed 6 times to imitate a slow phone: 3.5 s to unpack and set up, 0.6 s to the first answers, 5.5 s more for the margins.

Not tested: real phones, Safari and Firefox.

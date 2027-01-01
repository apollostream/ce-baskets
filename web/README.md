# The page

A plain web page that repeats the calculations in `R/`, which remain the reference. All calculations run in the visitor's browser. Published at https://apollostream.github.io/ce-baskets/

```bash
./rs.sh data-raw/build_web.R      # pack the models and survey data into web/data/model.pack (7.1 MB, not in git)
./start_web.sh                    # then open http://127.0.0.1:7790
./publish_web.sh                  # replace the published copy
```

| File | Contents |
|---|---|
| `engine.js` | The calculations, the same method as `R/answer.R` and `R/wealth.R` |
| `worker.js` | Runs them away from the page: answers first, margins after |
| `app.js`, `index.html`, `app.css` | Form, results, saving |
| `fonts/` | Public Sans, under the SIL Open Font License |

## Privacy

- The content security policy in `index.html` blocks connections to any other site. The worker is started from a blob so that the same policy covers it.
- The survey data downloads when the form is first used. After that the page makes no requests.
- Entries are saved only if the visitor ticks the box, in that browser's local storage. Pages on the same host name share that storage.

## Checks

```bash
./rs.sh web/tests/reference.R     # answers from the R app, about 3 minutes
node web/tests/check.js           # compare; or one part: exact, spending, housing
python web/tests/page.py          # behaviour in Chromium (needs playwright)
```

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

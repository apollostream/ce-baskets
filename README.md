# Compare my household

**Where do our income, spending, debts and net worth fall among American households like ours?**

National averages can't answer that. They mix renters with owners, retirees with young families, and $20,000 incomes with $500,000 incomes. This tool compares one household with similar ones, using federal survey microdata. It runs on your own device, and nothing you type leaves it.

**For households living in the United States, in U.S. dollars.** The comparison data are American surveys, so the results don't apply elsewhere.

**[Open the page](https://apollostream.github.io/ce-baskets/)** in any recent browser. There is nothing to install.

**[Watch the film](https://youtu.be/SHuCsplsJK8)** (3 minutes): why the answer depends on whom you compare with.

[![The film "Compared with whom?": one lit house among many at night](docs/figures/film.jpg)](https://youtu.be/SHuCsplsJK8)

![The comparison page: entries on the left; income percentile and spending ranges on the right](docs/figures/page-spending.png)

*A fictional household: a California family of three who rent, with $110,000 of income.*

**Contents:** [Quick start](#quick-start) · [Using the page](#using-the-page) · [Reading the results](#reading-the-results) · [Why "similar" matters](#why-similar-matters) · [How it works](#how-it-works) · [How accurate it is](#how-accurate-it-is) · [Limits](#limits) · [Rebuilding](#rebuilding-from-the-source-data) · [License](#license) · [Sources](#sources)

## Quick start

Open the [page](https://apollostream.github.io/ce-baskets/). There is nothing to install, and all calculations run in your browser.

To run it from your own copy of this repository, download the data file (7 MB) once, then start the page. You need Python 3.

```bash
curl --create-dirs -o web/data/model.pack https://apollostream.github.io/ce-baskets/data/model.pack
./start_web.sh      # then open http://127.0.0.1:7790
```

## Using the page

1. **Describe the household:** income before taxes, state, home type, people, age and earners.
2. **Enter what you spent,** by year or by month. Leave blank anything you don't know. Blank means unknown; 0 means none.
3. **Open "What you own and owe"** if you want net worth and debts. These are today's balances.
4. **Press Compare.**

Some entries are easy to get wrong:

| Entry | What to include |
|---|---|
| Housing payment | Rent; or mortgage interest, property tax, insurance and repairs. **Not mortgage principal.** |
| Vehicle purchases | Price less trade-in, for the whole 12 months, even in monthly mode. **Not loan payments.** |
| Credit card balances | Only what you carry over after the last payment. |
| Other property | Second homes at full value. Land, rentals and businesses after subtracting what is owed on them. |

Income taxes, loan principal and retirement saving are not part of total spending.

Other controls:

- **Similar / All** switches, for income and for net worth: match on a trait, or ignore it.
- **Dollars / Percent of total spending.**
- **Use lower, middle or higher:** fills the form with an example budget as a starting point. Example amounts show as hollow dots, and percentiles that use them carry an asterisk.
- **Save my entries in this browser:** off unless you tick it. Entries stay in that browser, unencrypted, until you press **Delete saved entries**, so don't save them on a shared computer.

## Reading the results

- **62 (±11)** means that about 62% of similar households spend less than you. The true figure is probably between 51 and 73.
- **none, like 79%** means that you spent nothing, and so did 79% of similar households.
- **In the charts,** the bar is the middle half of households, the thin line runs from the 10th to the 90th percentile, the tick is the middle household, and the dot is you.
- **No percentile** means that too few similar households were found to give an honest answer.

A percentile says what similar households do. It does not say what is affordable or wise.

![The net worth and debt section, with ranges for each kind of asset and debt](docs/figures/page-wealth.png)

## Why "similar" matters

**One national range fits few households.** The middle household spends about $60,000 a year. For three kinds of household, the middle runs from $35,000 to $91,000.

![Yearly spending ranges for all households and for three example households](docs/figures/why-similar.png)

*Yearly spending in dollars of the 12 months ending November 2026. Bar: the middle half. Line: 10th to 90th percentile.*

**The comparison group changes the answer.** The family in the screenshots has a net worth of $69,800. That is above the middle for similar families, but well below the middle for the country, where most families own a home.

![One family's net worth percentile against four comparison groups: 57, 64, 77 and 32](docs/figures/same-family.png)

**Net worth differs most between owners and renters.** The middle owner family is far ahead of the middle renter family at every age.

![Net worth ranges by age for owners and renters](docs/figures/networth-age.png)

**Some traits matter more than others.** For spending, income alone does most of the work. For net worth, home type matters most, and age alone says little.

![Extra prediction error when matching on fewer traits](docs/figures/traits.png)

*From cross-validation with the nearest-household method.*

## How it works

This is the outline. [The model in equations](docs/model.md) has the mathematics, the algorithms, every setting and the source of each method.

```mermaid
flowchart LR
  A["BLS Consumer Expenditure<br/>microdata, 2021-2025"] --> B["12 months of spending<br/>for each household"]
  P["BEA state prices<br/>and BLS price indexes"] --> B
  B --> C["Spending model:<br/>chain of quantile forests"]
  F["Federal Reserve Survey of<br/>Consumer Finances, 2025"] --> D["Nearest families"]
  C --> E["Your page:<br/>percentiles, ranges,<br/>example budgets"]
  B --> G["Nearest households"] -->|income| E
  D -->|net worth and debts| E
```

**Spending** comes from the [BLS Consumer Expenditure Surveys][pumd]. The model uses households interviewed four times, which gives a full 12 months. Short windows overstate the differences between households, because many purchases are infrequent ([Coibion, Gorodnichenko and Koustas][coibion]).

**Net worth and debts** come from the [2025 Survey of Consumer Finances][scf], because many households in the spending survey give no usable balances. The two surveys interview different people.

**The spending model** is a continuous Bayesian network: a chain of [quantile regression forests][qrf], fitted with [ranger][ranger]. It simulates whole budgets, so the categories in each example budget add up. It narrowly beat the other methods, including a [distributional random forest][drf] and a [network with binned amounts][bnlearn].

![Four spending models compared: the continuous network has the lowest error](docs/figures/models.png)

**Local prices** use the Bureau of Economic Analysis's [regional price parities][rpp], which apply the idea of purchasing power parity to states. Matching households in similar-cost places worked best, and it helped housing most. Dividing income by local prices made the predictions worse.

![Effect of three ways to use local prices](docs/figures/prices.png)

Price differences between places are larger for low-income households ([Diamond and Moretti][diamond]), and for groceries, too, the cheap places differ by income ([Handbury][handbury]). One index per state is therefore only an approximation.

**Log scales** are used for income and household size, so that $40,000 against $80,000 counts the same as $100,000 against $200,000. Net worth can be negative, so it uses the inverse hyperbolic sine, a known choice for wealth ([Pence][pence]).

![Household income on a plain scale and on a log scale](docs/figures/log-income.png)

*Income in 2024 dollars. Incomes under $5,000 are left out of this chart; the tool handles them as a separate group.*

## How accurate it is

**It reproduces the published tables first.** Total 2024 spending came to $78,560, against $78,535 from BLS. In the chart, 73 of 76 spending lines are within 1%. Two of the exceptions are attributed to BLS's masking of extreme values. The third, major appliances, is $12 low and unexplained.

![Our 2024 averages against the BLS tables, line by line](docs/figures/bls-check.png)

**Median net worth matches the Fed** for all nine groups checked.

![Our median net worth against the Fed's published medians](docs/figures/fed-check.png)

**Then it was tested on households it had not seen:**

| | Spending | Net worth and debts |
|---|---|---|
| Unseen households | 2,525 | 872 |
| Error against the whole-nation range | 18% lower | 34% lower |
| Error against the best simpler method | 0.7% lower | the simple method was used |
| 80% range held the true value | 79% (total spending) | 81% (net worth) |

The net worth test was run twice. A loading error had spoiled one of 14 scored items in the first run; the method did not change.

**Accuracy is uneven.** The ranges are too narrow for the groups in red.

![Share of unseen households inside the 80% range, by group](docs/figures/coverage.png)

Error is measured by quantile loss, a proper scoring rule ([Gneiting and Raftery][gneiting]). Margins use the replicate weights that [BLS][se] and the [Federal Reserve][codebook] supply. Spending margins are then doubled, because an independent review found them too small.

## Limits

- **United States only:** the households, the dollar amounts, the state prices and the pattern of spending (on health care, for example) are all American. For a household in another country, or an American household living abroad, the percentiles mean nothing. Covering another country would take that country's own survey data and newly fitted models.
- **Location:** spending uses state prices, so San Francisco and Fresno look the same. The net worth file has no location at all.
- **Margins are wide,** often ±10 points or more.
- **Rare households** get no percentile: about 15% for spending and 8% for net worth.
- **Survey answers miss some spending.** If you track every dollar, you may look like a higher spender than you are.
- **Net worth** leaves out traditional pensions and future Social Security, and is adjusted for general inflation but not for house or stock prices since 2025.
- **Only the "Similar" settings were tested.** The accuracy figures do not cover comparisons with a trait set to "All".
- **Review:** the spending part had an independent review. The net worth part has not.

## Rebuilding from the source data

1. Run `./setup_r.sh`. It installs R and its packages inside the project, at the exact versions in `environment.linux-64.lock`, for 64-bit Linux, including WSL. On other systems, start from `environment.yml`; the scripts expect micromamba at `.tools/bin/micromamba`. Allow about 3 GB of disk space.
2. Download the BLS files listed in [`data-raw/SOURCES.md`](data-raw/SOURCES.md#consumer-expenditure-surveys-dataraw-retrieved-2026-12-30) into `data/raw/`, by hand, because BLS refuses scripted downloads. The list gives each filename and address: the Interview and Diary files for 2021 to 2025 and the grouping ("stub") files from [Public Use Microdata][pumd], and two published 2024 tables.
3. Download the Federal Reserve files listed in [the same place](data-raw/SOURCES.md#survey-of-consumer-finances-2025-datarawscf-retrieved-2026-12-31) into `data/raw/scf/`.
4. Run `./rebuild.sh`. It checks the files against the checksums in `data-raw/survey-files.sha256`, builds the models, packs them for the browser page as `web/data/model.pack`, and runs the R tests. It says at the end whether `model.pack` is identical to the published one. It replaces earlier results in `data/derived/`. It takes about 2 minutes on a 6-core computer. These messages are normal:
   - in `build_wealth`, "NAs introduced by coercion": the Fed's table has text in some cells;
   - in the tests, two warnings about "levels that are not observed in the data", and one skipped test that needs the "holdout list" from a one-time test.
5. Compare the JavaScript with R, using the commands in [`web/README.md`](web/README.md#checks).

To redraw the charts, run `./rs.sh data-raw/figures.R`. Three of them need saved results from tests that were run once, on purpose, and are not in git; without those results the script leaves the three charts as they are. The rebuild does not run those tests, and you shouldn't either: `data-raw/final.R` and `data-raw/wealth_final.R` score the finished method on households set aside for a single use. They refuse to run twice only where the first result is saved, so nothing stops them in a fresh copy.

If you use Claude Code, [`CLAUDE.md`](CLAUDE.md) gives it the project's rules and the steps for adding a new year of data. Try asking it to explain how a percentile is calculated.

| Folder | Contents |
|---|---|
| `R/` | Loading, prices, models, scoring and answers: the source of every number on the page |
| `web/` | [The page](web/README.md), with [what to edit for each kind of change](web/README.md#changing-the-page); [published here](https://apollostream.github.io/ce-baskets/) |
| `data-raw/` | Build, test and chart scripts |
| `docs/` | [Methods](docs/methods.md), [model in equations](docs/model.md), [spending results](docs/results.md), [BLS check](docs/reproduction-2024.md), [net worth](docs/wealth.md), [using the engine in another app](docs/engine.md), and result tables; also the original designs for [spending](docs/design/spending.md) and [net worth](docs/design/net-worth.md) |
| `app/` | The original R page, no longer updated. The R code in the other folders is still in use. |

## License

MIT. See [LICENSE](LICENSE). The price files in `data/prices/` come from the Bureau of Economic Analysis and the Bureau of Labor Statistics.

## Sources

Links were checked on 2026-12-31. Those marked † could not be opened by the link checker because the sites refuse automated requests. The BLS pages were found through search; the two papers were confirmed by title in the DOI registry.

**Data**

- U.S. Bureau of Labor Statistics. [Consumer Expenditure Surveys, Public Use Microdata][pumd] † and its [Getting Started Guide][guide] †.
- U.S. Bureau of Labor Statistics. [Standard Errors in the Consumer Expenditure Surveys][se] †.
- U.S. Bureau of Labor Statistics. Consumer Price Index, by category. The all-items series is also on [FRED][cpi].
- U.S. Bureau of Economic Analysis. [Regional Price Parities by State and Metro Area][rpp].
- Board of Governors of the Federal Reserve System. [Survey of Consumer Finances, 2025][scf]; [codebook][codebook]; [definitions of the summary variables][macro]; [Changes in U.S. Family Finances from 2022 to 2025][scfreport].

**Research**

These are the main papers. [The model page](docs/model.md#10-sources-for-the-methods) lists a source for each method.

- Coibion, Gorodnichenko and Koustas. [Consumption Inequality and the Frequency of Purchases][coibion]. NBER.
- Diamond and Moretti. [Where is Standard of Living the Highest? Local Prices and the Geography of Consumption][diamond]. NBER.
- Handbury. [Are Poor Cities Cheap for Everyone? Non-Homotheticity and the Cost of Living Across U.S. Cities][handbury]. NBER.
- Pence (2006). [The Role of Wealth Transformations][pence]. *Contributions in Economic Analysis & Policy*. †
- Gneiting and Raftery (2007). [Strictly Proper Scoring Rules, Prediction, and Estimation][gneiting]. *Journal of the American Statistical Association*. †
- Meinshausen (2006). [Quantile Regression Forests][qrf]. *Journal of Machine Learning Research*.

**Software**

- [ranger][ranger], a fast random forest (Wright and Ziegler, 2017); [drf][drf], distributional random forests; [bnlearn][bnlearn], Bayesian networks.

**Similar tools**

- [Personal Finance Data][pfd]: spending percentiles by age, family size and income, without a location adjustment.
- [BiggerPockets Money][bp]: budgets against averages adjusted for metro prices.

Results here have not been compared with either tool.

[pumd]: https://www.bls.gov/cex/pumd.htm
[guide]: https://www.bls.gov/cex/pumd-getting-started-guide.htm
[se]: https://www.bls.gov/cex/ce-standarderrors.htm
[cpi]: https://fred.stlouisfed.org/series/CPIAUCNS
[rpp]: https://www.bea.gov/data/prices-inflation/regional-price-parities-state-and-metro-area
[scf]: https://www.federalreserve.gov/econres/scfindex.htm
[codebook]: https://www.federalreserve.gov/econres/files/codebk2025.txt
[macro]: https://www.federalreserve.gov/econres/files/bulletin.macro.txt
[scfreport]: https://www.federalreserve.gov/econres/files/2025_scf_changes.pdf
[coibion]: https://www.nber.org/papers/w23357
[diamond]: https://www.nber.org/papers/w29533
[handbury]: https://www.nber.org/papers/w26574
[pence]: https://doi.org/10.2202/1538-0645.1430
[gneiting]: https://doi.org/10.1198/016214506000001437
[qrf]: https://jmlr.org/papers/v7/meinshausen06a.html
[ranger]: https://www.jstatsoft.org/article/view/v077i01
[drf]: https://arxiv.org/abs/2005.14458
[bnlearn]: https://www.bnlearn.com/
[pfd]: https://personalfinancedata.com/compare-your-expenses-to-the-national-average-by-age/
[bp]: https://biggerpocketsmoney.com/budget/

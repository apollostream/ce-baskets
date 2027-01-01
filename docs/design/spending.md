# Household spending comparison: design

*Written before the tool was built and kept as a record. The [README](../../README.md) and the [methods page](../methods.md) describe the current version.*

Status: the ten-step plan was approved on 2026-12-30, with log scales requested where they fit. Items marked **[call]** are choices made while writing this document.

## Intent

Published averages do not let a household judge its own budget. They pool different price levels, incomes, tenures and household types. This project answers: "Among American households like this one, after allowing for local prices, where do our income, total spending and each category fall?"

**Goals:** conditional percentiles for income, total and each category; typical whole baskets; an honest error and match count for every answer.

**Non-goals:** national totals; estimates for a state, county or most metros; advice on what is affordable.

**Failure even if it runs:** a precise percentile with too few comparable households behind it, or a joint model shipped because it is elegant when a simple comparison is as accurate.

## Prior work and what is reused

Scope: about a dozen web searches and the pages below on 2026-12-30. A gap here means "not found in that search".

- **Existing consumer tools.** [Personal Finance Data](https://personalfinancedata.com/compare-your-expenses-to-the-national-average-by-age/) gives true percentiles from 2021 microdata by age, family size and income, with no location adjustment. [BiggerPockets Money](https://biggerpocketsmoney.com/budget/) uses 2025 published means with metro rents and BEA price parities, but compares with an average. [PlainHousehold](https://plainhousehold.com/tools/household-budget-percentile/) returns the nearest national income quintile. None of the pages states a tenure split or a margin of error. This project combines those pieces; the first two also serve as cross-checks.
- **CE processing: reuse [cepumd](https://cran.r-project.org/web/packages/cepumd/refman/cepumd.html)** (R, GPL) for category groupings, integrated means and replicate-weight errors. Its manual says public-file estimates will usually not match published ones exactly. Its support for 2025 is unconfirmed; BLS publishes its own 2025 sample program.
- **Joint conditional distribution: reuse [drf](https://cran.r-project.org/web/packages/drf/refman/drf.html)** (R, GPL-3; [paper](https://arxiv.org/abs/2005.14458)). It takes several outcomes at once and returns weights on real survey households, so whole baskets, totals and percentiles agree with each other. Its survey-weight option is marked experimental and must be tested. The Python version is a 0.1 test release and is not used.
- **Discrete networks: reuse [bnlearn](https://www.bnlearn.com/documentation/man/bn.fit.html).** Its fitting function documents no observation weights, so survey weights enter by weighted resampling.
- **Not used:** [microimpute](https://github.com/PolicyEngine/microimpute), archived in November 2026 with an open report of miscalibrated quantiles. Tabular foundation models lead a [2026 benchmark](https://arxiv.org/abs/2603.26611), but it covers one outcome at a time and reports weaker calibration at larger samples; a later option.
- **Annual unit.** [Coibion, Gorodnichenko and Koustas](https://www.nber.org/digest/aug17/consumption-inequality-and-frequency-purchases) show that short windows overstate differences between households because purchases are infrequent.
- **Local prices.** [Diamond and Moretti](https://www.nber.org/papers/w29533) find that price differences between places are much larger for low-income households. One state index for everyone is therefore an approximation, and the page says so.
- **Purchasing power parity (PPP).** BEA's regional price parities apply the PPP idea inside the United States. International PPPs are not relevant to a comparison between American households. A single all-items parity uses average budget weights, and research finds this misleads by income: [Handbury](https://www.nber.org/papers/w26574) for groceries across cities, Diamond and Moretti for all consumption. BLS researchers have also built [household-specific price indexes](https://www.bls.gov/cex/research_papers/pdf/cage-constructing-household-specific-consumer-price-indexes.pdf) from CE data, for change over time.
- **Log scale.** The Engel-curve literature commonly models budgets as a line or a quadratic in log spending ([survey chapter](https://www.homepages.ucl.ac.uk/~uctp39a/Frsich.pdf)), which supports a curve in log income.

## Approaches

- Most similar survey households, weighted quantiles. Simple; weak for rare household types. **Baseline.**
- Distributional random forest. In effect it learns which households count as similar. **Leading joint model, replacing the hand-built one.**
- Continuous Bayesian network, built as a chain of existing quantile-forest models, one per category. It can use any known entries. **Rival.**
- Discretized Bayesian network with bnlearn. Easiest to inspect; loses detail in bins and tails. **Rival.**
- Copula over separate models: dropped, because the forest already gives joint behavior.

## What each percentile means

- **Income:** compared with households of similar size, children, age, tenure, earners and area. Income is never an input to its own percentile.
- **Total and each category:** compared with households similar on those traits and on real income.
- **Given my other spending** (for example, dining out given my rent): a separate, labelled option, because it is a different question and uses up matches quickly.

## Data

- CE public-use microdata, CSV, Interview and Diary, 2021-2025, plus the BLS dictionary and the hierarchical grouping ("stub") files. BLS refuses scripted downloads, so the user places these in `data/raw/`.
- BEA state regional price parities through 2025 (all items, goods, housing, utilities, other services); direct download works. CPI-U for moving all dollars to 2024.
- Variable names and codes are read from the dictionary for each year, never assumed.
- Files are read as data only and never changed. Raw files and private household entries are not committed.

## Unit and variables

- **Unit:** an Interview household with four interviews, giving 12 months of spending. It is dated by its last interview.
- **Drop-out:** reweight four-interview households to match the full sample on age, tenure, size, region and income group. Sensitivity run: households with two or more interviews, annualized.
- **Categories [call]:** food at home; food away; housing payment (rent, or mortgage interest, property tax, insurance and upkeep); utilities; vehicle purchases; other transportation; healthcare; entertainment; clothing and personal care; education and childcare; cash contributions; all other.
- **Kept apart [call]:** pension and Social Security contributions are shown separately and are not in the comparison total. Loan principal is not CE spending, for homes or vehicles. The page asks for vehicle price less trade-in and for finance charges, not car payments. The total is shown with and without vehicle purchases, because one purchase can dominate a year.
- **Traits:** income before taxes, household size, number of children, age of reference person, tenure (renter, owner with mortgage, owner without), number of earners, division, urban status, state when present.

## Log scales

- **Income:** natural log of real income. Its effect on spending is a smooth curve in log income, not a straight line.
- **Zero, negative and very low income [call]:** log is undefined or misleading there. Real income under $5,000 goes to its own indicator group. No small constant is added to force a log.
- **Spending amounts:** log of the amount, given that it is above zero. Zero is modeled separately as a yes/no event. A category whose annual net is negative (refunds) counts as zero, and the number of such cases is reported.
- **Total spending:** always the sum of category dollars, then logged for display and scoring. It is never modeled apart from its parts.
- **Prices and inflation:** dividing by an index is a subtraction on the log scale, so these adjustments are exact shifts.
- **Household size:** log. **Similarity distance:** uses log real income and log size, so $40,000 against $80,000 counts the same as $100,000 against $200,000.
- **Not logged:** age, counts of children and earners, indicators, and everything in the BLS reproduction, which must be in plain dollars.
- **Converting back:** percentiles convert exactly with the exponential. Means do not, because exp(mean of logs) is not the mean. Any mean is computed from simulated dollar amounts.
- **Check:** on training data only, compare log, inverse hyperbolic sine and plain dollars for income and amounts. Record the result. Change the default only if log loses beyond sampling error.
- **Display:** charts use log axes with dollar labels.

## Price adjustment

- **Real income uses a parity that fits the household type.** Combine the state's goods, housing, utilities and other-services parities with the budget shares of the household's income group and tenure, as a share-weighted average of logs. Shares come from training data. An owner without a mortgage then gets little weight on local rents. Test it on training data against BEA's all-items parity.
- **Time:** category CPI for each category and all-items CPI for income, to 2024 dollars. The page asks which 12 months the entries cover and converts both ways.
- **Place:** each category uses its matching parity: housing payment uses housing, utilities uses utilities, food at home, clothing and vehicles use goods, the rest use other services or a stated mix.
- **How far prices pass into spending is tested, not assumed.** Base amount = dollars / parity^theta. Theta = 1 means households buy the same quantities everywhere; theta = 0 means they spend the same dollars everywhere. Compare 0, 1 and a value estimated per category on training data.
- **Comparison to a user:** each matched household's categories are repriced to the user's state and year, then summed. The total is never divided by one index.
- The housing parity is built from rents. It fits owners less well, above all those without a mortgage, so tenure is never pooled.
- **State suppressed:** draw the state several times within its division and urban status, in proportion to population minus the weighted count already disclosed. Read the state flag for recoded values. Repeat the main result on disclosed-state households only.

## Models

- **Baseline:** exact match on tenure; then nearest by log real income, log size, age and children; widen until the effective sample is at least 100 **[call]**. Report weighted quantiles and the match count. If 100 needs households with income more than twice or less than half the user's, say the comparison is weak.
- **Distributional forest:** traits in; log amounts and any-spending indicators for all categories out, fitted together. A zero amount gets a documented placeholder used only to grow the trees; every reported number comes from the matched households' actual dollars, zeros included. Entries for some categories are used by reweighting the matched households.
- **Continuous network:** traits, then tenure, then housing payment, then utilities, vehicle purchases, other transportation, food at home, food away, healthcare, then the rest. Each category node has a model for "any spending" and a quantile forest for the log amount, both from maintained packages.
- **Discretized network (bnlearn):** same order, at most three parents per node, weighted-quantile bins, smoothed tables.
- **Queries:** weighted simulation given any subset of entries. Results convert to dollars at the user's local prices.
- **Error:** last-interview weights, with the drop-out adjustment redone for each of the 44 replicates and tuning held fixed. Replicates run on one imputation; the spread between imputed incomes and drawn states is added.

## Checks, in order

1. Reproduce published 2024 means and standard errors, overall, by region and by income quintile. Pass: untopcoded lines within 1%, and every larger gap explained. **Nothing after this starts until it passes.**
2. Simulated-data tests: each model recovers a known answer.
3. Held-out test: fit on households whose last interview is before 2024, test on those ending in 2024. No household can be in both. Tune only inside the training years. The 2024 score is run once.
4. Scores, always against the held-out household's actual dollars: **main score** is quantile (pinball) loss over total and categories, zeros included, each divided by its training-set mean absolute deviation. Also reported: log-scale loss for total and for positive amounts, Brier score for any spending, coverage of 50% and 80% intervals by tenure, income group and region, and energy score for whole baskets.
5. Decision: choose one joint candidate and one theta setting inside the training years. Test that candidate once against the baseline on the paired difference in main score. It ships only if it wins by more than twice the replicate-weight error of that difference. Otherwise the baseline ships and the report says so.
6. 2025 is run after that decision, as a sensitivity check, with the BLS factors for the uncollected months.

## Deliverables

- A page served on this computer only. It takes the household's entries, stores them only in `private/`, and shows income, total and category percentiles with dollar ranges, match count and error, plus three typical baskets.
- A short methods report with the reproduction table, the scale check, the held-out scores, the decision and the limits.

## Language

R throughout **[call]**, because every reused package is in R. The page is a Shiny app bound to 127.0.0.1.

## Left to the builder

Module layout, plotting library, optimizer, page styling, and caching.

## What this document does not settle

- How many households have a usable state code and four interviews. Counted right after loading; if the 2024 test set is under 1,000 households, the test year is widened and the change reported.
- Whether the user's records match CE definitions closely enough. The page shows what each category includes.
- How much Interview underreporting shifts percentiles. The report states the direction and does not invent a correction.

## How this breaks

- A year's file changes a code and is misread silently: `tests/testthat/test-load.R`.
- Refunds, zero income or negative income reach a logarithm: `tests/testthat/test-scales.R`.
- A price index is applied twice or upside down: `tests/testthat/test-prices.R`.
- A household appears in both training and test: `tests/testthat/test-split.R`.
- Too few matches still produce a confident percentile: `tests/testthat/test-baseline.R`.

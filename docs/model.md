[README](../README.md) · [Methods](methods.md) · [Model](model.md) · [Spending results](results.md) · [BLS check](reproduction-2024.md) · [Net worth](wealth.md)

# The model in equations

This page gives the mathematics and the algorithms, step by step, with every setting. [Methods](methods.md) gives the reasons for the choices. [Section 10](#10-sources-for-the-methods) lists the source of every method, and the parts that have none.

**Contents:** [Notation](#notation) · [1. Preparing the data](#1-preparing-the-data) · [2. Spending model](#2-spending-model) · [3. Percentiles](#3-percentiles) · [4. Nearest households](#4-nearest-households) · [5. Margins](#5-margins) · [6. Scoring and testing](#6-scoring-and-testing) · [7. When percentiles are hidden](#7-when-percentiles-are-hidden) · [8. Settings](#8-settings) · [9. What has not been tested](#9-what-has-not-been-tested) · [10. Sources for the methods](#10-sources-for-the-methods)

The app gives three kinds of answer, from three calculations:

| Answer | Calculation | Survey |
|---|---|---|
| Spending: total and 12 categories | Simulated from the spending model (section 2) | Consumer Expenditure Interview |
| Income | Nearest households (section 4) | Consumer Expenditure Interview |
| Net worth, assets and debts | Nearest families (section 4) | Survey of Consumer Finances |

## Notation

| Symbol | Meaning |
|---|---|
| $`i`$ | A surveyed household |
| $`w_i`$ | Its survey weight: roughly, how many U.S. households it stands for |
| $`x`$ | Traits of a household |
| $`y_k`$ | Yearly spending in category $`k = 1, \dots, 12`$ |
| $`\mathbf{1}\{A\}`$ | 1 if $`A`$ is true, otherwise 0 |
| $`\ln`$ | Natural logarithm |

**Weighted quantile.** $`Q_\tau`$ is the smallest value at which the running total of weight reaches the share $`\tau`$ of all weight.

**Effective number of households.** Unequal weights carry less information than equal ones. Kish's formula gives the equivalent number of equally weighted households ([explained here][balance]):

```math
n_{\mathrm{eff}} = \frac{\left(\sum_i w_i\right)^2}{\sum_i w_i^2}
```

## 1. Preparing the data

Code: [`R/baskets.R`](../R/baskets.R), [`R/prices.R`](../R/prices.R), [`R/features.R`](../R/features.R), [`R/answer.R`](../R/answer.R).

### Dollars of different months

Each expense $`e`$, in category $`k`$ and month $`t`$, is moved to 2024 dollars with that category's consumer price index $`P_k`$ ([BLS method][escalation]), then added over the 12 months:

```math
y_{ik} = \sum_{e \in (i,k)} c_e \, \frac{\bar P_{k,2024}}{P_{k,t(e)}}
```

Income uses the all-items index, averaged over the 12 months it covers. A category with a negative yearly total, such as health after refunds, is set to zero.

Your own entries are converted the same way. For your 12 months, the factor for category $`k`$ is

```math
f_k = \frac{\bar P_{k,2024}}{\bar P_{k,\,\mathrm{your\ 12\ months}}}
```

Results are divided by $`f_k`$ to return them to your dollars. For utilities, phone service has its own index, with a share $`s = 0.31`$ of the category:

```math
f_{\mathrm{utilities}} = \left( \frac{s}{f_{\mathrm{phone}}} + \frac{1-s}{f_{\mathrm{fuel,\,water}}} \right)^{-1}
```

### Traits

The vector $`x`$ has ten entries:

- **Log income:** $`\ln(\max(\mathrm{income}, 5000))`$, in 2024 dollars
- **Low-income flag:** $`\mathbf{1}\{\mathrm{income} < 5000\}`$
- **Log household size**
- **Children, age and earners**
- **Owns without a mortgage; rents; urban:** three flags
- **Log local price level:** $`\ln(\mathrm{RPP}_{\mathrm{state}}/100)`$, from the 2024 all-items [regional price parity][beamethod]

Local prices enter only as a trait. Spending and income are not divided by them.

### Withheld states

BLS withholds the state for about 9% of the households used. For these, a state $`s`$ is drawn from those in the household's known division or region, with probability

```math
p_s \propto \max\left( N_s - N \, \frac{\hat W_s}{\hat W},\; 0.02\, N_s \right)
```

Here $`N_s`$ is the state's [2020 Census][census] population, $`N`$ is their total, and $`\hat W_s / \hat W`$ is the share of survey weight already in households with that state disclosed. States that look under-represented are therefore more likely. Five sets were drawn; the app uses the first.

### Weights for full-year households

Only households with four interviews are used, and they differ from those who dropped out. *Raking* ([Deming and Stephan][raking]) corrects for this. For each year, the weights are adjusted to match everyone interviewed on five margins: home type, region, size (1 to 4, 5 or more), age group and income group.

For each margin in turn, every household in group $`g`$ gets

```math
w_i \leftarrow w_i \, \frac{T_g \sum_j w_j}{\sum_{j \in g} w_j}
```

where $`T_g`$ is the group's share among everyone interviewed. The cycle runs 60 times. It is done separately for the main weight and for each of the 44 replicate weights.

## 2. Spending model

Code: `fit_chain` and `sim_chain` in [`R/model_joint.R`](../R/model_joint.R).

### The chain

The model is a continuous [Bayesian network][pearl]. It writes the joint distribution of the 12 categories as a product, with each category depending on the traits and on every category before it:

```math
p(y_1, \dots, y_{12} \mid x) = \prod_{k=1}^{12} p\left(y_k \mid x, y_1, \dots, y_{k-1}\right)
```

Building a joint distribution one variable at a time, with trees, is an established way to simulate survey records; the [synthpop][synthpop] package does it with single trees. This project uses forests and adds survey weights.

**The order is part of the model:**

1. Housing
2. Utilities and phone
3. Vehicle purchases
4. Other transportation
5. Groceries
6. Dining out
7. Healthcare
8. Entertainment
9. Clothing and personal care
10. Education and childcare
11. Gifts and donations
12. Everything else

```mermaid
flowchart LR
  X["Traits x"] --> H["1. Housing"]
  X --> U["2. Utilities"]
  X --> V["3. Vehicles"]
  X --> R["..."]
  X --> O["12. Everything else"]
  H --> U
  H --> V
  U --> V
  H --> R
  U --> R
  V --> R
  R --> O
  H --> O
  U --> O
  V --> O
```

Any order can represent the same joint distribution exactly, but forests fitted to limited data give somewhat different answers in different orders. In a study of clinical trial data, the effect of order on quality [grew markedly with the number of variables][order]. The arrows describe prediction, not cause.

### Zeros

Many households spend nothing in a category. The trees work on a log scale, where zero has no value, so zeros get a stand-in just below the usual amounts:

```math
z_k = Q_{0.02}\left(\ln y_k \mid y_k > 0\right) - 1,
\qquad
u_{ik} =
\begin{cases}
\max(\ln y_{ik},\, z_k) & y_{ik} > 0 \\
z_k & y_{ik} = 0
\end{cases}
```

(This quantile is unweighted.) The stand-in is used only to grow and follow the trees. Simulated amounts are actual dollars, so a zero stays exactly zero.

### Fitting

For each category $`k`$, a [quantile regression forest][qrf] of 60 trees is grown with [ranger][ranger]:

- **Predicts** $`u_k`$ from $`x`$ and $`u_1, \dots, u_{k-1}`$.
- **Each tree** of the [random forest][breiman] uses a sample of households drawn with replacement, with probability proportional to $`w_i`$.
- **Each split** tries half of the predictors, chosen at random, and keeps the one that most reduces variance.
- **Splitting stops** at nodes of about 30 households. The final groups, or leaves, are often smaller: the middle leaf has 11 households.

Every household, sampled or not, is then dropped down every tree and stored in the leaf where it lands.

A quantile forest estimates a whole distribution, not just an average. This is Meinshausen's estimator with survey weights added. With $`T = 60`$ trees and $`\ell_t(\cdot)`$ the leaf reached in tree $`t`$, household $`i`$ gets the weight

```math
\omega_i(v) = \frac{1}{T} \sum_{t=1}^{T}
\frac{w_i \, \mathbf{1}\{\ell_t(v_i) = \ell_t(v)\}}{\sum_j w_j \, \mathbf{1}\{\ell_t(v_j) = \ell_t(v)\}}
```

where $`v = (x, u_1, \dots, u_{k-1})`$. The conditional distribution of $`y_k`$ puts probability $`\omega_i(v)`$ on the amount $`y_{ik}`$.

### Simulating one household's year

To draw from that distribution, there is no need to compute $`\omega`$. Going through the variables in order, each given the ones before, is [forward sampling][henrion]:

```text
start with your traits x
for k = 1 to 12, in the order above:
    pick one of the 60 trees at random, each equally likely
    follow x and the amounts drawn so far down to a leaf
    pick one surveyed household in that leaf, with probability proportional to w
    copy its amount in category k
total = sum of the 12 amounts
```

This is repeated 4,000 times. Each category's amount is one that a surveyed household really spent, but the 12 amounts in one simulated budget usually come from different households. Because later categories depend on earlier ones, the budgets hang together.

### Example budgets

This rule is the project's own. "Lower", "middle" and "higher" are single simulated budgets, so their categories add up. For $`\tau = 0.25, 0.5, 0.75`$: take the 60 draws whose totals are closest to $`Q_\tau(\mathrm{total})`$, find the median of each category among them, and return the draw with the smallest summed absolute distance from those medians.

## 3. Percentiles

Code: `rank_of` and `near` in [`R/answer.R`](../R/answer.R).

Given comparison amounts $`v_j`$ with weights $`w_j`$, your amount $`y`$ is at percentile

```math
P(y) = 100 \, \frac{\sum_j w_j \mathbf{1}\{v_j < y\} + \tfrac12 \sum_j w_j \mathbf{1}\{v_j = y\}}{\sum_j w_j}
```

Ties count half, as in Parzen's [mid-distribution function][parzen]. When you enter zero, the page shows the share who also have none instead of a percentile. For spending, $`v_j`$ are the 4,000 draws with equal weights. Shares of the total are ranked the same way, using each draw's own share.

**Comparing on housing cost.** With this option, draws count more when their housing payment is close to yours, $`h`$. This is a Gaussian [kernel weight][nadaraya]:

```math
K_j = \exp\left[ -\frac12 \left( \frac{\ln \max(v_{j,\mathrm{housing}}, 1) - \ln h}{0.15} \right)^2 \right]
```

A payment 15% away from yours gets a weight of about 0.65, and one 50% higher gets about 0.03. These $`K_j`$ replace the equal weights everywhere.

## 4. Nearest households

Code: `match_baseline` in [`R/model_baseline.R`](../R/model_baseline.R), `answer_income` in [`R/answer.R`](../R/answer.R), `w_match` in [`R/wealth.R`](../R/wealth.R).

Using the nearest cases to estimate a distribution is a [long-studied method][stone77]. Among households with the same home type (rents, owns with a mortgage, owns without), the distance to you is a weighted sum of absolute differences:

```math
D_i = \sum_m a_m \, \lvert x_{im} - x_m \rvert
```

| Trait | Income rank | Net worth and debts | Simple spending method (tested against the network) |
|---|---|---|---|
| Log income | not used | 1.5 | 2.2 |
| Low-income flag | not used | 2 | 2 |
| Log household size | 1.6 | 0.5 | 1.6 |
| Children | 0.35 | not used | 0.35 |
| Age, per year | 0.05 | 0.05 | 0.05 |
| Earners | 0.8 | not used | not used |
| Log local price level | 4 | not used | 6 |
| **Effective number wanted** | **200** | **60** | **100** |

The algorithm:

```text
sort households by D, nearest first
add them one at a time until n_eff reaches the number wanted
rank your amount among them, using their survey weights
```

**Example, for net worth.** You are 45, in a household of 3 with $110,000. A family of the same home type, aged 50, with 2 people and $80,000, is at distance

```math
1.5 \ln\frac{110}{80} + 0.05 \times 5 + 0.5 \ln\frac{3}{2} = 0.48 + 0.25 + 0.20 = 0.93
```

**Setting a trait to "All"** makes its $`a_m = 0`$, or drops the home type rule. The size switch controls size and children together. Everyone exactly as close as the last match is then included too, so that the group doesn't depend on the order of the file.

**Net worth details.** The Fed supplies five completed copies of each family, because missing answers are filled in five times. All five are used, and $`n_{\mathrm{eff}}`$ is divided by five so that a family counts once. Survey amounts are in 2025 dollars; your balances are multiplied by $`\bar P_{2025} / P_{\mathrm{your\ month}}`$, using the all-items index.

## 5. Margins

The page shows ± two standard errors, rounded, and never less than 1. Replicate weights estimate how much an answer would change if the survey had drawn a different sample: the answer is recomputed with each set of weights.

**Spending** (44 [BLS replicate weights][se], a form of [balanced half samples][mccarthy]):

```math
\mathrm{SE} = 2 \sqrt{ \frac{1}{44} \sum_{r=1}^{44} \left( P_r - P \right)^2 }
```

Each $`P_r`$ comes from 2,000 new draws, with replicate weights used to pick households within leaves. The trees themselves are not regrown, which makes the result too small. The leading 2 corrects for that: in an independent review, regrowing the trees for four household types gave errors about twice as large. So the ± on the page is four times the square root.

**Income** uses the same formula without the leading 2. The matches are kept fixed and only their weights change.

**Net worth and debts** ([Fed method][codebook], based on [multiple imputation][rubin]):

```math
\mathrm{SE} = \sqrt{ \frac65 \, \mathrm{Var}_{m=1..5}\left(P^{(m)}\right) + \frac{1}{100} \sum_{r=1}^{100} \left( P_r - P \right)^2 }
```

The first term is the variance between the five copies, from missing answers; 6/5 is $`1 + 1/m`$ for $`m = 5`$ copies. The second is the sampling variance, from 100 of the 999 replicate weights, choosing the nearest families again each time.

## 6. Scoring and testing

Code: [`R/score.R`](../R/score.R), [`R/compare.R`](../R/compare.R), [`data-raw/wealth_final.R`](../data-raw/wealth_final.R).

### Quantile loss

A method predicts quantiles $`q_\tau`$ for a household whose true amount is $`y`$. The loss, from [quantile regression][koenker], is

```math
L_\tau(q_\tau, y) = 2 \, (y - q_\tau) \left( \tau - \mathbf{1}\{y < q_\tau\} \right)
```

It is never negative, and its expected value is lowest when $`q_\tau`$ is the true quantile, so a method can't gain by overstating or understating its certainty ([Gneiting and Raftery][gneiting]).

The main score for one household averages over 19 quantiles and $`J`$ items:

```math
S = \frac1J \sum_{j=1}^{J} \frac{1}{s_j} \cdot \frac{1}{19} \sum_{\tau \in \{0.05, 0.10, \dots, 0.95\}} L_\tau(q_{j\tau}, y_j)
```

The scale $`s_j`$ is the weighted mean absolute distance from the median in the training data, so that large categories don't dominate.

- **Spending:** $`J = 13`$: the 12 categories and the total, in dollars.
- **Net worth:** $`J = 14`$: net worth, all assets, all debts, 6 kinds of asset and 5 kinds of debt. Amounts are first transformed, because net worth can be negative ([Burbidge, Magee and Robb][burbidge]; [Pence][pence]):

```math
g(v) = \mathrm{asinh}\left(\frac{v}{1000}\right) = \ln\left( \frac{v}{1000} + \sqrt{ \left(\frac{v}{1000}\right)^2 + 1 } \right)
```

### Coverage

The 80% range runs from $`q_{0.10}`$ to $`q_{0.90}`$. Coverage is the weighted share of unseen households whose true amount falls inside it ([Gneiting, Balabdaoui and Raftery][calibration]).

### The test between two methods

Both methods score the same households, so the test uses the difference for each household, an idea from [Diebold and Mariano][dm]. With $`d_i = S_i^{A} - S_i^{B}`$ and $`\bar d_r`$ the weighted mean difference under replicate weights $`r`$:

```math
\bar d = \frac{\sum_i w_i d_i}{\sum_i w_i},
\qquad
\mathrm{SE}(\bar d) = \sqrt{ \frac{1}{44} \sum_{r=1}^{44} \left( \bar d_r - \bar d \right)^2 }
```

For the 2025-26 check, the variance is multiplied by 4, because BLS changed to [Fay's modified replicates][raoshao] in 2025. For net worth, the standard error is the standard deviation of $`\bar d_r`$ over 300 replicate weights, after averaging each family's five copies.

**Rules set before the tests:**

- **Spending:** the network is used only if $`\bar d < -2\,\mathrm{SE}`$ against nearest households. Result: 2.9 standard errors.
- **Net worth:** the method must beat the whole-nation distribution by more than two standard errors, with coverage between 75% and 85%. Result: difference -0.248, standard error 0.007, coverage 81.3%.

### What each step saw

| | Spending | Net worth |
|---|---|---|
| Choosing the method | 3-fold [cross-validation][stone74], households ending before 2024 | 5-fold cross-validation, 80% of families |
| Final test | 2,525 households ending in 2024 | The other 872 families |
| In the app | Both groups together: 7,801 households | All 4,360 families |

## 7. When percentiles are hidden

- **Spending:** fewer than 100 effective similar households, meaning the same home type, income within a factor of two, size within one person and age within 15 years. With the housing option, the count is weighted by $`K`$, and the draws must also have $`n_{\mathrm{eff}} \ge 100`$.
- **Income:** fewer than 200 effective households; or under 70% of matches within 15 years of age, or within one earner; or sizes that differ on average by more than a factor of about 1.25.
- **Net worth:** fewer than 59 effective families; or under 70% of matches within 15 years of age; or under 70% within a factor of two in income.

A check on closeness is skipped for any trait set to "All".

## 8. Settings

| Setting | Value | How it was chosen |
|---|---|---|
| Trees per category | 60 | Fixed in advance |
| Node size at which splitting stops | 30 | Cross-validation over 5, 10, 30, 60 (`cv_models.csv`) |
| Predictors tried at each split | Half, rounded down | Fixed in advance |
| Draws per answer | 4,000; 2,000 per replicate | Judgment |
| Draws per household in the tests | 200 | Judgment |
| Category order | Section 2 | Judgment |
| Low-income cut-off | $5,000 | Judgment |
| Housing closeness | 0.15 on the log scale | Judgment |
| Phone share of utilities | 0.31 | Fixed value |
| Distance weights, simple spending method | Section 4 | Cross-validation (`cv_tune.csv`, `cv_models.csv`) |
| Distance weights, income rank | Section 4 | Judgment, adapted from the spending weights |
| Distance weights, net worth | Section 4 | Judgment; nearby values were compared (`wealth_cv.csv`) |
| Effective families, net worth | 60 | Cross-validation over 60, 100, 200 (`wealth_cv.csv`) |
| Correction to spending margins | 2 | Independent review, four household types |

## 9. What has not been tested

- **Other category orders.** Only the order above was fitted, and [research on similar models][order] suggests that order can matter. How much another would change the answers here is unknown.
- **The income rank** has no accuracy test of its own. Spending and net worth do.
- **The housing option,** including its 0.15 setting, has no accuracy test.
- **The doubling of spending margins** rests on four household types.
- **Income margins** do not count the choice of matches, so they may be too small.
- **One set of drawn states** is used in the app. Two other sets gave similar test results ([Spending results](results.md#does-the-networks-lead-hold-up)), but the margins do not include this uncertainty.

## 10. Sources for the methods

| Method | Source | How it is used here |
|---|---|---|
| Moving dollars between months | BLS, [How to Use the CPI for Escalation][escalation] † | Applied category by category |
| Local price levels | BEA, [Methodology for Regional Price Parities][beamethod] | As a trait only |
| Effective number of households | Kish (1965), *Survey Sampling*; formula set out in [Sarig, Galili and Eilat (2023)][balance], appendix C | As published |
| Raking | [Deming and Stephan (1940)][raking] † | As published |
| Bayesian networks | Pearl (1988), [*Probabilistic Reasoning in Intelligent Systems*][pearl] † | Every earlier category is a parent |
| Building a joint distribution one variable at a time, with trees | [Nowok, Raab and Dibben (2016)][synthpop], the synthpop package | Forests instead of single trees; survey weights added |
| Effect of variable order | [El Emam, Mosquera and Zheng (2021)][order] (abstract read) | A caution; not tested here |
| Random forests | [Breiman (2001)][breiman] † | Through ranger |
| Quantile regression forests | [Meinshausen (2006)][qrf] | Survey weights added within leaves |
| Forest software | [Wright and Ziegler (2017)][ranger] † | As published |
| Simulating a network from first variable to last | [Henrion (1988)][henrion] † | Without conditioning on evidence |
| Percentiles that count ties as half | Mid-distribution function, [Parzen (2004)][parzen] † | With survey weights |
| Weighting by closeness | Kernel weights, [Nadaraya (1964)][nadaraya] † | For the housing option |
| Nearest-neighbour estimates of a distribution | [Stone (1977)][stone77] † | The group grows until the effective number is reached |
| Replicate weights, half samples | [McCarthy (1969)][mccarthy] †; BLS, [Standard Errors][se] † | As published, then doubled for spending |
| Modified replicates (the factor of 4) | [Rao and Shao (1999)][raoshao] †; BLS, [Standard Errors][se] † | In the 2025-26 check only |
| Filling in missing answers several times | [Rubin (1987)][rubin] †; Federal Reserve, [SCF codebook][codebook] | The Fed's formula, with 100 of 999 replicates |
| Quantile loss | [Koenker and Bassett (1978)][koenker] † | Multiplied by 2 |
| Proper scoring rules | [Gneiting and Raftery (2007)][gneiting] † | Averaged over 19 quantiles |
| Coverage and evenly spread percentiles | [Gneiting, Balabdaoui and Raftery (2007)][calibration] † | As published |
| Cross-validation | [Stone (1974)][stone74] † | 3 and 5 folds |
| Testing two methods on the same cases | [Diebold and Mariano (1995)][dm] † | The same idea, with survey replicate weights for the standard error |
| Inverse hyperbolic sine | [Burbidge, Magee and Robb (1988)][burbidge] †; [Pence (2006)][pence] † | Scale of $1,000 |

Without a mark: the source was opened and the relevant passage checked. † Not opened and read here: the papers and books were matched by title in the DOI registry, and the BLS pages were found through search. Links were checked on 2026-12-31.

**No published source.** These are this project's own choices, not established methods:

- the distance weights and the numbers of households wanted
- the category order
- the stand-in for zero spending
- the rule for choosing the example budgets
- the 0.15 housing setting
- the 2% floor when drawing withheld states
- the 0.31 phone share
- the cut-offs for hiding percentiles
- the doubling of spending margins

[census]: https://www.census.gov/data/tables/2020/dec/2020-apportionment-data.html
[raking]: https://doi.org/10.1214/aoms/1177731829
[qrf]: https://jmlr.org/papers/v7/meinshausen06a.html
[ranger]: https://www.jstatsoft.org/article/view/v077i01
[se]: https://www.bls.gov/cex/ce-standarderrors.htm
[codebook]: https://www.federalreserve.gov/econres/files/codebk2025.txt
[gneiting]: https://doi.org/10.1198/016214506000001437
[pence]: https://doi.org/10.2202/1538-0645.1430
[escalation]: https://www.bls.gov/cpi/factsheets/escalation.htm
[beamethod]: https://www.bea.gov/sites/default/files/methodologies/Methodology-for-Regional-Price-Parities_0.pdf
[balance]: https://arxiv.org/abs/2307.06024
[pearl]: https://doi.org/10.1016/B978-0-08-051489-5.50008-4
[synthpop]: https://www.jstatsoft.org/article/view/v074i11
[order]: https://doi.org/10.1093/jamia/ocaa249
[breiman]: https://doi.org/10.1023/A:1010933404324
[henrion]: https://doi.org/10.1016/B978-0-444-70396-5.50019-4
[parzen]: https://projecteuclid.org/euclid.ss/1113832730
[nadaraya]: https://doi.org/10.1137/1109020
[stone77]: https://doi.org/10.1214/aos/1176343886
[mccarthy]: https://doi.org/10.2307/1402116
[raoshao]: https://doi.org/10.1093/biomet/86.2.403
[rubin]: https://doi.org/10.1002/9780470316696
[koenker]: https://doi.org/10.2307/1913643
[calibration]: https://doi.org/10.1111/j.1467-9868.2007.00587.x
[stone74]: https://doi.org/10.1111/j.2517-6161.1974.tb00994.x
[dm]: https://doi.org/10.1080/07350015.1995.10524599
[burbidge]: https://doi.org/10.1080/01621459.1988.10478575

# Methods

**Question.** Among American households like this one, where do income, total spending and each category fall?

**Data.** BLS Consumer Expenditure Interview microdata, 2021-2025; BEA state price parities; category CPI from the BLS API. The Diary is used only to reproduce published tables, because it samples different households.

**Unit.** Households with four interviews, so 12 months of spending: 5,334 ending before 2024 and 2,552 ending in 2024, before dropping the 1% with no cash rent or in student housing. They are reweighted, by year, to match everyone interviewed on tenure, region, size, age and income. Owners are 72% of these households unweighted and 65% after, equal to the full sample.

**What matters for a fair comparison** (`docs/cv_ablate.csv`, training years; loss above the simple comparison without prices):

- no matching, whole nation: 18.7% worse
- tenure only: 13.2% worse
- income only: 5.2% worse
- income and tenure: 2.9% worse
- plus size and children: 0.7% worse
- plus age: the reference
- plus local price level: 0.3% better overall, 3.1% better for housing

**Local prices** (`docs/cv_prices.csv`). Matching households in similar-cost places worked best. Dividing income by a price index made predictions worse, for both BEA's all-items parity and a parity weighted by household type. State price levels are coarse, so this does not show that city-level costs are unimportant.

**Log scales** (`docs/cv_scale.csv`). Log household size beat plain size. Log income tied with plain dollars and with the inverse hyperbolic sine in the simple comparison, so it was kept as the default. Real income under $5,000 is a flagged group.

**Models** (`docs/cv_models.csv`, training years, against the first baseline). Continuous Bayesian network 1.35% better; distributional forest 1.00% better; best discrete network 2.7% worse, with ranges too narrow. The network is a chain of ranger quantile forests in a fixed order; its arrows describe prediction, not cause. drf ignored its survey-weight option in a direct check, so weights were applied to its matches.

**Percentiles.** Simulated from the network, fitted to all 2022-2024 households. Income is ranked by similar households without using income. Spending margins are two standard errors from 44 replicate weights with the trees held fixed, then doubled: an independent review refitted the trees for four household types and found errors about twice as large (median). The factor is approximate. Margins leave out the spread from imputed incomes and drawn states, which the design had promised. Percentiles are hidden below 100 effective similar households, about 15% of household types. With the housing option, that count includes only households paying about the same for housing. The income rank is also hidden when under 70% of the matches are within 15 years of age, or within one earner.

**Limits.** State-level prices; underreporting and weak top-income coverage; topcoded values; groceries include household supplies; education includes deposits to education savings accounts; campers and boats are in entertainment; phone prices are separated from other utilities only when converting to and from the user's dollars; no loan principal. No comparison with the Personal Finance Data or BiggerPockets tools was run.

**Switching traits.** For income, and for net worth and debt, each trait can be set to "similar" or "all". "All" drops the trait from the matching, and everyone exactly as close as the last match is included, so setting every trait to "all" uses the whole sample. Accuracy was tested only with every trait set to "similar".

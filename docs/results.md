# Model choice and results

## Choice, made on households whose last interview was before 2024

- **Joint candidate:** continuous Bayesian network, a chain of quantile forests (60 trees, minimum node 30, 200 draws). Cross-validated main score 1.35% better than the first baseline; the forest reached 1.00% and the discrete network was 2.7% worse at best. Table: `docs/cv_models.csv`.
- **Baseline:** most similar households, tuned on the same folds (`BASE_DW` in `R/compare.R`).
- **Prices:** match on the local price level; no deflation of income or spending. Table: `docs/cv_prices.csv`.
- **Rule:** the network ships only if it beats the baseline on 2024 households by more than twice the standard error.

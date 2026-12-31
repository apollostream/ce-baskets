# Compare my household

Places one household's income, spending, debts and net worth among similar American households.

    ./start.sh        # then open http://127.0.0.1:7788
    ./run_tests.sh

- `docs/methods.md`, `docs/results.md`, `docs/reproduction-2024.md`, `docs/wealth.md`: method, evidence and limits.
- Rebuild, in order: `data-raw/run_reproduction.R`, `build_cache.R`, `build_baskets.R`, `build_model.R`, `build_wealth.R`, each with `./rs.sh data-raw/<name>`.
- BLS files go in `data/raw/`, which is not committed; neither is `private/`, where saved entries go.

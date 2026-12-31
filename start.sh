#!/usr/bin/env bash
# Start the comparison page, reachable from this computer only: http://127.0.0.1:7788
cd "$(dirname "$0")" && export CE_ROOT="$PWD" && exec .renv/bin/Rscript -e 'shiny::runApp("app", host = "127.0.0.1", port = as.integer(Sys.getenv("CE_PORT", "7788")), launch.browser = FALSE)'

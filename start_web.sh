#!/usr/bin/env bash
# Serve the browser version on this computer only: http://127.0.0.1:7790
cd "$(dirname "$0")" && exec python3 -m http.server "${CE_WEB_PORT:-7790}" --bind 127.0.0.1 --directory web

#!/usr/bin/env bash
# Succeeds when the given CLI version understands --mode and --cache-key (0.2.0 or later).
set -euo pipefail
[[ "${1:-}" =~ ^([0-9]+)\.([0-9]+)\. ]] || { echo "Unexpected Basset version: ${1:-}" >&2; exit 2; }
((10#${BASH_REMATCH[1]} > 0 || 10#${BASH_REMATCH[2]} >= 2))

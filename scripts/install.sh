#!/usr/bin/env bash
set -euo pipefail
version=0.1.0
root=$(mktemp -d "$RUNNER_TEMP/basset-cli.XXXXXXXX")
cd "$root"
npm install --prefix "$root" --registry=https://registry.npmjs.org --ignore-scripts --no-audit --no-fund --no-save --omit=dev "@losoft/basset@$version"
cli="$root/node_modules/.bin/basset"
test "$("$cli" --version)" = "$version"
printf 'cli=%s\n' "$cli" >> "$GITHUB_OUTPUT"

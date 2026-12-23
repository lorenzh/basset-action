#!/usr/bin/env bash
set -euo pipefail
manifest="$(cd "$(dirname "$0")/.." && pwd)/release.json"
version=$(node -p 'require(process.argv[1]).cli' "$manifest")
digest=$(node -p 'require(process.argv[1]).digest' "$manifest")
cli=${CLI_PATH:-}
if [[ -z "$cli" ]]; then
  root=$(mktemp -d "$RUNNER_TEMP/basset-cli.XXXXXXXX")
  cd "$root"
  package=$(npm pack --silent --ignore-scripts --registry=https://registry.npmjs.org "@losoft/basset@$version")
  printf '%s  %s\n' "$digest" "$package" | sha512sum -c -
  npm install --prefix "$root" --registry=https://registry.npmjs.org --ignore-scripts --no-audit --no-fund --no-save --omit=dev "./$package"
  cli="$root/node_modules/.bin/basset"
fi
if [[ "$cli" != /* || ! -x "$cli" || "$cli" == *$'\n'* || "$cli" == *$'\r'* ]]; then
  echo "Expected an absolute path to the Basset executable" >&2
  exit 2
fi
if [[ "$("$cli" --version)" != "$version" ]]; then
  echo "Expected Basset $version" >&2
  exit 2
fi
modes=false
if bash "$(dirname "$manifest")/scripts/supports-mode.sh" "$version"; then modes=true; fi
printf 'cli=%s\nmodes=%s\n' "$cli" "$modes" >> "$GITHUB_OUTPUT"

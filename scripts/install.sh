#!/usr/bin/env bash
set -euo pipefail
version=0.1.0
cli=${CLI_PATH:-}
if [[ -z "$cli" ]]; then
  root=$(mktemp -d "$RUNNER_TEMP/basset-cli.XXXXXXXX")
  cd "$root"
  package=$(npm pack --silent --ignore-scripts --registry=https://registry.npmjs.org "@losoft/basset@$version")
  digest=d463880c51501b0d04a91677321de42ac5df74c6e85f6a2f936ad39bbd51d60ca0499028d74d6728498356acab77e348c6018aaddc4a4e64c08e9d270d0a5784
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
printf 'cli=%s\n' "$cli" >> "$GITHUB_OUTPUT"

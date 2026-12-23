#!/usr/bin/env bash
# Run from the action root with absolute paths to the CLI and Collie.
set -euo pipefail
export BASSET_CLI=${1:?CLI required} GITHUB_WORKSPACE=${2:?Collie checkout required}
export RUNNER_TEMP=$(mktemp -d)
export GITHUB_OUTPUT="$RUNNER_TEMP/outputs" REPO=. SCOPE=all AGENTS=claude,codex
export PLAN_ONLY=true REVIEW=false MAX_RUNS=20 BASE="" BASELINE="" HISTORY="" PRICES="" CASE_ID=prose/1 REPEATS="" ADAPTERS=""
unset ANTHROPIC_API_KEY
test "$("$BASSET_CLI" --version)" = "$(node -p "require('./release.json').cli")"
bash scripts/run.sh
report=$(sed -n 's/^report=//p' "$GITHUB_OUTPUT")
json=$(sed -n 's/^json=//p' "$GITHUB_OUTPUT")
test -s "$report"
node -e 'const p=require(process.argv[1]);require("node:assert/strict")(p.dryRun && p.rows.length===2 && p.rows.every(r=>r.key==="prose/1") && p.budget.calls===2)' "$json"
: > "$GITHUB_OUTPUT"
if CASE_ID=missing/123 bash scripts/run.sh; then exit 1; fi
test ! -s "$GITHUB_OUTPUT"
if PLAN_ONLY=invalid bash scripts/run.sh; then exit 1; fi
test ! -s "$GITHUB_OUTPUT"
echo "Verified Collie plan and invalid inputs"

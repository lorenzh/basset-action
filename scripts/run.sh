#!/usr/bin/env bash
set -euo pipefail
fail() { echo "$1" >&2; exit 2; }

mode=${MODE:-incremental}
event=${GITHUB_EVENT_NAME:-}
case "$mode" in
  incremental|retry) ;;
  full) [[ "$event" == workflow_dispatch ]] || fail "mode: full is only allowed on workflow_dispatch" ;;
  *) fail "Invalid mode input" ;;
esac
if [[ "$event" == pull_request* ]]; then
  [[ "$PLAN_ONLY" != false ]] || fail "Live runs are not allowed on pull requests"
  unset ANTHROPIC_API_KEY
fi
[[ "$BASELINE" != latest-main ]] || BASELINE=${BASELINE_FILE:-}

out=$(mktemp -d "$RUNNER_TEMP/basset.XXXXXXXX")
args=(benchmark --repo "$GITHUB_WORKSPACE/$REPO" --scope "$SCOPE" --agents "$AGENTS" --out "$out" --max-runs "$MAX_RUNS")
[[ -z "${TIMEOUT_SECONDS:-}" ]] || args+=("--timeout-seconds=$TIMEOUT_SECONDS")
case "$PLAN_ONLY" in
  true) args+=(--dry-run); page=plan.html; json=plan.json ;;
  false) args+=(--local); page=index.html; json=run.json ;;
  *) fail "Invalid dry-run input" ;;
esac
case "$REVIEW" in
  true) args+=(--review) ;;
  false) ;;
  *) fail "Invalid review input" ;;
esac

version=$("$BASSET_CLI" --version)
supported=0
bash "$(dirname "${BASH_SOURCE[0]}")/supports-mode.sh" "$version" || supported=$?
case "$supported" in
  0)
    args+=(--mode "$mode")
    [[ -z "${CACHE_KEY:-}" ]] || args+=(--cache-key "$CACHE_KEY")
    ;;
  1)
    # Older CLIs run everything in scope. Allow that for plans, never as a silent live fallback.
    [[ "$mode" != retry ]] || fail "mode: retry requires Basset 0.2.0, found $version"
    [[ "$PLAN_ONLY" == true || "$mode" == full ]] || fail "Live incremental runs require Basset 0.2.0, found $version"
    echo "::notice::Basset $version has no incremental support. Planning the full scope."
    ;;
  *) exit 2 ;;
esac

[[ -z "${ADAPTERS:-}" ]] || args+=(--adapters "$ADAPTERS")
[[ -z "$BASE" ]] || args+=(--base "$BASE")
[[ -z "$BASELINE" ]] || args+=(--baseline "$BASELINE")
if [[ -n "${GATE:-}" ]] && ! [[ "$version" =~ ^([1-9][0-9]*\.[0-9]+|0\.([3-9]|[1-9][0-9]+))\.[0-9]+$ ]]; then
  fail "Quality gates require Basset 0.3.0 or later"
fi
if [[ -n "${FIXTURE_SCRIPT:-}" ]]; then
  if [[ "$PLAN_ONLY" != true && ( "${GITHUB_EVENT_NAME:-}" != workflow_dispatch || "${GITHUB_REF:-}" != refs/heads/main ) ]]; then
    echo "Live fixture scripts require a manual main run" >&2
    exit 2
  fi
  args+=(--fixture-script "$FIXTURE_SCRIPT")
fi
[[ -z "${GATE:-}" ]] || args+=(--gate "$GATE")
[[ -z "$PRICES" ]] || args+=(--prices "$PRICES")
[[ -z "$HISTORY" ]] || args+=(--history "$HISTORY")
[[ -z "$CASE_ID" ]] || args+=(--case "$CASE_ID")
[[ -z "$REPEATS" ]] || args+=(--repetitions "$REPEATS")
[[ -n "${ANTHROPIC_API_KEY:-}" ]] || unset ANTHROPIC_API_KEY
status=0
"$BASSET_CLI" "${args[@]}" || status=$?
# A live incremental run without a baseline writes a plan and exits 2.
if [[ "$status" == 2 && ! -s "$out/$json" && -s "$out/plan.json" ]]; then
  page=plan.html
  json=plan.json
fi
if [[ -s "$out/$page" && -s "$out/$json" ]]; then
  printf 'report=%s/%s\njson=%s/%s\n' "$out" "$page" "$out" "$json" >> "$GITHUB_OUTPUT"
elif ((status == 0)); then
  fail "Missing Basset report"
fi
exit "$status"

#!/usr/bin/env bash
# Offline tests with mocked basset and gh. Run: bash tests/incremental.sh
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/bin" "$tmp/runner"

cat > "$tmp/bin/basset" <<'MOCK'
#!/usr/bin/env bash
if [[ "$1" == --version ]]; then echo "$MOCK_VERSION"; exit; fi
printf '%s\n' "$@" > "$MOCK_DIR/args"
echo "${ANTHROPIC_API_KEY-unset}" > "$MOCK_DIR/key"
while (($#)); do [[ "$1" != --out ]] || out=$2; shift; done
for file in $MOCK_WRITES; do echo '{}' > "$out/$file"; done
exit "$MOCK_STATUS"
MOCK

# Fixtures live in $MOCK_DIR/gh. --jq runs through the real jq so the trust filters are tested.
cat > "$tmp/bin/gh" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
echo "$*" >> "$MOCK_DIR/calls"
if [[ "$1 $2" == "run download" ]]; then
  id=$3
  while (($#)); do [[ "$1" != --dir ]] || dir=$2; shift; done
  [[ -d "$MOCK_DIR/gh/files-$id" ]] || exit 1
  cp "$MOCK_DIR/gh/files-$id/"* "$dir/"
  exit
fi
[[ ! -e "$MOCK_DIR/gh/denied" ]] || exit 1
name=""
while (($#)); do
  case "$1" in
    --jq) filter=$2; shift ;;
    -f) [[ "$2" != name=* ]] || name=${2#name=}; shift ;;
    repos/*) path=$1 ;;
  esac
  shift
done
case "$path" in
  */workflows/7/runs) file=runs.json ;;
  */artifacts) id=${path%/artifacts}; file="artifacts-${id##*/}-$name.json" ;;
  */runs/100) file=current.json ;;
  *) exit 1 ;;
esac
if [[ -e "$MOCK_DIR/gh/$file" ]]; then jq -r "$filter" "$MOCK_DIR/gh/$file"
else jq -nr "{artifacts: []} | $filter"; fi
MOCK
chmod +x "$tmp/bin/basset" "$tmp/bin/gh"

export PATH="$tmp/bin:$PATH" MOCK_DIR="$tmp" RUNNER_TEMP="$tmp/runner" GITHUB_OUTPUT="$tmp/outputs"
export BASSET_CLI="$tmp/bin/basset" GITHUB_WORKSPACE="$tmp" GITHUB_REPOSITORY=acme/skills GITHUB_RUN_ID=100
export GITHUB_EVENT_NAME=push REPO=. SCOPE=all AGENTS=claude PLAN_ONLY=true REVIEW=false MAX_RUNS=20
export BASE="" BASELINE=latest-main BASELINE_FILE="" HISTORY="" PRICES="" CASE_ID="" REPEATS="" ADAPTERS=""
export MODE=incremental CACHE_KEY="" ARTIFACT=skill-report ANTHROPIC_API_KEY=""
export MOCK_VERSION=0.2.0 MOCK_STATUS=0 MOCK_WRITES="plan.html plan.json"

die() { echo "FAIL: $1" >&2; exit 1; }
# run EXPECTED_STATUS [VAR=value...]
run() {
  local want=$1 got=0; shift
  rm -f "$tmp/args" "$tmp/key"; : > "$GITHUB_OUTPUT"
  env "$@" bash scripts/run.sh > "$tmp/log" 2>&1 || got=$?
  [[ "$got" == "$want" ]] || { cat "$tmp/log" >&2; die "expected exit $want, got $got ($*)"; }
}
has() { grep -qxF -- "$1" "$tmp/args" || die "missing argument $1"; }
lacks() { ! grep -qxF -- "$1" "$tmp/args" || die "unexpected argument $1"; }
# pair FLAG VALUE: VALUE directly follows FLAG
pair() { [[ "$(grep -xF -A1 -- "$1" "$tmp/args" | tail -n 1)" == "$2" ]] || die "expected $1 $2"; }
not_called() { [[ ! -e "$tmp/args" ]] || die "the CLI ran"; }

# Arguments
run 0 BASELINE_FILE=/b/run.json CACHE_KEY="model v1"
pair --mode incremental; pair --baseline /b/run.json; pair --cache-key "model v1"; has --dry-run
run 0; lacks --baseline; lacks --cache-key
run 0 BASELINE=/mine.json BASELINE_FILE=/b/run.json; pair --baseline /mine.json
run 0 MODE=retry; pair --mode retry
run 2 MODE=other; not_called

# Full runs are manual only
for event in push pull_request schedule; do run 2 MODE=full GITHUB_EVENT_NAME=$event; not_called; done
run 0 MODE=full GITHUB_EVENT_NAME=workflow_dispatch; pair --mode full

# Pull requests plan without credentials
for event in pull_request pull_request_target; do
  run 2 GITHUB_EVENT_NAME=$event PLAN_ONLY=false ANTHROPIC_API_KEY=secret; not_called
  run 0 GITHUB_EVENT_NAME=$event ANTHROPIC_API_KEY=secret
  [[ "$(< "$tmp/key")" == unset ]] || die "credential reached a pull request"
done

# Live runs, including the plan left behind by a missing baseline
run 0 PLAN_ONLY=false MOCK_WRITES="index.html run.json" ANTHROPIC_API_KEY=secret
has --local; [[ "$(< "$tmp/key")" == secret ]] || die "live credential missing"
grep -q '^json=.*/run\.json$' "$GITHUB_OUTPUT" || die "run.json output missing"
run 2 PLAN_ONLY=false MOCK_STATUS=2
grep -q '^json=.*/plan\.json$' "$GITHUB_OUTPUT" || die "plan.json output missing"
grep -q '^report=.*/plan\.html$' "$GITHUB_OUTPUT" || die "plan.html output missing"
run 2 PLAN_ONLY=false; [[ ! -s "$GITHUB_OUTPUT" ]] || die "a plan passed as a successful live run"

# Basset 0.1.2 keeps planning without the new flags
run 0 MOCK_VERSION=0.1.2 CACHE_KEY=v1
lacks --mode; lacks --cache-key; lacks --baseline; has --dry-run
run 2 MOCK_VERSION=0.1.2 PLAN_ONLY=false; not_called
run 2 MOCK_VERSION=0.1.2 MODE=retry; not_called
run 0 MOCK_VERSION=1.0.0; has --mode

# Baseline lookup
mkdir "$tmp/gh"
echo '{"workflow_id": 7}' > "$tmp/gh/current.json"
workflow_run() { # ID DAY EVENT BRANCH CONCLUSION HEAD_REPO
  printf '{"id":%s,"created_at":"2026-01-%sT00:00:00Z","event":"%s","head_branch":"%s","conclusion":"%s","head_repository":{"full_name":"%s"},"repository":{"full_name":"acme/skills"}}' "$@"
}
artifact() { # ID EXPIRED FILE...
  local id=$1 expired=$2; shift 2
  echo "{\"artifacts\":[{\"expired\":$expired}]}" > "$tmp/gh/artifacts-$id-skill-report.json"
  mkdir "$tmp/gh/files-$id"
  for file in "$@"; do echo "{\"id\":$id}" > "$tmp/gh/files-$id/$file"; done
}
{
  printf '{"workflow_runs":['
  workflow_run 100 30 push main success acme/skills; printf ,
  workflow_run 90 29 pull_request main success acme/skills; printf ,
  workflow_run 80 28 push main success fork/skills; printf ,
  workflow_run 70 27 push feature success acme/skills; printf ,
  workflow_run 60 26 push main failure acme/skills; printf ,
  workflow_run 50 25 push main success acme/skills; printf ,
  workflow_run 40 24 push main success acme/skills; printf ,
  workflow_run 35 23 push main success acme/skills; printf ,
  workflow_run 20 21 push main success acme/skills; printf ,
  workflow_run 30 22 workflow_dispatch main success acme/skills
  printf ']}'
} > "$tmp/gh/runs.json"
for id in 100 90 80 70 60; do artifact "$id" false run.json; done # untrusted, failed or current
artifact 50 true run.json                                         # expired
artifact 40 false plan.json plan.html                             # planning only
echo '{"artifacts":[{"expired":false}]}' > "$tmp/gh/artifacts-35-other.json"
artifact 30 false run.json index.html private.log
artifact 20 false run.json

baseline() { : > "$GITHUB_OUTPUT"; : > "$tmp/calls"; bash scripts/baseline.sh > "$tmp/log" 2>&1 || { cat "$tmp/log" >&2; die "baseline lookup failed"; }; }
found() {
  path=$(sed -n 's/^path=//p' "$GITHUB_OUTPUT")
  [[ -n "$path" && "$(< "$path")" == "{\"id\":$1}" ]] || { cat "$tmp/log" >&2; die "expected the baseline of run $1"; }
}
none() { [[ ! -s "$GITHUB_OUTPUT" ]] || die "unexpected baseline"; grep -q '::warning::' "$tmp/log" || die "no warning"; }

baseline; found 30
[[ "$(ls "$(dirname "$path")")" == run.json ]] || die "kept more than run.json"
[[ -z "$(find "$RUNNER_TEMP" -name private.log)" ]] || die "kept a private file"
if grep -Eq 'run download (100|90|80|70|60|50|35) ' "$tmp/calls"; then die "downloaded an ineligible run"; fi

echo 'not json' > "$tmp/gh/files-30/run.json"; baseline; none
rm -r "$tmp/gh/files-30"; baseline; none
rm "$tmp/gh/artifacts-30-skill-report.json"; baseline; found 20
ARTIFACT=missing baseline; none
touch "$tmp/gh/denied"; baseline; none

echo "Verified incremental arguments, trust rules and baseline lookup"

run 2 MOCK_VERSION=0.2.0 GATE=policy.json
not_called
run 0 MOCK_VERSION=0.3.0 GATE="policy file.json" FIXTURE_SCRIPT=builder.sh
pair --gate "policy file.json"
pair --fixture-script builder.sh
run 2 MOCK_VERSION=0.3.0 PLAN_ONLY=false FIXTURE_SCRIPT=builder.sh
not_called
run 1 MOCK_VERSION=0.3.0 PLAN_ONLY=false GATE=policy.json MOCK_STATUS=1 MOCK_WRITES="index.html run.json"
grep -q '^report=' "$GITHUB_OUTPUT"
echo "Verified quality gates and manual fixture limits"

# An unset limit keeps the CLI default. Values arrive as a single option.
run 0 MOCK_VERSION=0.7.0 MOCK_WRITES="plan.html plan.json" TIMEOUT_SECONDS=""
if grep -q '^--timeout-seconds' "$tmp/args"; then die "unexpected timeout override"; fi
run 0 MOCK_VERSION=0.7.0 MOCK_WRITES="plan.html plan.json" TIMEOUT_SECONDS=600
has --timeout-seconds=600
run 0 MOCK_VERSION=0.7.0 MOCK_WRITES="plan.html plan.json" TIMEOUT_SECONDS='20 --local'
has '--timeout-seconds=20 --local'
lacks --local

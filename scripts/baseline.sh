#!/usr/bin/env bash
# Find run.json from the latest successful push or manual run of this workflow on main.
# A failed lookup only warns. The CLI decides what a missing baseline means.
set -euo pipefail

give_up() {
  echo "::warning::No baseline from main: $1"
  exit 0
}

api="repos/$GITHUB_REPOSITORY/actions"
workflow=$(gh api "$api/runs/$GITHUB_RUN_ID" --jq .workflow_id) ||
  give_up "could not read this workflow run. Grant actions: read."
[[ "$workflow" =~ ^[0-9]+$ ]] || give_up "unexpected workflow id"

# Query per event so pull requests from a fork's main branch can't crowd out trusted runs.
found=""
for event in push workflow_dispatch; do
  page=$(gh api --method GET "$api/workflows/$workflow/runs" \
    -f branch=main -f event="$event" -f status=success -F per_page=20 \
    --jq ".workflow_runs[]
      | select(.event == \"$event\" and .head_branch == \"main\" and .conclusion == \"success\")
      | select(.head_repository.full_name == .repository.full_name)
      | \"\(.created_at) \(.id)\"") || give_up "could not list runs"
  found+="$page"$'\n'
done
runs=$(sort -r <<< "$found")

while read -r _ id; do
  [[ "$id" =~ ^[0-9]+$ && "$id" != "$GITHUB_RUN_ID" ]] || continue
  count=$(gh api --method GET "$api/runs/$id/artifacts" -f name="$ARTIFACT" \
    --jq '[.artifacts[] | select(.expired | not)] | length' < /dev/null) ||
    give_up "could not list artifacts of run $id"
  [[ "$count" != 0 ]] || continue

  download=$(mktemp -d "$RUNNER_TEMP/basset-download.XXXXXXXX")
  gh run download "$id" --repo "$GITHUB_REPOSITORY" --name "$ARTIFACT" --dir "$download" < /dev/null ||
    give_up "could not download the artifact of run $id"
  # Planning runs upload plan.json under the same name. Keep looking for a live run.
  if [[ ! -f "$download/run.json" || -L "$download/run.json" ]]; then
    rm -rf "$download"
    continue
  fi
  node -e 'JSON.parse(require("node:fs").readFileSync(process.argv[1], "utf8"))' "$download/run.json" 2> /dev/null ||
    give_up "run.json of run $id is not valid JSON"

  # Keep only the public JSON.
  dir=$(mktemp -d "$RUNNER_TEMP/basset-baseline.XXXXXXXX")
  mv "$download/run.json" "$dir/run.json"
  rm -rf "$download"
  echo "Using the baseline from run $id"
  printf 'path=%s\n' "$dir/run.json" >> "$GITHUB_OUTPUT"
  exit 0
done <<< "$runs"
give_up "no successful main run has a run.json in artifact $ARTIFACT"

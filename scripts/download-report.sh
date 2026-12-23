#!/usr/bin/env bash
set -euo pipefail

# The upload can finish before GitHub lists the artifact. Never reuse a previous attempt.
for delay in 0 2 5 10 20; do
  sleep "$delay"
  dest=$(mktemp -d ./report.XXXXXXXX)
  if gh run download "$GITHUB_RUN_ID" --repo "$GITHUB_REPOSITORY" \
      --name "skill-report-$GITHUB_RUN_ATTEMPT" --dir "$dest"; then
    mv "$dest" downloaded
    exit 0
  fi
done
echo "Could not download the report from attempt $GITHUB_RUN_ATTEMPT" >&2
exit 1

#!/usr/bin/env bash
# No network, publication or credentials. The version check uses local Git history.
set -euo pipefail

repo=lorenzh/basset-action
sha=$(git rev-parse HEAD)
source_pr() {
  jq -e --arg sha "$sha" --arg repo "$repo" -f scripts/release-source.jq >/dev/null
}
merged=$(jq -n --arg sha "$sha" --arg repo "$repo" \
  '[{merged_at:"2026-01-01",merge_commit_sha:$sha,base:{ref:"main"},head:{repo:{full_name:$repo},ref:"release/next"}}]')
source_pr <<<"$merged"
for change in '[]' '.+.' '.[0].head.repo.full_name="other/fork"' '.[0].head.ref="feature"' \
    '.[0].base.ref="other"' '.[0].merged_at=null' '.[0].merge_commit_sha="stale"'; do
  if jq "$change" <<<"$merged" | source_pr; then exit 1; fi
done
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
export GITHUB_REPOSITORY=$repo GITHUB_REF=refs/heads/main GITHUB_SHA=$sha GITHUB_REF_PROTECTED=true
export GITHUB_OUTPUT="$tmp/output" GITHUB_EVENT_NAME=workflow_dispatch
MODE=source-preview bash scripts/release-route.sh
grep -qx 'mode=source-preview' "$GITHUB_OUTPUT"
if MODE=release bash scripts/release-route.sh; then exit 1; fi
if GITHUB_REF=refs/heads/topic bash scripts/release-route.sh; then exit 1; fi
if GITHUB_REF_PROTECTED=false bash scripts/release-route.sh; then exit 1; fi

cp scripts/pin.mjs action.yml release.json "$tmp/"
cd "$tmp"
git init -q
git add release.json
git -c user.name="Release test" -c user.email="test@example.invalid" commit -qm base
# Test the incompatible transition even after this repository moves beyond v1.
saved=$(cat release.json)
jq '.version = "0.3.0"' <<<"$saved" > release.json
for bump in minor patch current; do
  if node pin.mjs "$bump" >/dev/null 2>&1; then exit 1; fi
done
test "$(node pin.mjs major)" = 1.0.0
printf '%s\n' "$saved" > release.json
version=$(node pin.mjs major)
printf '## v%s\n<!-- base: %s -->\n<!-- bump: major -->\n' "$version" "$(git rev-parse HEAD)" > CHANGELOG.md
git add release.json CHANGELOG.md
git -c user.name="Release test" -c user.email="test@example.invalid" commit -qm release
test "$(node pin.mjs verify)" = "$version"
sed -i 's/bump: major/bump: minor/' CHANGELOG.md
if node pin.mjs verify >/dev/null 2>&1; then exit 1; fi
echo 'Verified release source, dispatch restrictions, major increment and changelog checks.'

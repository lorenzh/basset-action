#!/usr/bin/env bash
set -euo pipefail

[[ "$GITHUB_REPOSITORY" == lorenzh/basset-action ]]
[[ "$GITHUB_REF" == refs/heads/main && "$GITHUB_REF_PROTECTED" == true ]]
[[ "$GITHUB_SHA" == "$(git rev-parse HEAD)" ]]
route=wait
bump=${BUMP:-auto}
version=$(node -p "require('./release.json').version")
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]

if [[ "$GITHUB_EVENT_NAME" == push ]]; then
  prs=$(gh api "repos/$GITHUB_REPOSITORY/commits/$GITHUB_SHA/pulls")
  if jq -e --arg sha "$GITHUB_SHA" --arg repo "$GITHUB_REPOSITORY" \
      -f scripts/release-source.jq <<<"$prs" >/dev/null; then
    test "$(head -1 CHANGELOG.md)" = "## v$version"
    base=$(sed -n '2s/^<!-- base: \([a-f0-9]\{40\}\) -->$/\1/p' CHANGELOG.md)
    test "$base" = "$(git rev-parse HEAD^1)"
    test "$(git diff --name-only HEAD^1 HEAD)" = $'CHANGELOG.md\nrelease.json'
    node scripts/pin.mjs verify
    route=release
  fi
elif [[ "$GITHUB_EVENT_NAME" == workflow_dispatch ]]; then
  route=${MODE:-source-preview}
  case "$route" in
    source-preview) ;;
    prepare)
      git rev-parse --verify --quiet "refs/tags/v$version" >/dev/null
      if [[ "$bump" == auto ]]; then
        bump=patch
        saved=$(git show origin/release/next:CHANGELOG.md 2>/dev/null || true)
        if [[ "$(head -1 <<<"$saved")" != "## v$version" ]]; then
          prior=$(sed -n '3s/^<!-- bump: \([a-z]*\) -->$/\1/p' <<<"$saved")
          case "$prior" in minor|major) bump="$prior" ;; esac
        fi
        if [[ "$version" == 0.* ]]; then bump=major; fi
      fi
      node scripts/pin.mjs "$bump"
      ;;
    *) exit 1 ;;
  esac
else
  exit 1
fi
printf 'mode=%s\nbump=%s\n' "$route" "$bump" >> "$GITHUB_OUTPUT"

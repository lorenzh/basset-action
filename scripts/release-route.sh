#!/usr/bin/env bash
set -euo pipefail
# Only a merged release PR from this repository can enter a publishing job.
route=${MODE:-prepare}
case "$route" in prepare|source-preview|registry-preview) ;; *) exit 1 ;; esac
bump=${BUMP:-auto}
version=$(node -p "require('./release.json').version")
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]
if [[ "$GITHUB_EVENT_NAME" == push ]]; then
  prs=$(gh api "repos/$GITHUB_REPOSITORY/commits/$GITHUB_SHA/pulls")
  if jq -e --arg sha "$GITHUB_SHA" --arg repo "$GITHUB_REPOSITORY" '
    any(.[]; .merged_at and .merge_commit_sha == $sha and .base.ref == "main" and
      .head.repo.full_name == $repo and .head.ref == "release/next")' <<<"$prs" >/dev/null; then
    test "$(head -1 CHANGELOG.md)" = "## v$version"
    base=$(sed -n '2s/^<!-- base: \([a-f0-9]\{40\}\) -->$/\1/p' CHANGELOG.md)
    test "$base" = "$(git rev-parse HEAD^1)"
    if git diff --name-only HEAD^1 HEAD | grep -Ev '^(CHANGELOG\.md|release\.json)$'; then
      echo "Release PR includes unexpected files" >&2
      exit 1
    fi
    route=release
    bump=current
  elif [[ -f CHANGELOG.md ]] && ! git rev-parse --verify --quiet "refs/tags/v$version" >/dev/null; then
    echo "Waiting for v$version to finish" >> "$GITHUB_STEP_SUMMARY"
    route=wait
  fi
fi
if [[ "$route" == prepare || "$route" == registry-preview ]]; then
  if [[ ! -f CHANGELOG.md ]]; then
    bump=current
  else
    if [[ "$route" == prepare ]] && ! git rev-parse --verify --quiet "refs/tags/v$version" >/dev/null; then
      echo "Complete v$version before preparing another release" >&2
      exit 1
    fi
    if [[ "$bump" == auto ]]; then
      bump=patch
      if git show origin/release/next:CHANGELOG.md 2>/dev/null | grep -q '^## v'; then
        prev=$(git show origin/release/next:CHANGELOG.md | head -1)
        if [[ "$prev" != "## v$version" ]]; then
          saved=$(git show origin/release/next:CHANGELOG.md | sed -n '3s/^<!-- bump: \([a-z]*\) -->$/\1/p')
          case "$saved" in minor|major) bump="$saved";; esac
        fi
      fi
    fi
  fi
fi
cli=""
if [[ "$route" == release ]]; then
  cli=$(node -p "require('./release.json').cli")
elif [[ "$route" == prepare || "$route" == registry-preview ]]; then
  cli=${CLI:-}
  if [[ -z "$cli" ]]; then
    cli=$(gh api repos/lorenzh/basset/releases --jq '[.[] | select(.draft == false and .prerelease == false)][0].tag_name // ""')
    cli=${cli#v}
  fi
  if [[ -z "$cli" && "$GITHUB_EVENT_NAME" == push ]]; then
    echo "Waiting for the first Basset CLI release" >> "$GITHUB_STEP_SUMMARY"
    route=wait
  fi
fi
if [[ "$route" != wait && "$route" != source-preview ]]; then
  [[ "$cli" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]
fi
printf 'cli=%s\n' "$cli" >> "$GITHUB_OUTPUT"
printf 'mode=%s\nbump=%s\n' "$route" "$bump" >> "$GITHUB_OUTPUT"

#!/usr/bin/env bash
# Run from this repository's root with two trusted public checkouts.
set -euo pipefail
engine=$(realpath "${1:?Built Basset checkout required}")
collie=$(realpath "${2:?Collie checkout required}")
revision=47361c4919bf2058933ab95be84e8bea7b29ea37
test "$(git -C "$collie" rev-parse HEAD)" = "$revision"
node tests/contract.mjs "$engine"

# Basset checks the event SHA of the candidate repository. Stage the reviewed
# public skill inside a new directory in that checkout, without a nested .git.
runner=$(mktemp -d)
project=$(mktemp -d ./basset-project.XXXXXXXX)
trap 'rm -rf -- "$runner"; if [[ -z "${GITHUB_OUTPUT:-}" ]]; then rm -rf -- "$project"; fi' EXIT
mkdir "$project/tests" "$project/skills" "$project/skills/collie-prose"
cp tests/project/basset.json "$project/"
cp tests/project/tests/{files,prose}.json "$project/tests/"
skill=$project/skills/collie-prose/SKILL.md
source_path=skills/development/collie-prose/SKILL.md
git -C "$collie" show "$revision:$source_path" > "$skill"
cmp "$skill" "$collie/$source_path"

head=$(git rev-parse HEAD)
check() {
  local scenario=$1 expected=$2 status=0
  shift 2
  local output="$runner/$scenario"
  env -i PATH="$PATH" HOME="$runner" TMPDIR="$runner" RUNNER_TEMP="$runner" \
    GITHUB_EVENT_NAME=pull_request GITHUB_WORKSPACE="$PWD" GITHUB_OUTPUT="$output" \
    REPO="$project" CANDIDATE_COMMIT="$head" PLAN_ONLY=true MODE=full SCOPE=all \
    "$@" node "$engine/scripts/project-action.mjs" || status=$?
  test "$status" = "$expected"
  if [[ "$expected" == 2 ]]; then
    test ! -s "$output"
    return
  fi
  test "$(wc -l < "$output")" = 5
  while IFS='=' read -r key file; do test -s "$file"; done < "$output"
  jq -e '.live == false and .sessions == 1 and .turns == 1' "$(sed -n 's/^plan=//p' "$output")" >/dev/null
  jq -e --argjson exit "$expected" '.exit == $exit and
    any(.rows[]; .id == "files" and .status == (if $exit == 0 then "pass" else "fail" end))' \
    "$(sed -n 's/^json=//p' "$output")" >/dev/null
}
check project 0
check main 0 GITHUB_EVENT_NAME=push GITHUB_REF=refs/heads/main GITHUB_SHA="$head" CANDIDATE_COMMIT=
check manual 0 GITHUB_EVENT_NAME=workflow_dispatch GITHUB_REF=refs/heads/main GITHUB_SHA="$head" CANDIDATE_COMMIT=
check sha 2 CANDIDATE_COMMIT=0000000000000000000000000000000000000000
check outside 2 REPO=../
check restore 2 BASELINE=untrusted.json
check live 2 PLAN_ONLY=false
cp "$skill" "$runner/skill"
printf 'Missing frontmatter\n' > "$skill"
check finding 1
cp "$runner/skill" "$skill"
cmp "$skill" "$collie/$source_path"
if [[ -n "${GITHUB_OUTPUT:-}" ]]; then
  printf 'repo=%s\n' "$project" >> "$GITHUB_OUTPUT"
fi
echo 'Verified the staged Collie project, five reports, a structure failure and four rejected inputs.'

# Check and release Basset Action

## Test without model sessions

Use Linux with Bash, Git, jq, Node.js 24.24.0 and npm. From this Action checkout, clone the public dependencies into two new directories. The smoke test needs no model credentials.

```sh
git clone https://github.com/lorenzh/basset.git engine
git -C engine checkout --detach 57ab7e873493b557fd40ef24dcfc1764440d1932
git clone https://github.com/lorenzh/collie.git collie
git -C collie checkout --detach 47361c4919bf2058933ab95be84e8bea7b29ea37
(cd engine && npm ci --ignore-scripts --no-audit --no-fund && npm run build)
bash tests/release.sh
bash tests/smoke.sh engine collie
```

The smoke test checks the interface against the integrated Action, stages one public Collie skill at the pinned revision and runs the actual Basset project checker. It checks all five files, a failed structure check and invalid requests. The GitHub `plan` job also runs the wrapper with a retired gate, requires rejection, runs it successfully on Collie, then downloads and compares every report. It never needs a login or a provider key. For manual checks select `main`.

## Change the source pin

Choose a reviewed Basset commit on its main branch. Update the full commit in `action.yml`, `release.json`, the reference checkout in `.github/workflows/checks.yml` and the documentation in one ordinary PR. Update the input and output checks if the interface changes. No npm release, download or CLI version lookup is involved. Keep the Action version in `release.json` at the last release until the release PR.

## Publish only after approval

1. On protected `main`, open **Release Basset Action**. The default `source-preview` verifies the source without creating a PR. An ordinary merge never prepares or publishes a release.
2. With release preparation authorized, choose `prepare`. The first project release must increment the major version from 0.3.0 to 1.0.0. Later `auto` increments the patch or preserves a pending minor or major selection. Allow GitHub Actions to create pull requests and reserve `release/next` for the bot.
3. Inspect the bot PR. It may change only `CHANGELOG.md` and `release.json`. Check the expected version, source pin and exact main base. If GitHub asks, [approve the workflow run](https://docs.github.com/en/actions/how-tos/write-workflows/choose-when-workflows-run/trigger-a-workflow) after review. Require the GitHub Actions `plan` check on the current PR head. A separate manual workflow does not satisfy this requirement. If main moves, refresh the PR through `prepare` and check it again.
4. **Squash-merging that PR publishes the Action.** Obtain explicit release approval first. The workflow rechecks the merge and source, then tags the verified commit and creates the GitHub release. Wait for completion before merging other changes. On a failure inspect the existing tag and release before any retry. Never move an existing tag.
5. Check the release and pin consumers to the reviewed merge commit. Marketplace publication requires separate approval. Follow the [GitHub publishing guide](https://docs.github.com/en/actions/how-tos/create-and-publish-actions/publish-in-github-marketplace) with the owner account.

If the release stops before tagging and main has advanced, rerunning the old release cannot publish the new head. Check the original workflow and confirm the tag and release are both absent. With maintainer approval, revert just the unreleased version and changelog through a reviewed PR. Then run `prepare` again from the current main. If a tag already exists, preserve it and verify its target before recovering the release.

Never approve or merge a release automatically. The source pin, Action release and npm distribution tags have independent lifecycles.

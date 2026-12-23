# Basset Skill Evaluation

Before the first npm release, supply a trusted absolute `cli-path` as shown in the [Collie integration test](.github/workflows/checks.yml). The npm example below requires the published package.

Plan or run [Basset](https://github.com/lorenzh/basset) evaluations on Linux. The action installs the [pinned CLI](release.json) in a temporary directory. By default it plans all cases for Claude without starting agents or requesting credentials.

```yaml
on: pull_request
permissions:
  contents: read
jobs:
  plan:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v7
        with:
          fetch-depth: 0
          persist-credentials: false
      - uses: lorenzh/basset-action@main
        with:
          scope: affected
          agents: claude,codex
          dry-run: 'true'
```

Pin the action to a reviewed commit in production. For changed or affected scopes, fetch the base revision and supply `base` on manual runs. Use `case` for one case such as `prose/1`. See [all inputs](action.yml).

Download the `skill-report` artifact for offline HTML and JSON. Later steps can use the `report` and `json` outputs. No private answer directory is uploaded.

For live evaluations, use trusted code and inputs on a trusted branch. Set `dry-run` to `'false'`, choose an agent and limit `max-runs`. Live sessions can spend model quota. Supply Claude credentials only through a secret mapped to `anthropic-api-key`. Custom ACP adapters need their own executable and credentials. Do not pass credentials to untrusted pull requests.

## Release checks

Push and pull request runs build the pinned CLI revision and test the packaged binary against Collie. The workflow downloads the uploaded artifact and compares both files byte for byte. To check the registry installation after publication, run **Test on Collie** manually with **registry** enabled.

## Release Basset Action

Use **Actions → Release Basset Action** on main. Action and CLI versions are independent.

- **source-preview** tests the current source pin on Collie. **registry-preview** checks a published CLI without opening a PR.
- Once the first [Basset CLI release](https://github.com/lorenzh/basset/releases) is available, run **prepare**. Later pushes to main automatically refresh `release/next`. Reserve this branch for the bot. Enable “Allow GitHub Actions to create and approve pull requests” with read-only default permissions.
- The workflow defaults to the latest stable CLI. You can specify an exact CLI version for a manual run. Review the pin again after any automatic refresh. The first action version is 0.1.0. Subsequent releases default to patch. Use **prepare** to select minor or major.
- Check the changelog, pin and CI. Squash-merge the release PR against the latest main and wait for tagging before merging other changes. The workflow never approves or merges the PR. It verifies the npm archive against the CLI release asset, checks the Collie report and tags the tested merge commit. Pin consumers to that commit.

No npm token is required. Marketplace listing is a separate manual decision.

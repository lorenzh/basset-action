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

Use **Actions → Release Basset Action** on main. Keep the action version separate from the CLI version.

1. **source-preview** tests the current source pin on Collie without npm publication. It ignores the CLI version and bump fields.
2. After [Basset](https://github.com/lorenzh/basset/releases) has released the CLI, select **registry-preview** and enter its exact version, such as `0.1.0`. Use **current** for the first action release and choose patch, minor or major thereafter.
3. **release** with the same inputs repeats verification before writing. It computes the digest from the CLI release asset, verifies the npm archive against it and checks the downloaded Collie report. It commits the tested pin, pushes the version commit and tag atomically and generates the GitHub release notes. The workflow needs permission to push the version commit to main.
4. Pin consumers to the tested commit. If only release notes failed after tagging, use current with the same CLI on the tagged commit. A conflicting tag stops the workflow.

Marketplace listing is a separate manual decision.

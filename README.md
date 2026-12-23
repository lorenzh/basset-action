# Basset Skill Evaluation

See which AI agent skills a pull request affects and how many evaluation calls to expect. Download an HTML report for review or use the JSON in another workflow step. [Collie](https://github.com/lorenzh/collie/blob/main/.github/workflows/checks.yml) uses this action to plan Claude and Codex evaluations.

## Plan a pull request

Save this workflow as `.github/workflows/skills.yml` in a repository with [Basset](https://github.com/lorenzh/basset) skills and evaluations. Planning runs on Linux without model credentials or agent calls.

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
      - uses: lorenzh/basset-action@483e63cb72d03990c7252004b8e9a5b7d3045fc5 # v0.1.0
        with:
          scope: affected
          agents: claude,codex
          dry-run: 'true'
```

Open the workflow run and download **skill-report**. Open `plan.html` in a browser or read `plan.json`. Zero planned cases can be correct for documentation changes. A plan describes coverage. Only live runs provide evidence of agent behavior.

## Choose coverage

| Input | Effect |
| --- | --- |
| `scope: all` | Plan the entire catalog (default). |
| `scope: changed` | Select skills changed since the base revision. |
| `scope: affected` | Include related skills. Fetch the base revision and set `base` on manual runs. |
| `scope: failed` | Retry failed cases from a local `baseline` run.json. |
| `case: prose/1` | Focus on a single case in a suite that defines it. |

The default agent is Claude. The example plans two agents. Use `adapters` for other Agent Client Protocol (ACP) clients. See [all inputs and outputs](action.yml).

## Run live evaluations

Set `dry-run: 'false'` only for trusted code on a trusted branch. Configure the agent executable and credentials on the runner. Limit model usage with `max-runs`. Pass Claude credentials from a repository secret through the `anthropic-api-key` input. Never expose credentials to untrusted pull requests.

Live reports contain `index.html` and `run.json`. The `report` and `json` outputs give local paths for later steps. The action uploads only these two files. Review report contents before sharing them.

## Installation and maintenance

The action installs the [pinned CLI](release.json) from npm in a temporary directory after verifying its SHA-512 digest. To use a trusted installation of the same version, supply an absolute `cli-path`. See [release and Marketplace instructions](RELEASING.md).

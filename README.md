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
      - uses: lorenzh/basset-action@f2d9b319f4fc654d857b7d785d115df2a68de2e5 # v0.2.1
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
| `case: collie-prose/1` | Focus on a single case in a suite that defines it. |

The default agent is Claude. The example plans two agents. Use `adapters` for other Agent Client Protocol (ACP) clients. See [all inputs and outputs](action.yml).

## Reuse results from main

| Input | Effect |
| --- | --- |
| `mode: incremental` | Reuse results from the baseline and evaluate the rest (default). |
| `mode: retry` | Retry failed cases from the baseline. |
| `mode: full` | Evaluate everything in scope. Only allowed on `workflow_dispatch`. |
| `cache-key` | Change this string to invalidate reused results, for example after a model update. |
| `baseline: latest-main` | Fetch `run.json` from the latest successful main run (default). Set a path to use your own file, or `''` for none. |

`latest-main` looks at the 20 most recent successful pushes and 20 most recent manual runs of the same workflow on `main` in the same repository. It takes the newest one whose artifact matches the `artifact` input and contains `run.json`, so keep that name stable across runs. It ignores pull request runs and keeps only `run.json`. The job needs these permissions, plus the `gh` CLI on self-hosted runners:

```yaml
permissions:
  actions: read
  contents: read
```

If no baseline is found, the action logs a warning. A dry run still produces a plan. A live incremental run uploads `plan.html` and `plan.json`, then fails with exit code 2 without calling an agent. Automatic runs with all cases selected also stop at the plan if every result needs replacing. To create the first baseline, start the workflow manually on `main` with `mode: full` and `dry-run: 'false'`.

## Run live evaluations

Set `dry-run: 'false'` only for trusted code on a trusted branch. The action rejects live runs on `pull_request` and `pull_request_target` and withholds the `anthropic-api-key` input there. Configure the agent executable and credentials on the runner. Limit model usage with `max-runs`. Pass Claude credentials from a repository secret through the `anthropic-api-key` input. Never expose credentials to untrusted pull requests.

Completed live reports contain `index.html` and `run.json`. The `report` and `json` outputs give local paths for later steps. The action uploads only these two files. Review report contents before sharing them.

## Installation and maintenance

The action installs the [pinned CLI](release.json) from npm in a temporary directory after verifying its SHA-512 digest. To use a trusted installation of the same version, supply an absolute `cli-path`. See [release and Marketplace instructions](RELEASING.md).

### Session limits and quality checks

With action v0.3.0 or later, set `timeout-seconds: 600` under `with` for longer builds. The default is 120 seconds per ACP session. Use a whole number from 1 to 3600. Each review and repeat gets a separate timer. This input leaves the GitHub job timeout and `max-runs` unchanged.

The optional `gate` input takes a trusted JSON policy path. It requires a release pinned to Basset 0.3.0 or later. A failed gate returns the CLI exit code and still exposes the HTML and JSON reports. Leave it empty with earlier releases.

Use `fixture-script` for a reviewed local fixture builder when a suite needs a prepared repository. Live execution is limited to manual runs on main. Planning only reads the script for its fingerprint. Do not select a builder supplied by an untrusted pull request.

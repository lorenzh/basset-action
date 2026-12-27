# Basset Skill Evaluation

Plan a Basset v1 project and check its files on a Linux runner. This composite Action delegates to a [pinned Basset revision](https://github.com/lorenzh/basset/tree/57ab7e873493b557fd40ef24dcfc1764440d1932). It builds the verifier from that source and uploads five structural reports. It starts no model sessions. Installation and artifact upload need network access.

## Moving from v0.3.0

This is a breaking change. Keep [v0.3.0](https://github.com/lorenzh/basset-action/tree/10f280c8bb687e0d7fc88330d2c4686c3c94f9dd) pinned while you [move your cases to project format 1](https://github.com/lorenzh/basset/blob/57ab7e873493b557fd40ef24dcfc1764440d1932/docs/guide.md). Old catalogs, snapshots and results cannot be reused. The npm tag `rc` does not select an Action revision.

**Migrate your quality policy before switching.** A passing structure check proves nothing about agent behavior. This Action rejects the old `gate` input. Keep any existing quality gate as a separate required job until you have tested its replacement.

| Previous workflow | v1 workflow |
| --- | --- |
| `cli-path`, `agents`, `adapters` | Select a project and optional profile. The Basset source revision is fixed in the wrapper. |
| `scope: changed` or `failed`, `mode: retry` | Use `affected` or `all` and `incremental` or `full`. Pull requests always get a full plan. |
| `cache-key`, `baseline: latest-main` | Omit the baseline for a fresh plan. Restoring evidence requires explicit approval and an independent digest. |
| `history`, `prices`, `max-runs`, `timeout-seconds`, `repetitions` | Express the supported session and budget settings in the project. Plan and review cost separately. |
| `review`, `fixture-script`, `anthropic-api-key`, `dry-run: false` | Remove live options and credentials. Only planning and structural checks run here. |
| `outputs.json` as the plan, artifact `skill-report` | Use `outputs.plan` for the forecast and `outputs.json` for results. The artifact defaults to `basset-project`. |

Nonempty retired inputs fail before planning, including `review: "false"`. Remove them entirely.

## Check a pull request

Start with a [v1 project](https://github.com/lorenzh/basset/blob/57ab7e873493b557fd40ef24dcfc1764440d1932/docs/projects.md) containing `basset.json` and at least one required structure case. Replace `REVIEWED_ACTION_SHA` below with the full 40-character commit of this wrapper that you reviewed. Do not use the example placeholder, a moving branch or a local Action from an untrusted pull request.

```yaml
name: Check skills
on: pull_request
permissions:
  contents: read
jobs:
  plan:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1 # v7
        with:
          ref: ${{ github.event.pull_request.head.sha }}
          fetch-depth: 0
          persist-credentials: false
      - uses: lorenzh/basset-action@REVIEWED_ACTION_SHA
        id: basset
        with:
          repo: .
          dry-run: "true"
          artifact: project-${{ github.run_attempt }}
      - name: Read the forecast
        env:
          PLAN: ${{ steps.basset.outputs.plan }}
        run: jq -e 'select(.live == false) | {sessions, turns}' "$PLAN"
```

Check out the exact PR head. The default merge checkout has a different SHA. A push, manual run or scheduled job on `main` must check out the event SHA. Other branches and events, including `pull_request_target` and `merge_group`, are unsupported. Use a clean, disposable workspace and no credentials. Keep project files safe for readers of your workflow artifacts.

## Inputs and outputs

| Input | Meaning |
| --- | --- |
| `repo` | Project directory relative to the workspace, default `.`. |
| `profile` | Optional project profile ID. |
| `mode`, `scope` | Default `incremental` and `affected`. Either `full` or `all` requests a full plan. |
| `case` | One case ID for incremental planning on main only. |
| `dry-run` | Must remain `true`. Mandatory structure checks still run. |
| `base` | Git revision to compare or exact approved prior commit for a restore. |
| `baseline`, `baseline-sha256`, `image-id`, `adapter-runtime`, `evaluator` | Optional [trusted restore](https://github.com/lorenzh/basset/blob/57ab7e873493b557fd40ef24dcfc1764440d1932/docs/ci.md). Supply all five on an incremental main job without a case filter. The file is relative to `runner.temp`. |
| `artifact` | Name for the upload. Choose a unique name per job and attempt. |

Each output is a local file path. The uploaded artifact contains exactly these files.

| Output | File | Contents |
| --- | --- | --- |
| `report` | `report.html` | Offline report |
| `json` | `result.json` | Structural findings, skipped cases and exit code |
| `plan` | `plan.json` | Forecast of sessions and turns |
| `junit` | `junit.xml` | Test results for CI |
| `events` | `events.ndjson` | Event stream |

A structural finding fails the step after producing reports. Invalid inputs and checkout mismatches can fail before any report exists. See [release and smoke tests](RELEASING.md).

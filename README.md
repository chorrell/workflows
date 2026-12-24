# workflows

Shared [reusable GitHub Actions workflows][reusable] for my repositories.
Each workflow is defined once here; projects call it with a short stub, so
updating an action happens in one place.

## Available workflows

| Workflow | Purpose | Inputs |
| --- | --- | --- |
| [`markdownlint.yml`](.github/workflows/markdownlint.yml) | Lint Markdown with markdownlint-cli2 | `globs` (default `**/*.md`) |
| [`shell-lint.yml`](.github/workflows/shell-lint.yml) | shellcheck and shfmt (two jobs) | `paths` (default: every file `shfmt -f .` finds), `shfmt-flags` (default `-i 2 -sr -ci`) |
| [`docker-publish.yml`](.github/workflows/docker-publish.yml) | Build and test a Docker image; on the default branch, push it to Docker Hub and GHCR with provenance attestations | `image-name`, `test-command` (required); `test-platforms`, `platforms`, `context`, `build-args`, `tags`, `publish` |
| [`zizmor.yml`](.github/workflows/zizmor.yml) | Audit the repository's GitHub Actions workflows with zizmor | none |
| [`pre-commit.yml`](.github/workflows/pre-commit.yml) | Run every hook in the caller's `.pre-commit-config.yaml` on all files, with prek | `skip` (comma-separated hook ids) |
| [`dependabot-automerge.yml`](.github/workflows/dependabot-automerge.yml) | Enable auto-merge on Dependabot PRs for the listed groups when every update is minor or patch | `dependency-group` (comma-separated; default `tooling`), `app-client-id`; secret `APP_PRIVATE_KEY` |
| [`terraform-plan-guard.yml`](.github/workflows/terraform-plan-guard.yml) | Required check for Dependabot PRs in repos that apply on merge: passes only when every HCP Terraform plan has no changes | `status-prefix` (default `Terraform Cloud/`), `timeout-minutes` (default 20) |
| [`scheduled-failure-issue.yml`](.github/workflows/scheduled-failure-issue.yml) | Open an issue assigned to the owner when a scheduled run fails; close it on the next scheduled success | `failed` (required), `assignee` (default: repository owner) |
| [`terraform-validate.yml`](.github/workflows/terraform-validate.yml) | `terraform fmt`, `init` (no backend), `validate` and `tflint` for one root module | `working-directory` (default `.`), `terraform-version` (default: the version in [`.github/terraform/Dockerfile`](.github/terraform/Dockerfile)), `terraform-version-file`, `tflint-version` (default: the version in [`.github/tflint/Dockerfile`](.github/tflint/Dockerfile)), `lockfile-readonly` (default `false`), `validate-env` (JSON object) |
| [`opentaco.yml`](.github/workflows/opentaco.yml) | Plan Terraform on PRs and apply on merge with OpenTaco, with state in Cloudflare R2 | `env`, `app-token-env`, `config-file`, `terraform-version`, `terraform-version-file`; secrets `R2_STATE_ACCESS_KEY_ID`, `R2_STATE_SECRET_ACCESS_KEY`, `R2_STATE_ENDPOINT` (required), `SECRET_ENV`, `APP_CLIENT_ID`, `APP_PRIVATE_KEY` |
| [`opentaco-drift.yml`](.github/workflows/opentaco-drift.yml) | Plan every OpenTaco project and open an issue for each one that has drifted | same as `opentaco.yml` |
| [`schedule-keepalive.yml`](.github/workflows/schedule-keepalive.yml) | Stop GitHub disabling scheduled workflows in a public repository after 60 days without activity | `workflows` (other workflow files to keep enabled) |

## Usage

Add a stub workflow to the calling repository. Triggers and `concurrency`
belong in the stub. Lint rules stay in the calling repository's own
`.markdownlint.yaml`.

```yaml
---
name: markdownlint

on:
  pull_request:
    branches:
      - main

permissions:
  contents: read

concurrency:
  group: ${{ github.workflow }}-${{ github.ref }}
  cancel-in-progress: ${{ github.event_name == 'pull_request' }}

jobs:
  markdownlint:
    uses: chorrell/workflows/.github/workflows/markdownlint.yml@v1
    # with:
    #   globs: "docs/**/*.md"
```

Callers of `shell-lint.yml` use the same pattern; its checks report as
`<job id> / shellcheck` and `<job id> / shfmt`:

```yaml
jobs:
  shell-lint:
    uses: chorrell/workflows/.github/workflows/shell-lint.yml@v1
    # with:
    #   paths: "scripts/*.sh tests/**/*.bats"
```

shellcheck and shfmt come from the SHA-pinned `taiki-e/install-action`,
which installs the newest version in its bundled, checksummed manifests, so
Dependabot's update of that action also upgrades the tools.

Callers of `docker-publish.yml` must grant the push job's permissions and pass
the Docker Hub secrets explicitly. GHCR uses `GITHUB_TOKEN`, so each GHCR
package must give the calling repository write access (Package settings →
Manage Actions access). Its checks report as `<job id> / test (<platform>)`
and `<job id> / push`:

```yaml
jobs:
  docker:
    permissions:
      contents: read
      packages: write
      id-token: write
      attestations: write
    uses: chorrell/workflows/.github/workflows/docker-publish.yml@v1
    with:
      image-name: pwgen
      test-command: docker run -i --rm "$IMAGE" -sycnB -1 25
    secrets:
      DOCKERHUB_USERNAME: ${{ secrets.DOCKERHUB_USERNAME }}
      DOCKERHUB_TOKEN: ${{ secrets.DOCKERHUB_TOKEN }}
```

### zizmor

Callers of `zizmor.yml` use the same stub pattern, triggered on
`pull_request` and on pushes to `main`. Its check reports as
`<job id> / zizmor`:

```yaml
jobs:
  zizmor:
    uses: chorrell/workflows/.github/workflows/zizmor.yml@v1
```

The zizmor version is the one pinned in the SHA-pinned
`zizmorcore/zizmor-action` release (its default `version: latest`), so
Dependabot's update of that action also upgrades zizmor.

zizmor requires hash pinning for every `uses:` by default. To call these
workflows by the `v1` tag, add `.github/zizmor.yml` to the calling repository:

```yaml
rules:
  unpinned-uses:
    config:
      policies:
        "chorrell/*": ref-pin
```

### terraform-validate

`terraform-validate.yml` checks one Terraform root module. Its check reports
as `<job id> / validate`. A repository with several roots calls it from a
matrix job, one root per entry. `validate-env` sets environment variables for
`terraform validate` only, for placeholder provider settings that validate
reads but never uses; don't pass secrets in it.

By default it installs the exact Terraform version tagged in this repository's
[`.github/terraform/Dockerfile`](.github/terraform/Dockerfile), read at the
commit the caller's `@v1` resolves to. The file is never built; it exists so
Dependabot's `docker` ecosystem bumps the version in the `tooling` group, and
the self-test runs the new version before it merges. Pass `terraform-version`
(for example `latest` or `~> 1.17`) to override it.

To keep the version in one file of the calling repository, pass
`terraform-version-file`, such as `.terraform-version`. The path is relative to
the repository root, and the file must hold one exact version, such as
`1.17.3`. The OpenTaco workflows have the same input, and mise, tenv and tfenv
can read the same file. If you also pass `terraform-version`, it has priority.

TFLint works the same way, from
[`.github/tflint/Dockerfile`](.github/tflint/Dockerfile), with
`tflint-version` (an exact release such as `v0.65.0`, or `latest`) to override
it. Every download is checked against that release's `checksums.txt`, which
`gh release verify-asset` first checks against the release's attestation, so
an explicit version must be an immutable TFLint release.

```yaml
jobs:
  terraform:
    uses: chorrell/workflows/.github/workflows/terraform-validate.yml@v1
    with:
      working-directory: terraform
      lockfile-readonly: true
      # validate-env: '{"GITHUB_APP_ID": "0"}'
```

A required check that should keep its name, such as `Terraform Validation`,
belongs on a gate job in the caller that `needs:` the call, because the
called job's check is always prefixed with the caller's job id.

### opentaco

`opentaco.yml` runs [OpenTaco](https://opentaco.dev) (formerly Digger) in
backendless mode: a PR gets a plan comment for each Terraform project it
changes, and merging the PR applies them. The calling repository keeps its
`digger.yml`, its state backend configuration, and its policies. Its check
reports as `<job id> / OpenTaco`.

```yaml
name: opentaco

on:
  pull_request:
    branches: ["main"]
    types: [opened, synchronize, reopened, closed]

permissions: {}

# One plan at a time per PR, and one apply at a time. Never cancel a running
# job: a cancelled apply can leave a stale state lock.
concurrency:
  group: ${{ github.event.action == 'closed' && 'opentaco-apply' || format('opentaco-pr-{0}', github.event.pull_request.number) }}
  cancel-in-progress: false

jobs:
  opentaco:
    permissions:
      contents: read
      issues: write
      pull-requests: write
      statuses: write
      # id-token: write  # only if a provider signs in with GitHub OIDC
    uses: chorrell/workflows/.github/workflows/opentaco.yml@v1
    with:
      env: |
        TF_VAR_zone_id=${{ vars.ZONE_ID }}
    secrets:
      R2_STATE_ACCESS_KEY_ID: ${{ secrets.R2_STATE_ACCESS_KEY_ID }}
      R2_STATE_SECRET_ACCESS_KEY: ${{ secrets.R2_STATE_SECRET_ACCESS_KEY }}
      R2_STATE_ENDPOINT: ${{ secrets.R2_STATE_ENDPOINT }}
      SECRET_ENV: |
        CLOUDFLARE_API_TOKEN=${{ secrets.CLOUDFLARE_TOKEN }}
```

- **`env` and `SECRET_ENV`** take one `NAME=value` per line. Values can't span
  lines, and an empty one fails the run, naming the variable. Put every secret
  in `SECRET_ENV`, where its value is masked in the logs. Comments aren't
  allowed inside either block.
- **Dependabot PRs** read only Dependabot secrets, so add each secret there
  too.
- **`app-token-env`** is for a repository whose Terraform manages GitHub
  repositories. It mints a token from the App in `APP_CLIENT_ID` and
  `APP_PRIVATE_KEY`, covering all the owner's repositories, and puts it in the
  variable you name, such as `TF_VAR_github_token`.
- **OIDC:** the token's `workflow_ref` claim names the calling workflow, and
  `job_workflow_ref` names this one. A trust rule on the caller's file name
  keeps working as long as the stub keeps that name.
- **Plan guards** get `conftest` on the `PATH`, `PLAN_GUARD_NO_CHANGES` (`true`
  on an open Dependabot PR, whose plan should be empty to auto-merge) and
  `PLAN_GUARD_SKIP` (`true` in drift detection). They can read the R2
  credentials from the usual `AWS_*` variables.

To keep a required check named `OpenTaco`, give the stub's job another id, such
as `run`, and add a gate job:

```yaml
  gate:
    name: OpenTaco
    needs: run
    if: ${{ always() }}
    runs-on: ubuntu-slim
    permissions: {}
    steps:
      - env:
          RESULT: ${{ needs.run.result }}
        run: test "$RESULT" = success
```

`plan-guard.sh` is on the `PATH` for `digger.yml` to run, after the plan step and
before the apply step:

```yaml
    plan:
      steps:
        - init
        - plan
        - run: plan-guard.sh "$DIGGER_PLANFILE"
    apply:
      steps:
        - init
        - run: plan-guard.sh --fresh
        - apply
```

It checks each plan against the calling repository's Conftest policies in
`policy/` (and `policy/data/`), and fails a Dependabot PR whose plan has changes.
Before an apply it also refuses empty state and backs the state up to `backups/`
in the same bucket. Its
[header](.github/actions/opentaco/bin/plan-guard.sh) has the details.

With that guard in place, the PR gets one summary comment with a row of counts
for each project, updated on every push and after the apply. Plan comments from
earlier pushes are marked outdated whether or not the guard is used.

`opentaco-drift.yml` takes the same inputs and secrets. It never applies. It
opens or updates one issue per drifted project, and fails if a project can't be
planned (OpenTaco alone only logs that and passes). In a public repository, add
`schedule-keepalive.yml` so the schedule survives 60 quiet days:

```yaml
name: opentaco-drift

on:
  schedule:
    - cron: "17 9 * * *"
  workflow_dispatch:

permissions: {}

# Not opentaco.yml's group, where a queued drift run could replace an apply
concurrency:
  group: opentaco-drift
  cancel-in-progress: false

jobs:
  keepalive:
    permissions:
      actions: write
    uses: chorrell/workflows/.github/workflows/schedule-keepalive.yml@v1
    # with:
    #   workflows: new-repos.yml

  drift:
    permissions:
      contents: read
      issues: write
    uses: chorrell/workflows/.github/workflows/opentaco-drift.yml@v1
    # with and secrets: as in opentaco.yml
```

Terraform's version comes from
[`.github/terraform/Dockerfile`](.github/terraform/Dockerfile), as in
`terraform-validate.yml`, so a bump there upgrades every caller's applies. Pass
`terraform-version-file` (refer to [terraform-validate](#terraform-validate)) or
`terraform-version` in both stubs to hold a repository back. With a file, add it
to `include_patterns` in `digger.yml`, so that a new version makes a plan. OpenTaco and Conftest are pinned, with checksums, in
[`.github/actions/opentaco/action.yml`](.github/actions/opentaco/action.yml).

### pre-commit and Dependabot auto-merge

`pre-commit.yml` runs the caller's hooks in CI, so a Dependabot bump to a hook
is tested before it merges. Its check reports as `<job id> / pre-commit`. It
runs the hooks with [prek](https://github.com/j178/prek), a drop-in pre-commit
replacement that reads the same config. The prek version comes from the
SHA-pinned `j178/prek-action` (`prek-version: latest-known`), so Dependabot's
update of that action also upgrades prek.

`dependabot-automerge.yml` enables auto-merge on a Dependabot PR when the PR
belongs to one of the groups in `dependency-group` (comma-separated) and every
update in it is minor or patch. GitHub
then squash-merges it once the required checks pass, so the repository needs a
required check that exercises the update (`pre-commit / pre-commit` for hooks).
Majors, other groups and security updates are left for review.

Put GitHub Actions and pre-commit hooks in one multi-ecosystem group named
`tooling` in `.github/dependabot.yml` (see this repository's), and keep
ecosystems that need review, such as uv or Docker images you build, out of it.

```yaml
name: dependabot-automerge

on:
  pull_request:

permissions:
  contents: read

jobs:
  dependabot-automerge:
    permissions:
      contents: write
      pull-requests: write
    uses: chorrell/workflows/.github/workflows/dependabot-automerge.yml@v1
```

To auto-merge other groups too, list them. Each group needs required checks
that exercise its updates (the test suite for library bumps, not just lint),
because the merge happens as soon as the required checks pass:

```yaml
    uses: chorrell/workflows/.github/workflows/dependabot-automerge.yml@v1
    with:
      dependency-group: tooling,monthly-batch
```

A merge made with `GITHUB_TOKEN` does not trigger `push` workflows. A
repository that publishes or deploys on pushes to `main` should not call this
workflow, or should pass a GitHub App to merge as: `app-client-id` and an
`APP_PRIVATE_KEY` *Dependabot* secret (Dependabot runs can't read Actions
secrets).

### terraform-plan-guard

In a repository whose HCP Terraform workspaces apply on merge, an auto-merged
Dependabot provider bump would apply without anyone reading the plan.
`terraform-plan-guard.yml` waits for the `Terraform Cloud/...` statuses on a
Dependabot PR and passes only when every workspace reports "Terraform plan has
no changes" or "Run not triggered". A plan with changes, or one that errors,
fails it. Make `terraform-plan-guard / guard` a required check, then add the
Terraform group to `dependency-group` in the auto-merge stub. Non-Dependabot
PRs skip the job, which satisfies the required check.

```yaml
name: terraform-plan-guard

on:
  pull_request:

permissions:
  contents: read

jobs:
  terraform-plan-guard:
    permissions:
      statuses: read
    uses: chorrell/workflows/.github/workflows/terraform-plan-guard.yml@v1
```

A Dependabot PR whose plan has changes is left with a failed check. Read the
plan in HCP Terraform, then merge it with the admin bypass.

### scheduled-failure-issue

GitHub sends scheduled-run notifications to whoever last changed the cron
line, alongside every other notification, so a failing nightly job is easy to
miss. `scheduled-failure-issue.yml` turns a failed scheduled run into an issue
titled `Scheduled run failing: <workflow name>`, assigned to the repository
owner. Further failures comment on that issue instead of opening another, and
the next scheduled run that succeeds closes it. Runs triggered by anything
other than `schedule` are ignored, so a successful manual run doesn't close a
real failure. Its check reports as `<job id> / issue`.

Add it as the last job of the scheduled workflow, needing every other job.
`!cancelled()` makes it run after a failure, and `needs.*.result` counts a
failure in any job, including one whose dependants were skipped:

```yaml
jobs:
  alert:
    needs: [build, publish]
    if: ${{ !cancelled() }}
    permissions:
      issues: write
    uses: chorrell/workflows/.github/workflows/scheduled-failure-issue.yml@v1
    with:
      failed: ${{ contains(needs.*.result, 'failure') }}
```

A workflow that fails before any job starts (for example, invalid YAML) never
reaches this job, so it can't open an issue.

## Versioning

Callers reference the moving major tag, `v1`. Releases are automated with
[release-please](https://github.com/googleapis/release-please-action):

1. Changes merge to `main` with conventional-commit titles (`feat:` for a new
   workflow or input, `fix:` for a fix).
2. release-please opens or updates a release PR with the next version and
   `CHANGELOG.md`.
3. Merging the release PR tags `vX.Y.Z`, publishes a GitHub Release, and moves
   `v1` to it.

To pin an exact version instead of following `v1`, use a release tag, for
example `@v1.2.0`. Breaking changes (renamed inputs, different defaults) are
committed as `feat!:` and released as `v2.0.0` under a new `v2` tag; `v1` stays
where it was.

Third-party actions used here are SHA-pinned and updated by Dependabot.

[reusable]: https://docs.github.com/en/actions/sharing-automations/reusing-workflows

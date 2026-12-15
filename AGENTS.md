# AGENTS.md

Shared reusable GitHub Actions workflows (`on: workflow_call`) for my repositories. Each workflow is defined once
here, and other repos call it with a short stub, so action updates happen in one place. See `README.md` for usage.

## Commands

```bash
# Run all hooks with prek (gitleaks, markdownlint, zizmor, whitespace/YAML checks)
prek run --all-files

# Audit workflows only
zizmor .github/
```

## Layout

```text
.github/workflows/markdownlint.yml   # Reusable: Markdown lint (input: globs)
.github/workflows/shell-lint.yml     # Reusable: shellcheck + shfmt (inputs: paths, shfmt-flags)
.github/workflows/docker-publish.yml # Reusable: Docker build/test, push to Docker Hub + GHCR with attestations
.github/workflows/zizmor.yml         # Reusable: zizmor audit of the caller's workflows
.github/workflows/pre-commit.yml     # Reusable: run the caller's pre-commit hooks on all files with prek (input: skip)
.github/workflows/dependabot-automerge.yml # Reusable: auto-merge minor/patch Dependabot PRs for listed groups
.github/workflows/terraform-validate.yml   # Reusable: terraform fmt/init/validate + tflint for one root module
.github/workflows/scheduled-failure-issue.yml # Reusable: open/close an issue when a scheduled run fails/recovers
.github/workflows/terraform-plan-guard.yml  # Reusable: required check that HCP Terraform plans on Dependabot PRs have no changes
.github/workflows/opentaco.yml       # Reusable: OpenTaco plan on PR, apply on merge, state in R2
.github/workflows/opentaco-drift.yml # Reusable: OpenTaco drift detection, opens an issue per drifted project
.github/workflows/schedule-keepalive.yml # Reusable: keep a public repo's scheduled workflows enabled
.github/actions/opentaco/            # Internal composite action behind both opentaco workflows; holds their pins
.github/workflows/ci.yml             # Self-test: calls the reusable workflows on this repo
.github/workflows/release.yml        # release-please: release PR, vX.Y.Z tags and Releases, moves the major tag
release-please-config.json           # release-please settings (simple release type, v-prefixed tags)
.release-please-manifest.json        # Current released version (updated by release PRs; don't edit by hand)
version.txt, CHANGELOG.md            # Maintained by release-please
.github/dependabot.yml               # Bumps SHA-pinned actions, pre-commit hooks, Terraform and TFLint in one `tooling` group
.github/terraform/Dockerfile         # Terraform version for terraform-validate.yml (never built; Dependabot bumps it)
.github/tflint/Dockerfile            # TFLint version for terraform-validate.yml (never built; Dependabot bumps it)
tests/fixtures/                      # Self-test inputs (example.sh for shell-lint, docker/ for docker-publish,
                                     # terraform/ for terraform-validate, opentaco/ for both opentaco workflows)
```

## Conventions

- **Reusable workflows own the job, callers own the triggers.** Keep `on:`, `concurrency` and caller-specific
  `permissions` out of the reusable files; they go in each caller's stub. `concurrency` in a called workflow
  collides with the caller's group, because `github.workflow` resolves to the caller's name.
- **Callers use the moving `v1` tag.** Any change on `main` reaches every caller once a release moves `v1`, so changes
  must stay backward compatible: add inputs with defaults, never rename or remove them. A breaking change must be
  marked as one (`feat!:` or a `BREAKING CHANGE:` footer) so release-please releases it as `v2.0.0` and leaves `v1`
  alone.
- **Pin third-party actions by full SHA** with a `# vX.Y.Z` comment; Dependabot updates them.
- **Per-repo config stays in the caller.** For example, markdownlint rules come from the caller's
  `.markdownlint.yaml`, because the reusable workflow checks out the calling repo.
- **Use `$/` for same-repo references** (`uses: $/.github/workflows/markdownlint.yml`), as zizmor's
  `self-repository` audit requires. actionlint does not support `$/` yet, so it is not used here; zizmor is the
  workflow linter.
- **Every new reusable workflow** gets a call from `ci.yml` and a row in the README table. Once that PR is
  merged, add its self-test checks (`<ci.yml job id> / <job name>`, exactly as `gh pr checks` reported them) to the
  `main-default` ruleset's required status checks. New checks are not required automatically, so a later change
  that breaks the workflow could otherwise merge. Don't add them before the merge: until `ci.yml` on `main` runs the
  job, every other open PR waits on a check it never reports.

## Git and Pull Requests

- All changes go through a pull request. Branch from `main` as `feature/<description>` or `fix/<description>`.
- Commit messages and PR titles use conventional commits (`feat: ...`, `fix: ...`, `ci: ...`, `docs: ...`). The
  squash-merged PR title becomes the commit release-please reads: `feat` is a minor release, `fix` a patch, and
  `docs`/`ci`/`chore` don't trigger a release.
- Keep PR descriptions brief: a few bullets or one paragraph on what changed and why. No AI attribution lines.
- PRs are squash-merged. Releases are automated by `release.yml` (release-please): after a releasable merge it opens or
  updates a `chore(main): release X.Y.Z` PR. Merging that PR tags `vX.Y.Z`, creates the GitHub Release and moves the
  major tag. Never move `v1` by hand, and don't merge the release PR without being asked.

## Gotchas

- `ubuntu-slim` runners have no Docker, so jobs that need it (`pre-commit` for Docker-based hooks, `docker-publish`)
  use `ubuntu-latest`. zizmor-action no longer needs Docker (it installs zizmor from a hash-locked wheel with pip).
- Callers that run zizmor need `.github/zizmor.yml` with a `"chorrell/*": ref-pin` policy, or zizmor rejects the
  `@v1` reference (its default policy requires hash pinning).
- A Dependabot bump of `diggerhq/digger` fails CI until `OPENTACO_SHA256` in `.github/actions/opentaco/action.yml` is
  updated by hand to the new release's `digger-cli-Linux-X64` checksum. The CLI version itself is read from the action
  pin's version comment. Conftest's version and checksum there aren't tracked by Dependabot at all.
- `opentaco.yml` and `opentaco-drift.yml` declare no `permissions`, so their jobs get what the caller's job grants.
  Declaring `id-token: write`, which only OIDC callers need, would make every other caller's run fail to start.
- `bin/opentaco-comments.sh` finds OpenTaco's plan comments by the text `Digger run report at`, which is hardcoded in
  OpenTaco. If a version bump changes it, old plans stop being hidden, and nothing fails.
- `bin/plan-guard.sh` posts the summary comment itself, after the first project, because OpenTaco runs the guard before
  it comments the plan. Posting it only at the end would put it below the plans.
- The self-test never runs OpenTaco's apply: `ci.yml` doesn't trigger on `closed`. Check changes that affect applies
  in a calling repository.

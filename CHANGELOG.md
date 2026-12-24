# Changelog

## [1.11.0](https://github.com/chorrell/workflows/compare/v1.10.0...v1.11.0) (2026-12-24)


### Features

* **terraform:** read the Terraform version from a file in the caller ([#35](https://github.com/chorrell/workflows/issues/35)) ([8988af7](https://github.com/chorrell/workflows/commit/8988af7fbda337407813bd749460eb13fe9ebc92))

## [1.10.0](https://github.com/chorrell/workflows/compare/v1.9.0...v1.10.0) (2026-12-15)


### Features

* **opentaco:** share the plan guard and summarize plans in one PR comment ([#33](https://github.com/chorrell/workflows/issues/33)) ([b21f247](https://github.com/chorrell/workflows/commit/b21f2472e561f4881286b6dec85cd5fa19d961ea))

## [1.9.0](https://github.com/chorrell/workflows/compare/v1.8.0...v1.9.0) (2026-12-15)


### Features

* add reusable OpenTaco plan/apply and drift workflows ([#31](https://github.com/chorrell/workflows/issues/31)) ([9cff2a6](https://github.com/chorrell/workflows/commit/9cff2a6126dcacf9c51a47e4995e5394bdb3f8fe))

## [1.8.0](https://github.com/chorrell/workflows/compare/v1.7.0...v1.8.0) (2026-12-01)


### Features

* add terraform-plan-guard for auto-merged Dependabot PRs ([#29](https://github.com/chorrell/workflows/issues/29)) ([af7785f](https://github.com/chorrell/workflows/commit/af7785fbbe402909267a33c7ea65a337e3d1c891))

## [1.7.0](https://github.com/chorrell/workflows/compare/v1.6.0...v1.7.0) (2026-12-01)


### Features

* let dependabot-automerge accept a comma-separated list of groups ([#27](https://github.com/chorrell/workflows/issues/27)) ([cec4a8f](https://github.com/chorrell/workflows/commit/cec4a8f7e9c3fa063c3f4108d28ca96f5f406d05))

## [1.6.0](https://github.com/chorrell/workflows/compare/v1.5.3...v1.6.0) (2026-11-02)


### Features

* add scheduled-failure-issue workflow to alert on failed scheduled runs ([#25](https://github.com/chorrell/workflows/issues/25)) ([4435f01](https://github.com/chorrell/workflows/commit/4435f0196f3733828e09c544c10181c740c328ea))

## [1.5.3](https://github.com/chorrell/workflows/compare/v1.5.2...v1.5.3) (2026-11-02)


### Bug Fixes

* take terraform-validate's TFLint version from a Dependabot-bumped pin ([#22](https://github.com/chorrell/workflows/issues/22)) ([4ed3c99](https://github.com/chorrell/workflows/commit/4ed3c9972cc90351f62ab48f11908436adc21bbf))

## [1.5.2](https://github.com/chorrell/workflows/compare/v1.5.1...v1.5.2) (2026-11-02)


### Bug Fixes

* take terraform-validate's Terraform version from a Dependabot-bumped pin ([#21](https://github.com/chorrell/workflows/issues/21)) ([913fe08](https://github.com/chorrell/workflows/commit/913fe08ffc659c692168524274a9fd4a3d52663f))

## [1.5.1](https://github.com/chorrell/workflows/compare/v1.5.0...v1.5.1) (2026-11-01)


### Bug Fixes

* run zizmor on ubuntu-slim now that zizmor-action doesn't need Docker ([#19](https://github.com/chorrell/workflows/issues/19)) ([311d85c](https://github.com/chorrell/workflows/commit/311d85c5ea19337262ccd25491829e477954ee6c))

## [1.5.0](https://github.com/chorrell/workflows/compare/v1.4.2...v1.5.0) (2026-11-01)


### Features

* add reusable terraform-validate workflow ([#15](https://github.com/chorrell/workflows/issues/15)) ([9694028](https://github.com/chorrell/workflows/commit/9694028bf8476963cf196ff550fa9140471cbae2))

## [1.4.2](https://github.com/chorrell/workflows/compare/v1.4.1...v1.4.2) (2026-11-01)


### Bug Fixes

* take zizmor, shellcheck and shfmt versions from pinned actions ([#16](https://github.com/chorrell/workflows/issues/16)) ([1470e62](https://github.com/chorrell/workflows/commit/1470e62b1217762ef71110b732b7652bd47c42ad))

## [1.4.1](https://github.com/chorrell/workflows/compare/v1.4.0...v1.4.1) (2026-11-01)


### Bug Fixes

* merge directly when auto-merge can't be enabled on a ready PR ([#13](https://github.com/chorrell/workflows/issues/13)) ([80f4eb9](https://github.com/chorrell/workflows/commit/80f4eb96cbfeeee32e98a5cd9ee9e83efb3ff285))

## [1.4.0](https://github.com/chorrell/workflows/compare/v1.3.0...v1.4.0) (2026-11-01)


### Features

* add reusable pre-commit and dependabot-automerge workflows ([#10](https://github.com/chorrell/workflows/issues/10)) ([6b5fc89](https://github.com/chorrell/workflows/commit/6b5fc89dd064675642f3a0c6ffa6893a9490908d))

## [1.3.0](https://github.com/chorrell/workflows/compare/v1.2.0...v1.3.0) (2026-10-18)


### Features

* add reusable zizmor workflow ([#6](https://github.com/chorrell/workflows/issues/6)) ([3910baf](https://github.com/chorrell/workflows/commit/3910baf5ac20551ba07fdf7741cb2b41bfa0d339))

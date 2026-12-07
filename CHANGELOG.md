# Changelog

All notable changes to this project are documented here. The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project uses [Semantic Versioning](https://semver.org/).

Versions before 0.6.0 were developed privately and never published.

## [Unreleased]

## [0.6.0] - 2026-12-07

First public release.

### Modules

`kms`, `s3`, `secret`, `dynamodb`, `ecs-service`, `lambda`, `static-site`, `waf`, `hosted-zone` and `ctx`. See the [README](README.md#modules) for each module's guarantees.

### Changed

- `secret` and `dynamodb` create their keys through the new `kms` module, using `moved` blocks so keys are not replaced. Key policies are updated in place: statement Sids change, `secret` keys gain an explicit deny, and the `secret` admin no longer holds `kms:*` ([ADR-0007](docs/adr/0007-unified-kms-module.md)).
- The AWS provider constraint in every module changed from the exact pin `6.66.0` to `>= 6.0, < 7.0` ([ADR-0006](docs/adr/0006-provider-version-ranges-in-modules.md)).
- `ctx` no longer exposes outputs specific to one environment (`telegram_*`, `mt5_*`). Read them through `module.ctx.all.<name>`.

### Added

- `kms` module: customer-managed key with rotation and a deny-by-default key policy, used only through the services you name.
- Input validation:
  - `ctx`: `state_bucket` and `state_key`
  - `ecs-service`: `load_balancer.target_group_arn` and `observability.amp_workspace_arn`
  - `static-site`: domain names, `zone_id` and `not_found_page`
  - `waf`: name, environment, ARNs, path prefix, header names, rate-limit range and log retention values
  - `hosted-zone`: zone name
- Native `terraform test` suites for every module. They run offline against `mock_provider` and assert each module's security guarantees and every validation rule.
- A runnable example for every module, under `examples/`.
- CI:
  - fmt, validate, tflint, tests and a terraform-docs drift check
  - Checkov and Trivy, with results in code scanning
  - actionlint
  - OpenSSF Scorecard
  - signed-tag releases
- Architecture decision records 0001–0006, plus SECURITY, CONTRIBUTING and governance files.

# Changelog

All notable changes to this project are documented here. The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project uses [Semantic Versioning](https://semver.org/).

## [Unreleased]

## [0.1.1] - 2026-12-17

### Fixed

- `s3`, `kms`, `secret` and `dynamodb` now exempt the admin permission set when IAM Identity Center runs in `us-east-1`, where role paths have no region segment. Existing consumers see an in-place policy update ([ADR-0008](docs/adr/0008-match-sso-role-paths-without-region.md)).

## [0.1.0] - 2026-12-07

Initial release.

### Added

- Modules: `kms`, `s3`, `secret`, `dynamodb`, `ecs-service`, `lambda`, `static-site`, `waf`, `hosted-zone` and `ctx`. See the [README](README.md#modules) for each module's guarantees.
- Deny-by-default resource and key policies, with an SSO permission set as the admin exemption ([ADR-0001](docs/adr/0001-deny-by-default-resource-policies.md), [ADR-0002](docs/adr/0002-sso-permission-set-admin-exemption.md)).
- A dedicated customer-managed key per secret and table, created through the shared `kms` module ([ADR-0003](docs/adr/0003-dedicated-cmk-per-resource.md), [ADR-0007](docs/adr/0007-unified-kms-module.md)).
- AWS provider version ranges (`>= 6.0, < 7.0`) in every module ([ADR-0006](docs/adr/0006-provider-version-ranges-in-modules.md)).
- Native `terraform test` suites for every module. They run offline against `mock_provider` and assert each module's security guarantees and every validation rule.
- A runnable example for every module, in `examples/`.
- CI:
  - fmt, validate, tflint, tests and a terraform-docs drift check
  - Checkov and Trivy, with results in code scanning
  - actionlint
  - OpenSSF Scorecard
  - signed-tag releases
- Architecture decision records 0001–0007, plus SECURITY, CONTRIBUTING and governance files.

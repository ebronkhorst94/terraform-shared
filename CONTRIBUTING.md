# Contributing

## Prerequisites

* Terraform >= 1.15.5
* [tflint](https://github.com/terraform-linters/tflint), [terraform-docs](https://terraform-docs.io), [pre-commit](https://pre-commit.com), [gitleaks](https://github.com/gitleaks/gitleaks)
* Optional: [checkov](https://www.checkov.io) and [trivy](https://trivy.dev) to run the policy scans locally

```bash
pre-commit install
```

## Workflow

1. Branch from `main` (`feature/…`, `task/…` or `bugfix/…`).
2. Make the change. Any change to a resource argument, default or policy statement that would alter a plan for existing consumers needs an ADR in `docs/adr/`.
3. Run the checks:

   ```bash
   terraform fmt -recursive
   for m in */versions.tf; do (cd "$(dirname "$m")" && terraform init -backend=false -input=false >/dev/null && terraform validate && terraform test); done
   tflint --init && tflint --recursive --config "$PWD/.tflint.hcl"
   for m in */versions.tf; do [ "$m" = examples/versions.tf ] || terraform-docs --config .terraform-docs.yml "$(dirname "$m")"; done
   docker run --rm -v "$PWD:/src" -w /src ghcr.io/bridgecrewio/checkov:3.4.14 -d . --config-file .checkov.yml
   trivy config --config trivy.yaml .
   ```

4. Open a pull request. `main` only accepts squash merges of PRs whose `ci-ok` check is green.

## Commits

* [Conventional Commits](https://www.conventionalcommits.org): `feat(s3): …`, `fix(secret): …`, `docs: …`, `ci: …`.
* Commits must be signed (SSH or GPG). Unsigned commits are rejected by the `main` ruleset.

## Tests

Each module has `tests/<module>.tftest.hcl`. These tests run `terraform plan` against `mock_provider "aws"`, so they need no AWS credentials. Add an assertion for every security property a change introduces, and a negative test (`expect_failures`) for every new `validation` block.

## Policy-scan exceptions

Checkov exceptions are written inline on the resource as `# checkov:skip=<ID>:<justification>`. Every skip needs a concrete reason. "Not needed" is not enough.

## Releases

Maintainers update `CHANGELOG.md`, then push a signed annotated tag (`git tag -s vX.Y.Z`). The `release` workflow verifies the signature and publishes the GitHub Release.

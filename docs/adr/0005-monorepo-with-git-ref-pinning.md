---
status: accepted
date: 2026-12-07
---

# Monorepo consumed by git ref

## Context and problem statement

The modules share conventions (admin exemption, deny-by-default, tagging, naming) and are usually changed together. How should they be stored and versioned?

## Considered options

1. One repository per module, published to the Terraform Registry (`terraform-aws-<name>`).
2. A monorepo with one semver tag for the whole repository, consumed with `git::https://...//<module>?ref=vX.Y.Z`.
3. A monorepo with per-module tags (`s3/v1.2.0`).

## Decision outcome

Chosen option: **2**.

### Consequences

* Good: a change to a shared convention ships in one PR, one CI run and one release.
* Good: a consumer pins one ref and gets a set of modules tested together.
* Good: CI, policy scanning and repository protections are configured once.
* Bad: not discoverable on the Terraform Registry, which requires one module per repository.
* Bad: a release bumps every module's ref, even those that did not change. The CHANGELOG lists changes per module.
* Neutral: Terraform downloads the whole repository for each `module` block. The repository is small, so this is acceptable.

Release tags are signed, cannot be moved or deleted (repository ruleset), and each one is published as a GitHub Release with notes from the CHANGELOG.

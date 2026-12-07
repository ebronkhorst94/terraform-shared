---
status: accepted
date: 2026-12-07
---

# Provider version ranges in modules

## Context and problem statement

Before 0.6.0, modules pinned the AWS provider exactly (`version = "6.66.0"`). Terraform resolves one provider version per root module, so a root using two modules with different exact pins, or its own different pin, cannot initialise. Where should exact versions live?

## Decision outcome

Modules declare a compatible range: `aws >= 6.0, < 7.0`, with `required_version = ">= 1.15.5"`. Exact pins live only in root configurations: `examples/` (which Dependabot keeps updated) and consumer roots, whose `.terraform.lock.hcl` records the resolved version and checksums. Module directories don't commit lock files.

### Consequences

* Good: consumers can upgrade the provider within a major version without waiting for a module release.
* Good: CI tests modules against the newest provider in the range, so incompatibilities show up early.
* Bad: a minor provider release can change behaviour under a module without a module release. Consumers' lock files decide when they pick it up.
* Neutral: the next AWS provider major version needs a deliberate module release that widens or moves the range.

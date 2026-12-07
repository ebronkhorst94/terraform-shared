---
status: accepted
date: 2026-12-07
---

# Secret values managed out of band

## Context and problem statement

Terraform state stores every attribute in plain text, including `secret_string`. Anyone who can read the state bucket, or a plan output in CI logs, can read the secret. Should modules manage secret values?

## Considered options

1. Manage the value in Terraform from a variable.
2. Generate the value in Terraform (`random_password`).
3. Terraform owns the container and its policy; the value is written out of band.

## Decision outcome

Chosen option: **3**. The `secret` module creates the secret, its CMK and its policies. On the first apply it writes a non-sensitive `placeholder_value` as version 1, so the secret is never versionless. A versionless secret makes consumers such as ECS fail with an unclear error. After that, the module ignores changes to the value (`lifecycle { ignore_changes }`), and operators set the real value with `aws secretsmanager put-secret-value`.

### Consequences

* Good: real secret values never appear in state, plans or CI logs.
* Good: rotation (manual or Lambda-based) doesn't fight with Terraform.
* Bad: a fresh environment needs a manual step after the first apply. Until then, consumers read the placeholder.
* Bad: drift in the value is invisible to Terraform by design.

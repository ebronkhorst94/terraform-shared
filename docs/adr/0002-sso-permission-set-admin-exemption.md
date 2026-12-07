---
status: accepted
date: 2026-12-07
---

# SSO permission set as the admin exemption

## Context and problem statement

Deny-by-default policies ([ADR-0001](0001-deny-by-default-resource-policies.md)) need at least one principal that can always manage the resource. Otherwise a bad policy change can lock everyone out, including Terraform. Which principal should be exempt, and how should it be identified?

## Decision drivers

* Must survive role re-creation. IAM Identity Center re-creates its roles with a random suffix.
* Must not depend on a specific account, region or Identity Center instance.
* Consumers who don't use the default permission set name must be able to change it.

## Considered options

1. The account root principal (`arn:aws:iam::<account>:root`).
2. A fixed IAM role ARN passed by the consumer.
3. An IAM Identity Center permission set name, matched by ARN pattern.

## Decision outcome

Chosen option: **3**. Each module takes `admin_role_name` (default `SAML_FullAccess`) and matches it with

```
arn:aws:iam::<account_id>:role/aws-reserved/sso.amazonaws.com/*/AWSReservedSSO_<admin_role_name>_*
```

using `ArnLike` on `aws:PrincipalArn`. The pattern is limited to the caller's own account. Validation rejects wildcards in `admin_role_name` (`^[\w+=,.@-]{1,32}$`), so the pattern cannot be widened by mistake. Non-SSO automation (for example a CI apply role) is added through `admin_principal_arns`, which receives the same exemption.

### Consequences

* Good: the human admin path survives Identity Center role rotation.
* Good: Terraform runs as the same permission set locally, so plans never lock out the deploy principal.
* Bad: the default `SAML_FullAccess` is a naming convention. Consumers whose admin permission set has a different name **must** set `admin_role_name`. If they don't, nobody is exempt except the principals they add explicitly, and the first apply can lock them out.
* Bad: the root principal is deliberately not delegated in KMS key policies ([ADR-0003](0003-dedicated-cmk-per-resource.md)). Losing the permission set means recovering through AWS Support.

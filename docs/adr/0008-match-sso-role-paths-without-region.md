---
status: accepted
date: 2026-12-17
---

# Match SSO role paths without a region

## Context and problem statement

[ADR-0002](0002-sso-permission-set-admin-exemption.md) exempts the admin permission set with a single ARN pattern that requires a segment between `sso.amazonaws.com/` and the role name. IAM Identity Center puts its region there, except when it runs in `us-east-1`, where the segment is absent:

```
role/aws-reserved/sso.amazonaws.com/eu-west-2/AWSReservedSSO_<name>_<suffix>
role/aws-reserved/sso.amazonaws.com/AWSReservedSSO_<name>_<suffix>
```

In accounts whose Identity Center is in `us-east-1`, the admin role was not exempt from the deny and the first apply could lock it out. How should both paths be matched?

## Considered options

1. Have those consumers pass the role through `admin_principal_arns`.
2. Widen the pattern to `sso.amazonaws.com*/AWSReservedSSO_<name>_*`.
3. Match two patterns, one for each path.

## Decision outcome

Chosen option: **3**. `s3`, `kms`, `secret` and `dynamodb` match the permission set with and without the region segment. Option 1 fails as a lockout when forgotten. Option 2 is shorter but hides why the wildcard is there.

### Consequences

* Good: the admin exemption no longer depends on the Identity Center region, as ADR-0002 intended.
* Good: access is not widened to other principals. Only IAM Identity Center can create roles under `aws-reserved/sso.amazonaws.com/`, and the permission set name must still match.
* Bad: existing consumers see an **in-place update of the resource and key policies** when they move to this version.

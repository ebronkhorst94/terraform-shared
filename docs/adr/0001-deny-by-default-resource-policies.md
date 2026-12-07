---
status: accepted
date: 2026-12-07
---

# Deny-by-default resource policies

## Context and problem statement

In AWS, a same-account principal can reach a resource if either its identity policy or the resource policy allows it. Most accounts accumulate broad roles over time (`s3:*`, `AdministratorAccess`, CI roles). If a resource policy only adds grants, then anyone holding one of those roles can read every bucket, secret and table. How should modules make access explicit and reviewable at the resource itself?

## Decision drivers

* Access to data should be visible in one place: the module call.
* A broad identity policy alone should never be enough to reach data.
* Humans need a guaranteed recovery path.
* AWS service principals (log delivery, CloudFront, DynamoDB) must keep working.

## Considered options

1. Allow-only resource policies, relying on identity policies for restriction.
2. Deny-by-default resource policies with explicit allow-lists.
3. Service control policies or permission boundaries at the organisation level.

## Decision outcome

Chosen option: **2**. Each module's resource policy begins with an explicit `Deny` on all actions for every principal whose `aws:PrincipalArn` is not in the module's allow-list (`allowed_principal_arns`, `reader_principal_arns` and so on). The admin permission set ([ADR-0002](0002-sso-permission-set-admin-exemption.md)) is always on that list. AWS service principals are excluded from the deny with `aws:PrincipalIsAWSService`, and receive only what the caller grants in `policy_json`. Where it applies, a second deny statement rejects requests made without TLS.

Caller-supplied statements are merged with `source_policy_documents`. Any statement that reuses a module Sid is dropped, so a caller cannot replace the deny.

### Consequences

* Good: a compromised broad role cannot read data it was not granted at the resource.
* Good: reviewers can see who has access by reading the module inputs.
* Bad: every consumer principal must be listed. Forgetting one shows up as `AccessDenied` at runtime, not at plan time.
* Bad: exempt principals are not limited to the actions in `policy_json`, because their identity policies still apply. The deny decides who can reach the resource at all, not exactly what each principal can do.
* Neutral: the account root user can always delete a bucket policy, which is the last-resort recovery path for S3.

## More information

Option 3 complements this decision rather than replacing it: SCPs cannot express per-resource allow-lists.

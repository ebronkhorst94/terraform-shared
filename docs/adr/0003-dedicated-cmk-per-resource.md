---
status: accepted
date: 2026-12-07
---

# Dedicated customer-managed KMS key per resource

## Context and problem statement

Secrets and DynamoDB tables hold the most sensitive data the modules manage. AWS-managed keys (`aws/secretsmanager`, `aws/dynamodb`) cannot carry a custom key policy, so anyone with decrypt rights through the service can read them. One shared CMK per account fixes that, but makes every grant on the key apply to every resource it encrypts. What is the right encryption boundary?

## Decision drivers

* Blast radius: a mistaken grant should expose one resource, not all of them.
* The key policy should match the resource policy, so access is defined in one place.
* Cost and quota: each key costs about $1/month plus request charges.

## Considered options

1. AWS-managed keys.
2. One shared CMK per account or environment.
3. A dedicated CMK per resource, with an opt-out to a shared key.

## Decision outcome

Chosen option: **3**. `secret` and `dynamodb` each create a key through the shared [`kms`](../../kms) module ([ADR-0007](0007-unified-kms-module.md)) (`alias/secret/<name>`, `alias/dynamodb/<name>`) with annual rotation. The key policy grants:

* the admin permission set `kms:*` (key management);
* readers and writers only the key-use actions they need (decrypt, and for writers data-key generation), and only through the owning service (`kms:ViaService`) in the caller's account;
* nobody else anything. The account root is deliberately not delegated, so IAM identity policies cannot widen access to the key.

`secret` can instead use a caller-provided key (`create_kms_key = false`), for cases where a key per secret is too expensive.

### Consequences

* Good: compromise or misconfiguration of one key policy affects one resource.
* Good: readers need no KMS permissions in their own identity policies.
* Good: CloudTrail decrypt events identify which resource was accessed.
* Bad: about $1/month per key. At hundreds of secrets, use a shared key instead.
* Bad: no root delegation means that if the admin permission set is lost, recovering the key needs AWS Support.
* Neutral: S3 accepts a caller-provided key (`kms_key_arn`) and defaults to SSE-S3, because bucket access is already gated by the deny-by-default bucket policy. Static-site buckets serve public content through CloudFront and use SSE-S3.

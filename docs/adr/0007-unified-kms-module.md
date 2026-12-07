---
status: accepted
date: 2026-12-07
---

# Unified KMS module

## Context and problem statement

`secret` and `dynamodb` each built their own customer-managed key and key policy, and the two policies had drifted apart:

* `secret` relied on implicit deny and gave the admin permission set `kms:*`.
* `dynamodb` used explicit admin actions, scoped admin use to `kms:ViaService`, and added an explicit `Deny` for every principal outside the allow-list.

Any new module needing a key would have added a third variant. How should key creation and key policy be shared?

## Considered options

1. Keep inline keys per module.
2. A `kms` module that owns only the key and alias. Callers pass the full key policy.
3. A `kms` module that owns the key, the alias and a single deny-by-default key policy. Callers pass principals and the services the key may be used through.

## Decision outcome

Chosen option: **3**. The `kms` module generalises the stricter `dynamodb` policy:

* **Admin:** manages the key, and may use it and `CreateGrant` only through `via_services`.
* **`user_principal_arns`:** encrypt and decrypt through `via_services`, from this account.
* **`decrypt_principal_arns`:** `Decrypt` and `DescribeKey` only. Cross-account access is opt-in with `allow_cross_account_decrypt`, which `secret` sets for its cross-account readers.
* **`service_principals`:** describe, get and list only.
* **Everyone else:** an explicit `Deny` on every cryptographic operation.

`secret` and `dynamodb` call the module and use `moved` blocks, so their existing keys and aliases change address but are not replaced.

### Consequences

* Good: one key policy to review, test and scan; new modules get the same model for free.
* Good: `secret` keys gain an explicit `Deny`, and the admin loses direct use of the key outside Secrets Manager. The admin keeps key management, and keeps writing and reading values through Secrets Manager.
* Bad: existing `secret` and `dynamodb` consumers see an **in-place update of the key policy** when they move to this version, because statement Sids and the `secret` admin grants change. Keys, aliases and data are untouched.
* Neutral: `s3` still accepts `kms_key_arn` and defaults to SSE-S3. Callers wanting SSE-KMS create a key with this module.

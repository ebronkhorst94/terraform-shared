# secret

Secrets Manager secret with a deny-by-default resource policy. The module owns the container and the access model; the value is set out-of-band.

## Naming

The module prefixes every secret with `/secret/`, so `name = "example-app"` creates `/secret/example-app`. Pass the bare name — a leading `/` or a repeated `secret/` is rejected rather than silently doubled. The prefix keeps console and CLI listings grouped and lets IAM policies scope to `/secret/*` in one statement.

## Access model

| Principal | Access |
| --------- | ------ |
| `AWSReservedSSO_<admin_role_name>_*` role (default `SAML_FullAccess`) | Full management of the secret and its value. Also the Terraform deploy role. |
| IAM principals in `reader_principal_arns` | `GetSecretValue` and `DescribeSecret`, and exempt from the deny. |
| IAM principals in `allowed_principal_arns` | Exempt from the deny, granted nothing by the module. Access comes from `policy_json` and their identity policies. |
| AWS service principals | Only what `policy_json` grants. |
| Everyone else, including same-account roles with `secretsmanager:*` | Explicitly denied. |

There is no TLS-only statement — the Secrets Manager API is HTTPS-only.

### Admin principal

`admin_role_name` is the name of an IAM Identity Center permission set, default `SAML_FullAccess`. The module matches it as the role ARN pattern `arn:aws:iam::<account_id>:role/aws-reserved/sso.amazonaws.com/AWSReservedSSO_<admin_role_name>_*` (and the same path with a region segment, see [ADR-0008](../docs/adr/0008-match-sso-role-paths-without-region.md)) and exempts that role from every deny on the secret and its key policy. Consumers that do not use a `SAML_FullAccess` permission set must set `admin_role_name` to their own admin permission set (and list any CI deploy roles in `admin_principal_arns`), or the deploy role is locked out. The rationale is recorded in ADR [`docs/adr/0002-sso-permission-set-admin-exemption.md`](../docs/adr/0002-sso-permission-set-admin-exemption.md).

## Encryption

By default (`create_kms_key = true`) each secret gets its own customer-managed key from the shared [`kms`](../kms) module, aliased `alias/secret/<name>` (characters outside `[a-zA-Z0-9/_-]` become `-`), with annual rotation. The key policy mirrors the secret policy:

| Principal | Key access |
| --------- | ---------- |
| `AWSReservedSSO_<admin_role_name>_*` role | Key administration (policy, rotation, aliases, tags, enable/disable, deletion). `Decrypt`, `Encrypt`, `GenerateDataKey*`, `ReEncrypt*`, `DescribeKey` and `CreateGrant` only through Secrets Manager in the key's region, which is how it writes secret values. |
| `reader_principal_arns` and `allowed_principal_arns` | `kms:Decrypt` and `kms:DescribeKey`, only through Secrets Manager in the key's region, from any account |
| Everyone else, including the account root | Nothing; cryptographic use and `CreateGrant` are explicitly denied. |

There is no account-root delegation, so IAM identity policies cannot widen access to the key. Readers need no `kms:Decrypt` in their own policies. Cross-account readers work with the created key.

Set `create_kms_key = false` to pass a shared key in `kms_key_arn` instead. Leaving that null falls back to the AWS-managed `aws/secretsmanager` key.

## The value is set out-of-band

The first apply writes `placeholder_value` as version 1 so the secret is never versionless, which is what makes an ECS task fail to start with an opaque error. Later changes to the value are ignored, so the real value never enters Terraform state. Set it after the first apply:

```bash
aws secretsmanager put-secret-value \
  --secret-id /secret/example-api-key \
  --secret-string "$(cat /path/to/key)"
```

## Caveats

- `reader_principal_arns` and `allowed_principal_arns` together must list every IAM principal granted in `policy_json`, or the deny overrides the grant.
- Exempt principals are not limited to the module's actions; their identity policies also apply.
- The Terraform deploy role must match `admin_role_name`. If it does not, the deny locks the apply out of its own secret, including the placeholder version write.
- With `create_kms_key = false`, cross-account readers require a customer-managed `kms_key_arn`. The AWS-managed `aws/secretsmanager` key cannot be read from another account and its key policy cannot be edited.
- With a key passed in `kms_key_arn`, that key's **policy** must separately allow `kms:Decrypt` for the readers. The secret policy alone is not enough — a reader with `GetSecretValue` and no `kms:Decrypt` gets `AccessDeniedException` from KMS, not from Secrets Manager.
- The created key is managed only by the admin role. If that permission set is renamed or removed, the key needs AWS Support to recover. Keep `admin_role_name` pointing at a durable role.
- Destroying the secret schedules the created key for deletion after `kms_deletion_window_days`. Cancel with `aws kms cancel-key-deletion` inside that window.
- `block_public_policy = true`. A reader ARN wildcarded across accounts (`arn:aws:iam::*:role/...`) can be rejected by `PutResourcePolicy` as public. Wildcard within an account, not across them.
- Caller statements reusing the module Sids (`DenyAllExceptAllowedPrincipals`, `AllowAdminManage`, `AllowPrincipalRead`) are dropped.
- Deletion is scheduled, not immediate. With the default `recovery_window_days = 30`, destroying and re-creating a secret under the same name fails with `InvalidRequestException: already scheduled for deletion` for the whole window. Set `recovery_window_days = 0` on throwaway environments, or `aws secretsmanager delete-secret --force-delete-without-recovery` to clear one.
- For an ECS task using the task definition `secrets` block, the reader is the **execution** role, not the task role. Passing only the task role means the container never starts.

## Example

A runnable example lives in [examples/secret.tf](../examples/secret.tf).

```hcl
module "example_api_key" {
  source = "git::https://github.com/ebronkhorst94/terraform-shared.git//secret?ref=v0.1.1"

  name        = "example-api-key"
  description = "Example third-party API key"

  reader_principal_arns = [
    module.example_service.execution_role_arn,
  ]
}
```

## Reference

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| terraform | >= 1.15.5 |
| aws | >= 6.0, < 7.0 |

## Providers

| Name | Version |
| ---- | ------- |
| aws | >= 6.0, < 7.0 |

## Modules

| Name | Source | Version |
| ---- | ------ | ------- |
| kms | ../kms | n/a |

## Resources

| Name | Type |
| ---- | ---- |
| [aws_secretsmanager_secret.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/secretsmanager_secret) | resource |
| [aws_secretsmanager_secret_policy.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/secretsmanager_secret_policy) | resource |
| [aws_secretsmanager_secret_version.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/secretsmanager_secret_version) | resource |
| [aws_caller_identity.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/caller_identity) | data source |
| [aws_iam_policy_document.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy_document) | data source |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| name | Name of the secret, without the /secret/ prefix the module adds. Account-scoped, so no account ID suffix is added. | `string` | n/a | yes |
| admin\_principal\_arns | Extra IAM principal ARNs (wildcards allowed) with the same rights as the admin role: exempt from every deny and, where the module creates a KMS key, its key administrators. For CI roles that apply the stack. | `list(string)` | `[]` | no |
| admin\_role\_name | IAM Identity Center permission set name granted full management of the secret and exempt from the deny. Matches arn:aws:iam::<account>:role/aws-reserved/sso.amazonaws.com/AWSReservedSSO\_<name>\_*, with or without a region segment before the role name. | `string` | `"SAML_FullAccess"` | no |
| allowed\_principal\_arns | IAM principal ARNs (wildcards allowed) exempt from the deny-all statement but granted nothing by the module. Must cover every IAM principal granted access in policy\_json. AWS service principals need no entry. | `list(string)` | `[]` | no |
| create\_kms\_key | Create a dedicated customer-managed KMS key for the secret, manageable only by the admin role and decryptable only by reader\_principal\_arns and allowed\_principal\_arns through Secrets Manager. False uses kms\_key\_arn. | `bool` | `true` | no |
| description | Description of the secret. | `string` | `null` | no |
| kms\_deletion\_window\_days | Days KMS waits before deleting the created key after it is destroyed. Only applies with create\_kms\_key. | `number` | `30` | no |
| kms\_key\_arn | Existing customer-managed KMS key ARN, used only when create\_kms\_key is false. Null then falls back to the AWS-managed aws/secretsmanager key, which cannot be read cross-account. | `string` | `null` | no |
| placeholder\_value | Value written to the first secret version so the secret is never versionless. Subsequent changes are ignored; the real value is set out-of-band. | `string` | `"PLACEHOLDER"` | no |
| policy\_json | Rendered aws\_iam\_policy\_document JSON merged into the secret policy, for grants the module does not model (service principals, rotation Lambdas). Null adds nothing. | `string` | `null` | no |
| reader\_principal\_arns | IAM principal ARNs (wildcards allowed) granted GetSecretValue and DescribeSecret, and exempt from the deny-all statement. Cross-account readers require kms\_key\_arn. | `list(string)` | `[]` | no |
| recovery\_window\_days | Days AWS retains the secret after deletion before purging it. 0 deletes immediately with no recovery. | `number` | `30` | no |
| tags | Tags applied to the secret. | `map(string)` | `{}` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| kms\_key\_arn | ARN of the KMS key encrypting the secret. Null when the AWS-managed aws/secretsmanager key is used. |
| kms\_key\_id | KMS key encrypting the secret, as recorded on the secret. Null when the AWS-managed aws/secretsmanager key is used. |
| secret\_arn | ARN of the secret |
| secret\_id | ID (ARN) of the secret |
| secret\_name | Name of the secret |
<!-- END_TF_DOCS -->

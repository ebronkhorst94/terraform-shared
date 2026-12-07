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

## Encryption

By default (`create_kms_key = true`) each secret gets its own customer-managed key, aliased `alias/secret/<name>` (characters outside `[a-zA-Z0-9/_-]` become `-`), with annual rotation. The key policy mirrors the secret policy:

| Principal | Key access |
| --------- | ---------- |
| `AWSReservedSSO_<admin_role_name>_*` role | `kms:*` — manages the key and writes secret values |
| `reader_principal_arns` and `allowed_principal_arns` | `kms:Decrypt` and `kms:DescribeKey`, only through Secrets Manager in the key's region |
| Everyone else, including the account root | Nothing |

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

```hcl
module "example_api_key" {
  source = "git::https://github.com/ebronkhorst94/terraform-shared.git//secret?ref=v0.6.0"

  name        = "example-api-key"
  description = "Example third-party API key"

  reader_principal_arns = [
    module.example_service.execution_role_arn,
  ]
}
```

## Inputs

| Name | Type | Default | Description |
| ---- | ---- | ------- | ----------- |
| `name` | `string` | n/a | Secret name without the `/secret/` prefix the module adds; account-scoped, no suffix added |
| `description` | `string` | `null` | Secret description |
| `reader_principal_arns` | `list(string)` | `[]` | IAM principal ARNs granted read and exempt from the deny |
| `admin_role_name` | `string` | `"SAML_FullAccess"` | Identity Center permission set granted full management |
| `admin_principal_arns` | `list(string)` | `[]` | Extra IAM principal ARNs with the admin role's rights (exempt from every deny, key administrators). For CI roles that apply the stack |
| `policy_json` | `string` | `null` | Caller policy document JSON merged into the secret policy |
| `allowed_principal_arns` | `list(string)` | `[]` | IAM principal ARNs exempt from the deny, granted nothing |
| `create_kms_key` | `bool` | `true` | Create a dedicated, fine-grained CMK for the secret |
| `kms_key_arn` | `string` | `null` | Existing key when `create_kms_key = false`; null uses `aws/secretsmanager` |
| `kms_deletion_window_days` | `number` | `30` | Deletion window of the created key |
| `recovery_window_days` | `number` | `30` | Deletion recovery window; 0 deletes immediately |
| `placeholder_value` | `string` | `"PLACEHOLDER"` | First version's value; later changes ignored |
| `tags` | `map(string)` | `{}` | Secret tags |

## Outputs

| Name | Description |
| ---- | ----------- |
| `secret_id` | Secret ID (ARN) |
| `secret_arn` | Secret ARN |
| `secret_name` | Secret name |
| `kms_key_arn` | ARN of the encrypting key; null when AWS-managed |
| `kms_key_id` | Encrypting key as recorded on the secret; null when AWS-managed |

# kms

Customer-managed KMS key with annual rotation, an alias and a deny-by-default key policy. `secret` and `dynamodb` create their keys with this module. Use it directly to encrypt anything else, such as an `s3` bucket via `kms_key_arn`.

## Access model

| Principal | Key access |
| --------- | ---------- |
| `AWSReservedSSO_<admin_role_name>_*` role (default `SAML_FullAccess`) and `admin_principal_arns` | Key management (policy, rotation, aliases, tags, deletion). Use and `CreateGrant` only through `via_services`. |
| `user_principal_arns` | Encrypt, decrypt, re-encrypt and generate data keys, only through `via_services`, from this account. |
| `decrypt_principal_arns` | `Decrypt` and `DescribeKey` only, through `via_services`. From this account only, unless `allow_cross_account_decrypt = true`. |
| `service_principals` | `kms:Describe*`, `kms:Get*`, `kms:List*` (for example `dynamodb.amazonaws.com`). |
| Everyone else, including same-account roles with `kms:*` | Explicitly denied every cryptographic operation. |

No statement grants `kms:*`, and the account root is not delegated, so IAM identity policies cannot widen access to the key.

### Admin principal

`admin_role_name` is the name of an IAM Identity Center permission set. The module matches its roles with `arn:aws:iam::<account>:role/aws-reserved/sso.amazonaws.com/AWSReservedSSO_<admin_role_name>_*` (and the same path with a region segment, see [ADR-0008](../docs/adr/0008-match-sso-role-paths-without-region.md)). The default is `SAML_FullAccess`. If your admin permission set has a different name, you must override it; otherwise nobody can manage the key. See [ADR-0002](../docs/adr/0002-sso-permission-set-admin-exemption.md).

## Caveats

- `via_services` takes service prefixes (`secretsmanager`, `dynamodb`, `s3`), not endpoints. The module adds `.<region>.amazonaws.com`.
- Because there is no root delegation, losing every admin principal means recovering the key through AWS Support.
- Caller statements in `policy_json` that reuse a module Sid are dropped.
- Each key costs about $1/month. See [ADR-0003](../docs/adr/0003-dedicated-cmk-per-resource.md).

## Example

```hcl
module "kms" {
  source = "git::https://github.com/ebronkhorst94/terraform-shared.git//kms?ref=v0.1.1"

  name                = "s3/example-artifacts"
  description         = "Encrypts the example-artifacts bucket"
  via_services        = ["s3"]
  user_principal_arns = ["arn:aws:iam::111111111111:role/example-app"]
}
```

A runnable example lives in [examples/kms.tf](../examples/kms.tf).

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

No modules.

## Resources

| Name | Type |
| ---- | ---- |
| [aws_kms_alias.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/kms_alias) | resource |
| [aws_kms_key.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/kms_key) | resource |
| [aws_caller_identity.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/caller_identity) | data source |
| [aws_iam_policy_document.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy_document) | data source |
| [aws_region.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/region) | data source |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| description | Key description. | `string` | n/a | yes |
| name | Alias name without the alias/ prefix, e.g. "secret/example-app". Creates alias/<name>. | `string` | n/a | yes |
| via\_services | AWS service prefixes (e.g. "secretsmanager", "dynamodb", "s3") through which the key may be used. Grants are limited to kms:ViaService <service>.<region>.amazonaws.com. | `list(string)` | n/a | yes |
| admin\_principal\_arns | Extra IAM principal ARNs (wildcards allowed) with the same rights as the admin role. For CI roles that apply the stack. | `list(string)` | `[]` | no |
| admin\_role\_name | IAM Identity Center permission set name that administers the key and may use it through via\_services. Matches arn:aws:iam::<account>:role/aws-reserved/sso.amazonaws.com/AWSReservedSSO\_<name>\_*, with or without a region segment before the role name. | `string` | `"SAML_FullAccess"` | no |
| allow\_cross\_account\_decrypt | Allow decrypt\_principal\_arns in other accounts. When false, decrypt is limited to callers in this account. | `bool` | `false` | no |
| decrypt\_principal\_arns | IAM principal ARNs (wildcards allowed) granted decrypt and DescribeKey only, through via\_services. | `list(string)` | `[]` | no |
| deletion\_window\_in\_days | Days KMS waits before deleting the key after it is destroyed. | `number` | `30` | no |
| policy\_json | Rendered aws\_iam\_policy\_document JSON merged into the key policy. Statements reusing a module Sid are dropped. | `string` | `null` | no |
| service\_principals | AWS service principals (e.g. "dynamodb.amazonaws.com") granted kms:Describe*, kms:Get* and kms:List* on the key. | `list(string)` | `[]` | no |
| tags | Tags applied to the key. | `map(string)` | `{}` | no |
| user\_principal\_arns | Same-account IAM principal ARNs (wildcards allowed) granted encrypt, decrypt and data key generation through via\_services. | `list(string)` | `[]` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| alias\_arn | ARN of the alias |
| alias\_name | Alias name (alias/<name>) |
| key\_arn | ARN of the key |
| key\_id | ID of the key |
<!-- END_TF_DOCS -->

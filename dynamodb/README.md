# dynamodb

On-demand DynamoDB table encrypted with a dedicated customer-managed key, with a deny-by-default resource policy, point-in-time recovery and deletion protection.

## Naming

The table is named `name` as given. Table names are account- and region-scoped, so no account ID suffix is added. The key is aliased `alias/dynamodb/<name>` (`.` becomes `-`).

## Access model

The resource policy only denies. Grants come from identity policies.

| Principal | Access |
| --------- | ------ |
| `AWSReservedSSO_<admin_role_name>_*` role (default `SAML_FullAccess`) | Exempt from every deny: data plane, `DeleteTable`, `UpdateTable`, `PutResourcePolicy`, `DeleteResourcePolicy`. Also the Terraform deploy role. |
| IAM principals in `reader_writer_principal_arns` | Exempt from the data-plane deny. Item, query, scan, PartiQL, export and restore permissions come from their identity policies. |
| AWS service principals | Exempt from both principal denies. |
| Everyone else, including same-account roles with `dynamodb:*` | Denied the data plane and the management actions above. |

Every request over plain HTTP is denied.

### Admin principal

`admin_role_name` is the name of an IAM Identity Center permission set, default `SAML_FullAccess`. The module matches it as the role ARN pattern `arn:aws:iam::<account_id>:role/aws-reserved/sso.amazonaws.com/*/AWSReservedSSO_<admin_role_name>_*` and exempts that role from every deny on the table, its stream and its key. Consumers that do not use a `SAML_FullAccess` permission set must set `admin_role_name` to their own admin permission set (and list any CI deploy roles in `admin_principal_arns`), or the deploy role is locked out. The rationale is recorded in ADR [`docs/adr/0002-sso-permission-set-admin-exemption.md`](../docs/adr/0002-sso-permission-set-admin-exemption.md).

### Stream

With `stream_view_type` set, the stream gets its own deny-only resource policy:

| Principal | Access |
| --------- | ------ |
| Admin role and `stream_reader_principal_arns` | Exempt from the deny on `DescribeStream`, `GetRecords`, `GetShardIterator`. Permissions come from their identity policies. |
| AWS service principals | Exempt. |
| Everyone else | Denied those actions. |

Plain-HTTP stream reads are denied. `ListStreams` is not resource-scoped and cannot be restricted here.

Denied data-plane actions: `GetItem`, `BatchGetItem`, `Query`, `Scan`, `PutItem`, `UpdateItem`, `DeleteItem`, `BatchWriteItem`, `ConditionCheckItem`, `PartiQL*`, `ExportTableToPointInTime`, `RestoreTableToPointInTime`. `TransactGetItems` / `TransactWriteItems` are authorised as the underlying item actions, so they are covered.

## Encryption

Each table gets its own customer-managed key with annual rotation.

| Principal | Key access |
| --------- | ---------- |
| `AWSReservedSSO_<admin_role_name>_*` role | Key administration (policy, rotation, aliases, tags, enable/disable, deletion). `Decrypt`, `Encrypt`, `GenerateDataKey*`, `ReEncrypt*`, `DescribeKey` and `CreateGrant` only through DynamoDB in the key's region. |
| `reader_writer_principal_arns` | `Decrypt`, `Encrypt`, `GenerateDataKey*`, `ReEncrypt*`, `DescribeKey`, only through DynamoDB in the key's region and from this account. |
| `stream_reader_principal_arns` | `Decrypt`, `DescribeKey`, only through DynamoDB in the key's region and from this account. |
| `dynamodb.amazonaws.com` | `Describe*`, `Get*`, `List*`, as the DynamoDB CMK documentation requires. |
| Everyone else, including the account root | Nothing; cryptographic use and `CreateGrant` are explicitly denied. |

There is no account-root delegation, so IAM identity policies cannot widen access to the key. Reader/writers need no `kms:` permissions in their own policies.

## Caveats

- The Terraform deploy role must match `admin_role_name`. If it does not, the denies lock the apply out of `UpdateTable` and `PutResourcePolicy`, and the key policy blocks table creation.
- The key is managed only by the admin role. If that permission set is renamed or removed, the key needs AWS Support to recover, and the table becomes unreadable if the key is disabled. Keep `admin_role_name` pointing at a durable role.
- `reader_writer_principal_arns` are exempt from the deny, not granted access. Each role still needs a `dynamodb:` identity policy scoped to `table_arn` (and `${table_arn}/index/*`).
- Exempt principals are matched on `aws:PrincipalArn`, so roles that do not exist yet do not break the apply.
- Backup actions (`DeleteBackup`, `RestoreTableFromBackup`) are authorised against the backup ARN and DynamoDB rejects them in a table resource policy, so they are not covered. Use an SCP to restrict them.
- Changing `stream_view_type` replaces the stream and its ARN; consumers must be re-pointed.
- With `deletion_protection = true`, destroying the table needs a prior apply with `deletion_protection = false`.
- Destroying the table schedules the key for deletion after `kms_deletion_window_days`. Cancel with `aws kms cancel-key-deletion` inside that window; restoring a PITR backup needs the key.
- `attributes` must declare only key attributes (table and index keys). Non-key attributes cause a plan error.

## Example

A runnable example lives in [examples/dynamodb](../examples/dynamodb).

```hcl
module "orders_table" {
  source = "git::https://github.com/ebronkhorst94/terraform-shared.git//dynamodb?ref=v0.6.0"

  name          = "example-orders"
  ttl_attribute = "expires_at"

  reader_writer_principal_arns = [
    module.example_app.role_arn,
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

No modules.

## Resources

| Name | Type |
| ---- | ---- |
| [aws_dynamodb_resource_policy.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/dynamodb_resource_policy) | resource |
| [aws_dynamodb_resource_policy.stream](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/dynamodb_resource_policy) | resource |
| [aws_dynamodb_table.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/dynamodb_table) | resource |
| [aws_kms_alias.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/kms_alias) | resource |
| [aws_kms_key.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/kms_key) | resource |
| [aws_caller_identity.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/caller_identity) | data source |
| [aws_iam_policy_document.kms](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy_document) | data source |
| [aws_iam_policy_document.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy_document) | data source |
| [aws_iam_policy_document.stream](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy_document) | data source |
| [aws_region.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/region) | data source |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| name | Name of the table. Account-scoped, so no account ID suffix is added. | `string` | n/a | yes |
| admin\_principal\_arns | Extra IAM principal ARNs (wildcards allowed) with the same rights as the admin role: exempt from every deny and, where the module creates a KMS key, its key administrators. For CI roles that apply the stack. | `list(string)` | `[]` | no |
| admin\_role\_name | IAM Identity Center permission set name granted management of the table and key and exempt from every deny. Matches arn:aws:iam::<account>:role/aws-reserved/sso.amazonaws.com/*/AWSReservedSSO\_<name>\_*. | `string` | `"SAML_FullAccess"` | no |
| attributes | Key attribute definitions. Type is S (string), N (number) or B (binary). Declare only attributes used as table or index keys. | ```list(object({ name = string type = string }))``` | ```[ { "name": "pk", "type": "S" }, { "name": "sk", "type": "S" } ]``` | no |
| deletion\_protection | Whether deletion protection is enabled. Must be disabled in a separate apply before the table can be destroyed. | `bool` | `true` | no |
| hash\_key | Partition key attribute name. Must be declared in attributes. | `string` | `"pk"` | no |
| kms\_deletion\_window\_days | Days KMS waits before deleting the key after it is destroyed. | `number` | `30` | no |
| point\_in\_time\_recovery | Whether point-in-time recovery is enabled. | `bool` | `true` | no |
| range\_key | Sort key attribute name. Must be declared in attributes. Null creates a partition-key-only table. | `string` | `"sk"` | no |
| reader\_writer\_principal\_arns | IAM principal ARNs (wildcards allowed) exempt from the data-plane deny and granted use of the key through DynamoDB. Table permissions still come from their identity policies. | `list(string)` | `[]` | no |
| stream\_reader\_principal\_arns | IAM principal ARNs (wildcards allowed) exempt from the stream-read deny and granted Decrypt on the key through DynamoDB. Stream permissions still come from their identity policies. | `list(string)` | `[]` | no |
| stream\_view\_type | Stream view type: KEYS\_ONLY, NEW\_IMAGE, OLD\_IMAGE or NEW\_AND\_OLD\_IMAGES. Null disables the stream. | `string` | `null` | no |
| tags | Tags applied to the table and key. | `map(string)` | `{}` | no |
| ttl\_attribute | Attribute holding the item expiry as epoch seconds. Null disables TTL. | `string` | `null` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| kms\_key\_alias | Alias name of the KMS key encrypting the table |
| kms\_key\_arn | ARN of the KMS key encrypting the table |
| stream\_arn | ARN of the table's stream; null when streams are disabled |
| table\_arn | ARN of the table |
| table\_name | Name of the table |
<!-- END_TF_DOCS -->

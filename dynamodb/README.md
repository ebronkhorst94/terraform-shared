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

## Inputs

| Name | Type | Default | Description |
| ---- | ---- | ------- | ----------- |
| `name` | `string` | n/a | Table name; account-scoped, no suffix added |
| `hash_key` | `string` | `"pk"` | Partition key attribute |
| `range_key` | `string` | `"sk"` | Sort key attribute; null for partition-key-only |
| `attributes` | `list(object({ name = string, type = string }))` | `pk`/`sk` strings | Key attribute definitions (`S`, `N`, `B`) |
| `reader_writer_principal_arns` | `list(string)` | `[]` | IAM principal ARNs exempt from the data-plane deny and allowed key use through DynamoDB |
| `admin_role_name` | `string` | `"SAML_FullAccess"` | Identity Center permission set exempt from every deny and managing the key |
| `admin_principal_arns` | `list(string)` | `[]` | Extra IAM principal ARNs with the admin role's rights (exempt from every deny, key administrators). For CI roles that apply the stack |
| `point_in_time_recovery` | `bool` | `true` | Enable point-in-time recovery |
| `deletion_protection` | `bool` | `true` | Enable deletion protection |
| `stream_view_type` | `string` | `null` | `KEYS_ONLY`, `NEW_IMAGE`, `OLD_IMAGE` or `NEW_AND_OLD_IMAGES`; null disables the stream |
| `stream_reader_principal_arns` | `list(string)` | `[]` | IAM principal ARNs exempt from the stream-read deny and allowed `Decrypt` through DynamoDB |
| `ttl_attribute` | `string` | `null` | TTL attribute (epoch seconds); null disables TTL |
| `kms_deletion_window_days` | `number` | `30` | Deletion window of the key |
| `tags` | `map(string)` | `{}` | Table and key tags |

## Outputs

| Name | Description |
| ---- | ----------- |
| `table_name` | Table name |
| `table_arn` | Table ARN |
| `stream_arn` | Stream ARN; null when the stream is disabled |
| `kms_key_arn` | ARN of the encrypting key |
| `kms_key_alias` | Alias name of the encrypting key |

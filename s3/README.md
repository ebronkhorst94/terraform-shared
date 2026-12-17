# s3

Private S3 bucket (`<name>-<account_id>`) with a deny-by-default bucket policy.

## Access model

| Principal | Access |
| --------- | ------ |
| `AWSReservedSSO_<admin_role_name>_*` role (default `SAML_FullAccess`) | Object read/write via the bucket policy, plus bucket management via its identity policy. Also the Terraform deploy role. |
| IAM principals in `allowed_principal_arns` | Exempt from the deny. Access comes from `policy_json` and their identity policies. |
| AWS service principals | Only what `policy_json` grants. |
| Everyone else, including same-account roles with `s3:*` | Explicitly denied. |

Always enforced: TLS-only access, public access block, `BucketOwnerEnforced`, SSE (S3 or KMS).

### Admin principal

`admin_role_name` is the name of an IAM Identity Center permission set, default `SAML_FullAccess`. The module matches it as the role ARN pattern `arn:aws:iam::<account_id>:role/aws-reserved/sso.amazonaws.com/AWSReservedSSO_<admin_role_name>_*` (and the same path with a region segment, see [ADR-0008](../docs/adr/0008-match-sso-role-paths-without-region.md)) and exempts that role from every deny on the bucket. Consumers that do not use a `SAML_FullAccess` permission set must set `admin_role_name` to their own admin permission set (and list any CI deploy roles in `admin_principal_arns`), or the deploy role is locked out. The rationale is recorded in ADR [`docs/adr/0002-sso-permission-set-admin-exemption.md`](../docs/adr/0002-sso-permission-set-admin-exemption.md).

## Caveats

- `allowed_principal_arns` must list every IAM principal granted in `policy_json`, or the deny overrides the grant.
- Exempt principals are not limited to `policy_json` actions; their identity policies also apply.
- Caller statements reusing the module Sids (`DenyAllExceptAllowedPrincipals`, `DenyInsecureTransport`, `AllowAdminReadWrite`) are dropped.
- `cors_rules` only controls browser preflight responses. It grants no access; uploads via presigned URLs still need the signing principal allowed by the bucket policy (`allowed_principal_arns`/`policy_json`) and its IAM policy.
- Lockout recovery: the account root user can always delete the bucket policy.
- Buckets from this module are versioning-suspended, permanently, whenever `versioning_enabled = false` (the default). Suspended is not the same as never-versioned, and it cannot be turned back into never-versioned.
- Because of that, `aws s3 rm --recursive` will NOT empty one of these buckets. Every object already has a version ID, so a delete just writes a delete marker on top of it — the object stays in the bucket, hidden but still there.
- If you then run `terraform destroy`, it will fail with `BucketNotEmpty`, because the bucket still holds those hidden versions and delete markers.
- To actually empty the bucket, list every version and every delete marker with `aws s3api list-object-versions`, and delete both sets explicitly with `aws s3api delete-objects`. Deleting only current objects (what `s3 rm` does) is not enough. This has broken a live cutover before — do it this way:

  ```bash
  B=<bucket-name>
  while :; do
    ITEMS=$(aws s3api list-object-versions --bucket "$B" --max-items 1000 \
      --query '{Objects: [Versions, DeleteMarkers][][].{Key:Key,VersionId:VersionId}}' --output json)
    COUNT=$(echo "$ITEMS" | python3 -c 'import json,sys; print(len(json.load(sys.stdin).get("Objects") or []))')
    [ "$COUNT" -eq 0 ] && break
    aws s3api delete-objects --bucket "$B" --delete "$ITEMS" >/dev/null
  done
  ```

  Both arrays are flattened together because a bucket usually has only one of the two and `list-object-versions` omits whichever key is empty; the count guard exists because `delete-objects` rejects an empty list; `--max-items 1000` exists because that is `delete-objects`' per-call limit, not because the list itself needs paging. Loop until the bucket reports zero, then the bucket is empty and `terraform destroy` will succeed.

## Example

A runnable example lives in [examples/s3](../examples/s3).

```hcl
data "aws_iam_policy_document" "flow_logs" {
  statement {
    sid       = "AWSLogDeliveryWrite"
    actions   = ["s3:PutObject"]
    resources = ["arn:aws:s3:::${local.bucket_name}/AWSLogs/${local.account_id}/*"]

    principals {
      type        = "Service"
      identifiers = ["delivery.logs.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [local.account_id]
    }
  }
}

module "flow_logs_bucket" {
  source = "git::https://github.com/ebronkhorst94/terraform-shared.git//s3?ref=v0.1.1"

  name            = "example-staging-vpc-flow-logs"
  policy_json     = data.aws_iam_policy_document.flow_logs.json
  expiration_days = 90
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
| [aws_s3_bucket.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket) | resource |
| [aws_s3_bucket_cors_configuration.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_cors_configuration) | resource |
| [aws_s3_bucket_lifecycle_configuration.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_lifecycle_configuration) | resource |
| [aws_s3_bucket_ownership_controls.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_ownership_controls) | resource |
| [aws_s3_bucket_policy.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_policy) | resource |
| [aws_s3_bucket_public_access_block.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_public_access_block) | resource |
| [aws_s3_bucket_server_side_encryption_configuration.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_server_side_encryption_configuration) | resource |
| [aws_s3_bucket_versioning.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_versioning) | resource |
| [aws_caller_identity.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/caller_identity) | data source |
| [aws_iam_policy_document.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy_document) | data source |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| name | Base bucket name. The account ID is appended: "<name>-<account\_id>". | `string` | n/a | yes |
| admin\_principal\_arns | Extra IAM principal ARNs (wildcards allowed) with the same rights as the admin role: exempt from every deny and, where the module creates a KMS key, its key administrators. For CI roles that apply the stack. | `list(string)` | `[]` | no |
| admin\_role\_name | IAM Identity Center permission set name granted admin read/write and exempt from the deny. Matches arn:aws:iam::<account>:role/aws-reserved/sso.amazonaws.com/AWSReservedSSO\_<name>\_*, with or without a region segment before the role name. | `string` | `"SAML_FullAccess"` | no |
| allowed\_principal\_arns | IAM principal ARNs (wildcards allowed) exempt from the deny-all statement. Must cover every IAM principal granted access in policy\_json. AWS service principals need no entry. | `list(string)` | `[]` | no |
| cors\_rules | CORS rules for browser access (e.g. presigned PUT uploads). Only affects preflight; access is still governed by the bucket policy and IAM. Empty disables CORS. | ```list(object({ allowed_methods = list(string) allowed_origins = list(string) allowed_headers = optional(list(string), []) expose_headers = optional(list(string), []) max_age_seconds = optional(number) }))``` | `[]` | no |
| expiration\_days | Days before current objects expire (and noncurrent versions, when versioned). Null disables expiry. | `number` | `null` | no |
| kms\_key\_arn | KMS key ARN for SSE-KMS. Null uses SSE-S3 (AES256). | `string` | `null` | no |
| policy\_json | Rendered aws\_iam\_policy\_document JSON merged into the bucket policy. These statements are the only grants beyond the admin role. | `string` | `null` | no |
| tags | Tags applied to the bucket. | `map(string)` | `{}` | no |
| versioning\_enabled | Whether object versioning is enabled. | `bool` | `false` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| bucket\_arn | ARN of the bucket |
| bucket\_domain\_name | Bucket domain name |
| bucket\_id | Name (ID) of the bucket |
| bucket\_regional\_domain\_name | Regional bucket domain name |
<!-- END_TF_DOCS -->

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
  source = "git::https://github.com/ebronkhorst94/terraform-shared.git//s3?ref=v0.6.0"

  name            = "example-staging-vpc-flow-logs"
  policy_json     = data.aws_iam_policy_document.flow_logs.json
  expiration_days = 90
}
```

## Inputs

| Name | Type | Default | Description |
| ---- | ---- | ------- | ----------- |
| `name` | `string` | n/a | Base bucket name; account ID appended |
| `admin_role_name` | `string` | `"SAML_FullAccess"` | Identity Center permission set granted admin read/write |
| `admin_principal_arns` | `list(string)` | `[]` | Extra IAM principal ARNs with the admin role's rights (exempt from every deny, key administrators). For CI roles that apply the stack |
| `policy_json` | `string` | `null` | Caller policy document JSON merged into the bucket policy |
| `allowed_principal_arns` | `list(string)` | `[]` | IAM principal ARNs exempt from the deny |
| `kms_key_arn` | `string` | `null` | SSE-KMS key; null uses SSE-S3 |
| `versioning_enabled` | `bool` | `false` | Object versioning |
| `expiration_days` | `number` | `null` | Object expiry; null disables |
| `cors_rules` | `list(object)` | `[]` | CORS rules (`allowed_methods`, `allowed_origins`, optional `allowed_headers`, `expose_headers`, `max_age_seconds`); empty disables |
| `tags` | `map(string)` | `{}` | Bucket tags |

## Outputs

| Name | Description |
| ---- | ----------- |
| `bucket_id` | Bucket name |
| `bucket_arn` | Bucket ARN |
| `bucket_domain_name` | Bucket domain name |
| `bucket_regional_domain_name` | Regional bucket domain name |

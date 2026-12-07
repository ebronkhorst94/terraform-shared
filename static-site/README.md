# static-site

Static website served from a private S3 bucket (`<name>-<account_id>`) through CloudFront, with an ACM certificate and Route53 alias records.

## Usage

```hcl
provider "aws" {
  alias  = "us_east_1"
  region = "us-east-1"
}

module "site" {
  source = "git::https://github.com/ebronkhorst94/terraform-shared.git//static-site?ref=v0.6.0"

  providers = {
    aws           = aws
    aws.us_east_1 = aws.us_east_1
  }

  name                     = "example-site"
  domain_name              = "example.com"
  alternative_domain_names = ["www.example.com"]
  zone_id                  = module.zone.zone_id
}
```

A runnable example lives in [examples/static-site.tf](../examples/static-site.tf).

## Access model

| Principal | Access |
| --------- | ------ |
| This CloudFront distribution (OAC, `AWS:SourceArn`) | `s3:GetObject` |
| Account IAM principals | Whatever their identity policies grant (used for deploys) |
| Public | None; public access block enforced |

Always enforced: TLS-only bucket access, `BucketOwnerEnforced`, SSE-S3, HTTPS redirect, TLSv1.2_2021 minimum, `Managed-SecurityHeadersPolicy`.

## Behaviour

- Viewer-request function 301s any host other than `domain_name` (e.g. `www.`) to `https://<domain_name><uri>`.
- `/path/` and extensionless `/path` are rewritten to `/path/index.html` (matches Next.js `output: "export"` with `trailingSlash: true`).
- S3 403/404 responses are served as `not_found_page` with a 404.
- Caching uses `Managed-CachingOptimized`, which honours origin `Cache-Control`; set it per object on upload and invalidate on deploy.

## Caveats

- The certificate validates via Route53 records in `zone_id`; apply blocks on `aws_acm_certificate_validation` until the zone is delegated at the registrar.
- Requires an `aws.us_east_1` provider alias (CloudFront only accepts us-east-1 certificates).
- No versioning: `aws s3 sync --delete` fully removes stale objects.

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
| aws.us\_east\_1 | >= 6.0, < 7.0 |

## Modules

No modules.

## Resources

| Name | Type |
| ---- | ---- |
| [aws_acm_certificate.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/acm_certificate) | resource |
| [aws_acm_certificate_validation.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/acm_certificate_validation) | resource |
| [aws_cloudfront_distribution.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/cloudfront_distribution) | resource |
| [aws_cloudfront_function.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/cloudfront_function) | resource |
| [aws_cloudfront_origin_access_control.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/cloudfront_origin_access_control) | resource |
| [aws_route53_record.alias](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route53_record) | resource |
| [aws_route53_record.validation](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route53_record) | resource |
| [aws_s3_bucket.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket) | resource |
| [aws_s3_bucket_ownership_controls.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_ownership_controls) | resource |
| [aws_s3_bucket_policy.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_policy) | resource |
| [aws_s3_bucket_public_access_block.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_public_access_block) | resource |
| [aws_s3_bucket_server_side_encryption_configuration.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_server_side_encryption_configuration) | resource |
| [aws_caller_identity.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/caller_identity) | data source |
| [aws_cloudfront_cache_policy.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/cloudfront_cache_policy) | data source |
| [aws_cloudfront_response_headers_policy.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/cloudfront_response_headers_policy) | data source |
| [aws_iam_policy_document.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy_document) | data source |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| domain\_name | Canonical domain the site is served from, e.g. example.com | `string` | n/a | yes |
| name | Name prefix for the site's resources; the bucket is named <name>-<account\_id> | `string` | n/a | yes |
| zone\_id | Route53 hosted zone ID that holds domain\_name and alternative\_domain\_names | `string` | n/a | yes |
| alternative\_domain\_names | Extra domains that 301 redirect to domain\_name, e.g. ["www.example.com"] | `list(string)` | `[]` | no |
| not\_found\_page | Object key served with a 404 for missing paths | `string` | `"/404.html"` | no |
| price\_class | CloudFront price class | `string` | `"PriceClass_100"` | no |
| tags | Tags applied to all resources | `map(string)` | `{}` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| bucket\_arn | ARN of the bucket holding the site content |
| bucket\_id | Name (ID) of the bucket holding the site content |
| certificate\_arn | ARN of the us-east-1 ACM certificate |
| distribution\_arn | CloudFront distribution ARN |
| distribution\_domain\_name | CloudFront generated domain name |
| distribution\_id | CloudFront distribution ID, for cache invalidation |
<!-- END_TF_DOCS -->

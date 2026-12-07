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

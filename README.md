<div align="center">

<h1>terraform-shared</h1>

<a href="https://github.com/ebronkhorst94/terraform-shared/actions/workflows/ci.yml"><img src="https://github.com/ebronkhorst94/terraform-shared/actions/workflows/ci.yml/badge.svg?branch=main" alt="CI"></a>
<a href="https://github.com/ebronkhorst94/terraform-shared/releases/latest"><img src="https://img.shields.io/github/v/release/ebronkhorst94/terraform-shared?sort=semver" alt="Latest release"></a>
<a href="https://scorecard.dev/viewer/?uri=github.com/ebronkhorst94/terraform-shared"><img src="https://api.scorecard.dev/projects/github.com/ebronkhorst94/terraform-shared/badge" alt="OpenSSF Scorecard"></a>
<a href="LICENSE"><img src="https://img.shields.io/github/license/ebronkhorst94/terraform-shared" alt="License"></a>

</div>

Secure-by-default Terraform modules for AWS. Each module owns both the resource and its access model: resource policies deny everyone by default, then grant access to an explicit list of principals. Where a module creates encrypted data, it gets its own customer-managed KMS key, and secret values never pass through Terraform state. Every module ships with native `terraform test` suites that check these guarantees offline, and every change is linted, policy-scanned (Checkov, Trivy) and documented before it merges.

## Security model

| Control | What it means |
| ------- | ------------- |
| Deny by default | Resource policies (S3, Secrets Manager, DynamoDB, KMS) start with an explicit `Deny` for every principal outside an allow-list, so a same-account role with `s3:*` or `kms:*` still gets nothing. See [ADR-0001](docs/adr/0001-deny-by-default-resource-policies.md). |
| SSO admin exemption | One IAM Identity Center permission set (`admin_role_name`, default `SAML_FullAccess`) is exempt from the deny, so humans can always manage resources and recover from lockout. See [ADR-0002](docs/adr/0002-sso-permission-set-admin-exemption.md). |
| Per-resource CMKs | Secrets and DynamoDB tables each get their own KMS key from the shared `kms` module, with rotation enabled and a deny-by-default key policy scoped to the owning service. See [ADR-0003](docs/adr/0003-dedicated-cmk-per-resource.md) and [ADR-0007](docs/adr/0007-unified-kms-module.md). |
| TLS only | Buckets deny any request where `aws:SecureTransport` is false. CloudFront redirects HTTP to HTTPS. |
| Secret values out of band | Terraform manages the secret container and its policy. The real value is written with the AWS CLI and never enters state. See [ADR-0004](docs/adr/0004-secret-values-managed-out-of-band.md). |
| Private networking | ECS services get no public IP. Their security group rules reference other security groups (load balancer, named connections), never CIDR ranges. |

## Modules

| Module | Purpose | Key guarantees |
| ------ | ------- | -------------- |
| [`s3`](s3) | Private S3 bucket | Deny-by-default policy, TLS only, public access block, `BucketOwnerEnforced`, SSE-S3 or SSE-KMS |
| [`kms`](kms) | Customer-managed KMS key | Rotation, deny-by-default key policy, use only through named services, no root delegation |
| [`secret`](secret) | Secrets Manager secret | Dedicated CMK with rotation, deny-by-default secret and key policies, value set out of band |
| [`dynamodb`](dynamodb) | On-demand DynamoDB table | Dedicated CMK, deny-by-default table/stream/key policies, PITR, deletion protection |
| [`ecs-service`](ecs-service) | ECS Fargate service | No public IP, per-service security group, least-privilege execution/task roles, read-only root FS, Service Connect, OTel sidecar |
| [`lambda`](lambda) | Lambda function | Scoped execution role, JSON logs, alias on the latest published version, optional VPC attachment |
| [`static-site`](static-site) | Static website | Private S3 behind CloudFront OAC, HTTPS redirect, ACM cert with DNS validation, canonical-host redirect |
| [`waf`](waf) | Regional WAFv2 web ACL | Rate limiting, header-presence rules, request logging |
| [`hosted-zone`](hosted-zone) | Public Route53 zone | Outputs registrar name servers |
| [`ctx`](ctx) | Account context | Reads foundation remote state (VPC, subnets, cluster, zones, certificates) |

Runnable examples for every module are in [`examples/`](examples), one file per module (for example [`examples/s3.tf`](examples/s3.tf)), sharing a single [`versions.tf`](examples/versions.tf).

## Usage

Pin a release tag:

```hcl
module "bucket" {
  source = "git::https://github.com/ebronkhorst94/terraform-shared.git//s3?ref=v0.1.0"

  name = "example-artifacts"
}
```

## Requirements

| Name | Version |
| ---- | ------- |
| terraform | >= 1.15.5 |
| aws | >= 6.0, < 7.0 |

Modules declare provider version ranges, not exact pins, so you can use them alongside your own providers. Your root module pins the exact version. See [ADR-0006](docs/adr/0006-provider-version-ranges-in-modules.md).

## Why not the Terraform Registry?

The public registry expects one module per `terraform-aws-<name>` repository. This is a curated monorepo: modules share conventions, the same admin model and one release cadence, and they are consumed by git ref. See [ADR-0005](docs/adr/0005-monorepo-with-git-ref-pinning.md).

## Design decisions

Architecture decision records are in [`docs/adr`](docs/adr).

## Contributing and security

See [CONTRIBUTING.md](CONTRIBUTING.md) for development setup, and [SECURITY.md](SECURITY.md) for reporting vulnerabilities.

## License

[Apache-2.0](LICENSE)

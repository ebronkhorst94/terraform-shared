# terraform-shared

Opinionated, secure-by-default Terraform modules for AWS. Each module lives in its own top-level directory with a README describing its access model and caveats.

## Requirements

| Name | Version |
| ---- | ------- |
| terraform | >= 1.15.5 |
| aws | 6.66.0 |

## Usage

Always pin a git ref:

```hcl
module "bucket" {
  source = "git::https://github.com/ebronkhorst94/terraform-shared.git//s3?ref=v0.6.0"

  name = "example"
}
```

## Supported Modules

1. S3 Buckets (`s3` — deny-by-default bucket policy, SSO admin (`SAML_FullAccess`) read/write, TLS-only)
2. Account context (`ctx` — remote state lookup of `terraform-core` foundation outputs: hosted zone, certificates, and the full outputs map)
3. ECS Fargate services (`ecs-service` — per-service security group, execution/task roles, Service Connect)
4. Secrets (`secret` — Secrets Manager secret, dedicated CMK, deny-by-default secret and key policies, SSO admin management, out-of-band value)
5. Web application firewall (`waf` — regional WAFv2 web ACL, rate limiting, header presence rules, request logging)
6. Lambda functions (`lambda` — execution role, JSON log group, alias on the latest published version, optional VPC attachment)
7. DynamoDB tables (`dynamodb` — on-demand table, dedicated CMK, deny-by-default resource and key policies, SSO admin management, PITR, deletion protection, optional stream with its own deny-by-default policy)
8. Hosted zones (`hosted-zone` — public Route53 zone, outputs registrar name servers)
9. Static sites (`static-site` — private S3 + CloudFront OAC, us-east-1 ACM cert with Route53 validation, apex/alt alias records, canonical-host redirect)

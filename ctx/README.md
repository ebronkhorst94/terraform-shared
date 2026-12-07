# ctx

Account context lookup. Reads the `terraform-core` remote state of the account the configured AWS provider points at and re-exports its foundation outputs (hosted zone, certificates, the VPC, the ECS cluster and the shared HTTP API), so workload stacks never hardcode IDs or wire up `terraform_remote_state` themselves.

## State resolution

The module reads the state of a `terraform-core`-style foundation stack through a `terraform_remote_state` data source with the S3 backend. It expects that stack to keep its state in a per-account bucket named `tf-backend-<account_id>`.

- Bucket: `tf-backend-<account_id>` from the provider's caller identity; override with `state_bucket`.
- Key: `terraform.tfstate`; override with `state_key`.
- Region: the configured provider's region.

If your foundation state lives elsewhere, override the bucket and key:

```hcl
module "ctx" {
  source = "git::https://github.com/ebronkhorst94/terraform-shared.git//ctx?ref=v0.6.0"

  state_bucket = "example-terraform-state"
  state_key    = "foundation/terraform.tfstate"
}
```

The caller needs `s3:GetObject` on the state object. The read uses the ambient credential chain (`AWS_PROFILE` / env credentials), like an S3 backend; a `profile` set only in the consumer's `provider` block does not apply.

## Outputs

Individual outputs mirror `terraform-core` outputs and fail at plan time if the target state does not expose them. `all` passes through the full outputs map, so foundation values not yet exposed individually are reachable via `module.ctx.all.<name>`. `account_id` and `region` describe where the context was read from and do not depend on the remote state. Outputs not every account's `terraform-core` has are optional and null when absent: `acm_cloudfront_certificate_arn` and `api_gateway_*`.
See the generated reference below for every output.

## Example

A runnable example lives in [examples/ctx.tf](../examples/ctx.tf).

```hcl
module "ctx" {
  source = "git::https://github.com/ebronkhorst94/terraform-shared.git//ctx?ref=v0.6.0"
}

resource "aws_lb_listener" "main" {
  load_balancer_arn = aws_lb.main.arn
  port              = 443
  protocol          = "HTTPS"
  certificate_arn   = module.ctx.acm_regional_certificate_arn

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.main.arn
  }
}

resource "aws_route53_record" "main" {
  zone_id = module.ctx.route53_zone_id
  name    = "api"
  type    = "A"

  alias {
    name                   = aws_lb.main.dns_name
    zone_id                = aws_lb.main.zone_id
    evaluate_target_health = true
  }
}
```

### Route on the shared HTTP API

```hcl
resource "aws_apigatewayv2_integration" "main" {
  api_id                 = module.ctx.api_gateway_id
  integration_type       = "AWS_PROXY"
  integration_uri        = module.lambda.alias_arn
  payload_format_version = "2.0"
}

resource "aws_apigatewayv2_route" "main" {
  api_id    = module.ctx.api_gateway_id
  route_key = "GET /items/{id}"
  target    = "integrations/${aws_apigatewayv2_integration.main.id}"
}

resource "aws_lambda_permission" "main" {
  statement_id  = "AllowSharedHttpApiInvoke"
  action        = "lambda:InvokeFunction"
  function_name = module.lambda.function_name
  qualifier     = module.lambda.alias_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${module.ctx.api_gateway_execution_arn}/*/*"
}
```

Route keys are unique per API, so stacks should claim a path prefix each.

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
| terraform | n/a |

## Modules

No modules.

## Resources

| Name | Type |
| ---- | ---- |
| [aws_caller_identity.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/caller_identity) | data source |
| [aws_region.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/region) | data source |
| [terraform_remote_state.main](https://registry.terraform.io/providers/hashicorp/terraform/latest/docs/data-sources/remote_state) | data source |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| state\_bucket | S3 bucket holding the terraform-core state. Null uses tf-backend-<account\_id> of the configured provider. | `string` | `null` | no |
| state\_key | Object key of the terraform-core state | `string` | `"terraform.tfstate"` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| account\_id | ID of the AWS account the context was read from |
| acm\_cloudfront\_certificate\_arn | ARN of the us-east-1 certificate for CloudFront distributions, null when the account has none |
| acm\_regional\_certificate\_arn | ARN of the regional certificate for resources in the provider's region |
| all | Full terraform-core outputs map for values not exposed individually |
| api\_gateway\_domain\_name | Custom domain of the shared HTTP API, null when the account has none |
| api\_gateway\_execution\_arn | Execution ARN of the shared HTTP API, for aws\_lambda\_permission source\_arn, null when the account has none |
| api\_gateway\_id | ID of the shared HTTP API to attach routes and integrations to, null when the account has none |
| api\_gateway\_stage\_name | Auto-deployed stage of the shared HTTP API, null when the account has none |
| api\_gateway\_url | Base URL of the shared HTTP API, null when the account has none |
| availability\_zones | Availability zones in use |
| data\_subnet\_ids | Map of availability zone to data subnet ID. No internet route. |
| ecs\_baseline\_security\_group\_id | ID of the baseline security group attached to every Fargate task |
| ecs\_cluster\_arn | ARN of the ECS cluster |
| ecs\_cluster\_name | Name of the ECS cluster |
| ecs\_internet\_egress\_security\_group\_id | ID of the opt-in internet egress security group |
| ecs\_log\_group\_name | Name of the cluster CloudWatch log group |
| ecs\_service\_connect\_namespace\_arn | ARN of the Service Connect HTTP namespace |
| ecs\_service\_connect\_namespace\_name | Name of the Service Connect HTTP namespace |
| nat\_public\_ip | Public IP of the NAT gateway, null when disabled |
| private\_subnet\_ids | Map of availability zone to private (app) subnet ID |
| public\_subnet\_ids | Map of availability zone to public subnet ID |
| region | Region of the configured provider |
| route53\_zone\_id | ID of the public hosted zone |
| route53\_zone\_name\_servers | Name servers of the public hosted zone, delegated manually at the registrar |
| vpc\_cidr | CIDR block of the VPC |
| vpc\_endpoints\_security\_group\_id | ID of the interface VPC endpoint security group |
| vpc\_id | ID of the VPC |
| vpc\_s3\_gateway\_prefix\_list\_id | Managed prefix list ID of the S3 gateway VPC endpoint |
<!-- END_TF_DOCS -->

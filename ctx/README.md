# ctx

Account context lookup. Reads the `terraform-core` remote state of the account the configured AWS provider points at and re-exports its foundation outputs (hosted zone, certificates, the VPC, the ECS cluster and the shared HTTP API), so workload stacks never hardcode IDs or wire up `terraform_remote_state` themselves.

## State resolution

- Bucket: `tf-backend-<account_id>` from the provider's caller identity; override with `state_bucket`.
- Key: `terraform.tfstate`; override with `state_key`.
- Region: the configured provider's region.

The caller needs `s3:GetObject` on the state object. The read uses the ambient credential chain (`AWS_PROFILE` / env credentials), like an S3 backend; a `profile` set only in the consumer's `provider` block does not apply.

## Outputs

Individual outputs mirror `terraform-core` outputs and fail at plan time if the target state does not expose them. `all` passes through the full outputs map, so foundation values not yet exposed individually are reachable via `module.ctx.all.<name>`. `account_id` and `region` describe where the context was read from and do not depend on the remote state. Outputs not every account's `terraform-core` has are optional and null when absent: `acm_cloudfront_certificate_arn` and `api_gateway_*`.

| Name | Description |
| ---- | ----------- |
| `account_id`, `region` | Where the context was read from |
| `route53_zone_id`, `route53_zone_name_servers` | Public hosted zone |
| `acm_regional_certificate_arn` | Regional wildcard certificate for resources in the provider's region |
| `acm_cloudfront_certificate_arn` | us-east-1 wildcard certificate for CloudFront |
| `vpc_id`, `vpc_cidr`, `availability_zones` | VPC |
| `public_subnet_ids`, `private_subnet_ids`, `data_subnet_ids` | Maps of availability zone to subnet ID. Private subnets host ECS tasks via the NAT gateway; data subnets have no internet route |
| `nat_public_ip` | Public IP of the NAT gateway, null when disabled |
| `vpc_endpoints_security_group_id`, `vpc_s3_gateway_prefix_list_id` | Interface endpoint security group and S3 gateway prefix list |
| `ecs_cluster_arn`, `ecs_cluster_name`, `ecs_log_group_name` | ECS Fargate cluster |
| `ecs_baseline_security_group_id`, `ecs_internet_egress_security_group_id` | Task security groups for `ecs-service` |
| `ecs_service_connect_namespace_arn`, `ecs_service_connect_namespace_name` | Service Connect namespace |
| `api_gateway_id`, `api_gateway_execution_arn` | Shared HTTP API; workload stacks own their routes, integrations and Lambda permissions |
| `api_gateway_stage_name` | `$default` stage, auto-deployed on route changes |
| `api_gateway_domain_name`, `api_gateway_url` | Custom domain (`api.<domain>`) and base URL |
| `all` | Full outputs map |

## Example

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

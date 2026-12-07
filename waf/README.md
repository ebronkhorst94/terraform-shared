# waf

Regional WAFv2 web ACL for Application Load Balancers. Rate limits by source IP, optionally
requires a header to be present, and delivers request logs to a dedicated CloudWatch group.

The default action is **allow**. Blocks are explicit, because the ALB listener is expected to
already reject unrouted paths and a default-block ACL adds a way to lock a service out of
itself during a rule change.

## Caveats

WAF inspects the HTTP upgrade request of a websocket connection and nothing after it. The
rate limit therefore counts connection attempts, not frames.

`required_header` checks presence only. It cannot verify a signature or any other value, so
it sheds unauthenticated scanner traffic but is not an authentication control.

`enable_common_rule_set` defaults to false. `AWSManagedRulesCommonRuleSet` body and size
rules reject large form posts and websocket upgrades; enable it with measured exclusions.

Authorization and cookie headers are always redacted from WAF logs. `redacted_headers` adds to that baseline rather than replacing it.

`rate_limit` defaults to 1000 requests per five-minute window, counted per source IP and scoped only to `protected_path_prefix`. Requests outside the prefix are not counted and not blocked. Since `protected_path_prefix` defaults to `/`, the limit applies site-wide by default.

## Usage

```hcl
module "waf" {
  source = "git::https://github.com/ebronkhorst94/terraform-shared.git//waf?ref=v0.6.0"

  name        = "example"
  environment = "staging"

  resource_arns = { alb = module.alb.arn }

  protected_path_prefix = "/v1/"
  required_header       = "X-Example-Signature"
  redacted_headers      = ["X-Example-Signature"]
}
```

A runnable example lives in [examples/waf.tf](../examples/waf.tf).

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
| [aws_cloudwatch_log_group.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/cloudwatch_log_group) | resource |
| [aws_cloudwatch_log_resource_policy.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/cloudwatch_log_resource_policy) | resource |
| [aws_wafv2_web_acl.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/wafv2_web_acl) | resource |
| [aws_wafv2_web_acl_association.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/wafv2_web_acl_association) | resource |
| [aws_wafv2_web_acl_logging_configuration.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/wafv2_web_acl_logging_configuration) | resource |
| [aws_caller_identity.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/caller_identity) | data source |
| [aws_iam_policy_document.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy_document) | data source |
| [aws_region.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/region) | data source |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| environment | Deployment environment, suffixed to resource names. | `string` | n/a | yes |
| name | Service name used as the resource name prefix. | `string` | n/a | yes |
| enable\_common\_rule\_set | Adds AWSManagedRulesCommonRuleSet. Its body and size rules reject large form posts and websocket upgrades, so enable it deliberately with measured exclusions. | `bool` | `false` | no |
| log\_retention\_days | Retention of the WAF log group. | `number` | `30` | no |
| protected\_path\_prefix | Path prefix the rate limit and header rules are scoped to. Requests outside it are not evaluated. | `string` | `"/"` | no |
| rate\_limit | Requests per five-minute window from one IP before it is blocked. | `number` | `1000` | no |
| redacted\_headers | Additional headers redacted from the WAF logs, on top of authorization and cookie which are always redacted. | `list(string)` | `[]` | no |
| required\_header | Header that must be present on requests under the protected path prefix. Null disables the rule. Presence only, the value is not inspected. | `string` | `null` | no |
| resource\_arns | Regional resource ARNs the web ACL is associated with, keyed by name. | `map(string)` | `{}` | no |
| tags | Tags applied to all resources. | `map(string)` | `{}` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| log\_group\_name | Name of the log group WAF delivers request logs to |
| web\_acl\_arn | ARN of the web ACL, for association with additional resources |
| web\_acl\_id | ID of the web ACL |
<!-- END_TF_DOCS -->

# lambda

Lambda function with its execution role, a pre-created JSON-format log group, and an alias that callers invoke. Terraform owns both the configuration and the code.

## Versions and alias

`publish = true`, so every apply that changes code or configuration publishes a new version, and the alias moves to it. Point schedules, event sources and invoke permissions at `alias_arn`, never the unqualified function. Rolling back is re-applying the previous package; an urgent rollback outside Terraform is `aws lambda update-alias --function-version <previous>`, which the next apply reverts.

## Access model

| Principal | Access |
| --------- | ------ |
| Execution role | `logs:CreateLogStream` / `logs:PutLogEvents` on its own log group, plus whatever `policy_json` grants |
| Execution role, with `vpc_config` | ENI management (`ec2:*NetworkInterface*`, `ec2:DescribeSubnets`, IP assignment), which has no resource-level scoping |

The role has no `logs:CreateLogGroup`; the module creates the group so retention is enforced from the first invocation.

## Networking

With `vpc_config = null` (the default) the function runs in AWS-managed networking with outbound internet access. With `vpc_config` set it gets no public IP, even in a public subnet. It then needs a NAT gateway for internet egress and VPC endpoints (or the NAT) for AWS APIs such as Secrets Manager.

## Caveats

- Old versions are never deleted; each one counts towards the account's 75 GB code storage quota. Negligible for small packages.
- `environment_variables` is visible in the console and in state. Pass secret names or ARNs and read the values at runtime.

## Example

```hcl
data "archive_file" "function" {
  type        = "zip"
  source_dir  = "${path.root}/src"
  output_path = "${path.root}/.build/function.zip"
}

data "aws_iam_policy_document" "application" {
  statement {
    actions   = ["secretsmanager:GetSecretValue"]
    resources = ["arn:aws:secretsmanager:eu-west-2:111111111111:secret:/secret/example-??????"]
  }
}

module "function" {
  source = "git::https://github.com/ebronkhorst94/terraform-shared.git//lambda?ref=v0.6.0"

  name        = "example"
  filename    = data.archive_file.function.output_path
  handler     = "example.handler.handler"
  policy_json = data.aws_iam_policy_document.application.json

  environment_variables = {
    SECRET_ID = "/secret/example"
  }
}
```

## Inputs

| Name | Type | Default | Description |
| ---- | ---- | ------- | ----------- |
| `name` | `string` | n/a | Function name; `<name>-<environment>` when `environment` is set |
| `environment` | `string` | `null` | Environment suffix; null leaves names unsuffixed |
| `description` | `string` | `null` | Function description |
| `filename` | `string` | n/a | Deployment package |
| `handler` | `string` | n/a | Function entrypoint |
| `runtime` | `string` | `"python3.13"` | Lambda runtime |
| `architecture` | `string` | `"arm64"` | `arm64` or `x86_64` |
| `memory_size` | `number` | `256` | Memory in MiB |
| `timeout` | `number` | `30` | Timeout in seconds |
| `reserved_concurrent_executions` | `number` | `-1` | Reserved concurrency; -1 unreserved |
| `environment_variables` | `map(string)` | `{}` | Non-sensitive environment variables |
| `policy_json` | `string` | `null` | Application permissions as policy document JSON |
| `vpc_config` | `object` | `null` | Subnets and security groups; null runs outside a VPC |
| `alias_name` | `string` | `"live"` | Alias callers invoke |
| `log_level` | `string` | `"INFO"` | Application log level |
| `log_retention_days` | `number` | `30` | Log group retention |
| `tags` | `map(string)` | `{}` | Tags for all resources |

## Outputs

| Name | Description |
| ---- | ----------- |
| `function_name`, `function_arn` | Function name and unqualified ARN |
| `alias_name`, `alias_arn` | Alias to invoke |
| `role_arn`, `role_name` | Execution role |
| `log_group_name`, `log_group_arn` | Function log group |

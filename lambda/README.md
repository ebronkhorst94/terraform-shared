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

A runnable example lives in [examples/lambda.tf](../examples/lambda.tf).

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
| [aws_iam_role.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role) | resource |
| [aws_iam_role_policy.application](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy) | resource |
| [aws_iam_role_policy.logs](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy) | resource |
| [aws_iam_role_policy.vpc](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy) | resource |
| [aws_lambda_alias.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/lambda_alias) | resource |
| [aws_lambda_function.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/lambda_function) | resource |
| [aws_iam_policy_document.assume_role](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy_document) | data source |
| [aws_iam_policy_document.logs](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy_document) | data source |
| [aws_iam_policy_document.vpc](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy_document) | data source |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| filename | Path to the deployment package. A changed package publishes a new version and moves the alias to it. | `string` | n/a | yes |
| handler | Function entrypoint, e.g. package.module.handler | `string` | n/a | yes |
| name | Function name. Used as the resource name, suffixed with -<environment> when environment is set. | `string` | n/a | yes |
| alias\_name | Name of the alias callers invoke, kept on the latest published version | `string` | `"live"` | no |
| architecture | Instruction set architecture of the function | `string` | `"arm64"` | no |
| description | Description of the function | `string` | `null` | no |
| environment | Deployment environment suffixed to resource names. Null leaves names unsuffixed, for accounts holding a single environment. | `string` | `null` | no |
| environment\_variables | Non-sensitive environment variables for the function. Pass secret identifiers, never secret values. | `map(string)` | `{}` | no |
| log\_level | Application log level emitted in the JSON log format | `string` | `"INFO"` | no |
| log\_retention\_days | Retention in days for the function log group | `number` | `30` | no |
| memory\_size | Memory in MiB; CPU scales with it | `number` | `256` | no |
| policy\_json | Rendered aws\_iam\_policy\_document JSON for the function's AWS access, including any secrets it reads. Null creates the role with logging permissions only. | `string` | `null` | no |
| reserved\_concurrent\_executions | Concurrency reserved for the function. -1 leaves it unreserved. | `number` | `-1` | no |
| runtime | Lambda runtime identifier | `string` | `"python3.13"` | no |
| tags | Tags applied to all resources | `map(string)` | `{}` | no |
| timeout | Maximum run time in seconds | `number` | `30` | no |
| vpc\_config | Subnets and security groups to attach the function to. Null runs it outside a VPC with AWS-managed outbound internet. Attached functions get no public IP and need a NAT or VPC endpoints for egress. | ```object({ subnet_ids = list(string) security_group_ids = list(string) })``` | `null` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| alias\_arn | ARN of the alias. Point schedules, triggers and invoke permissions here, not at the function. |
| alias\_name | Name of the alias callers invoke |
| function\_arn | Unqualified ARN of the function |
| function\_name | Name of the function |
| log\_group\_arn | ARN of the function log group |
| log\_group\_name | Name of the function log group |
| role\_arn | ARN of the execution role |
| role\_name | Name of the execution role |
<!-- END_TF_DOCS -->

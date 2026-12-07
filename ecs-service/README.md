# ecs-service

Fargate service (`<name>-<environment>`) with its own security group, execution role, task role and log group, registered in the cluster's Service Connect namespace.

## Network model

Each task gets three security groups:

| Security group | Source | Purpose |
| -------------- | ------ | ------- |
| `<name>-<environment>` | Created here | Service-specific paths from `connections` and `load_balancer` |
| Baseline | `baseline_security_group_id` (ctx) | HTTPS to VPC endpoints and S3 |
| Internet egress | `internet_egress_security_group_id` (ctx), optional | HTTPS via NAT for services calling third parties |

The calling service owns its connections: each `connections` entry creates egress on this service's group **and** ingress on the target group, so removing the caller removes both rules. `load_balancer` does the same in reverse (ALB egress + service ingress on `container_port`).

## IAM

- **Execution role** `<name>-execution-<environment>`: ECR image pull, writes to this service's log group, and `secretsmanager:GetSecretValue` on each secret in `secrets`. Used by ECS only.
- **Task role** `<name>-task-<environment>`: only `task_policy_json`. Applications reading secrets at runtime need `secretsmanager:GetSecretValue` (and `kms:Decrypt` for CMK-encrypted secrets) here. With `observability` set, the module attaches a second inline policy granting `aps:RemoteWrite` to the workspace and `xray:PutTraceSegments`; `task_policy_json` is left untouched.

No secrets or other AWS access is granted by default.

## Observability

Setting `observability` adds an ADOT collector sidecar that scrapes the application's Prometheus endpoint and remote-writes it to AMP, and receives OTLP spans on loopback and exports them to X-Ray. The collector configuration is rendered by the module and passed inline through `AOT_CONFIG_CONTENT`, so the image is the upstream ADOT collector unchanged and config changes ship as a task definition revision.

```hcl
observability = {
  collector_image      = "<account>.dkr.ecr.<region>.amazonaws.com/adot-collector@sha256:..."
  amp_workspace_arn    = module.ctx.all.amp_workspace_arn
  amp_remote_write_url = module.ctx.all.amp_remote_write_url
  sample_ratio         = 0.1
}
```

| Field | Default | Description |
| ---- | ---- | ---- |
| `collector_image` | — | Digest-pinned ADOT image. Mirror it into your own registry: Fargate cannot reach `public.ecr.aws` without internet egress. |
| `amp_workspace_arn` | — | Workspace the task role may write to |
| `amp_remote_write_url` | — | Signed remote-write endpoint |
| `management_port` | `container_port` | Port the Prometheus endpoint is served on |
| `scrape_interval` | `"30s"` | Scrape interval |
| `sample_ratio` | `1` | Fraction of requests traced, read by the application as `OTEL_SAMPLE_RATIO` |
| `cpu` / `memory` | `64` / `256` | Sidecar reservations, counted against the task size |

The module injects `OTEL_RESOURCE_ATTRIBUTES`, `OTEL_SAMPLE_RATIO` and `OTEL_TRACES_ENDPOINT` into the application container. The application is expected to expose `/actuator/prometheus` and export OTLP to `OTEL_TRACES_ENDPOINT`.

The sidecar is non-essential, so a collector failure does not stop the task — which also means a dead collector is silent. Alert on absent `up` series rather than on `up == 0`.

## Secrets

`secrets` injects Secrets Manager values as environment variables when the task starts, for applications that read configuration from the environment and cannot call Secrets Manager themselves. ECS reads them with the **execution** role, which the module grants `GetSecretValue` on each secret. The secret's resource and key policies must also allow that role: with the `secret` module, add `module.<service>.execution_role_arn` (or the ARN built from `<name>-execution-<environment>`) to `reader_principal_arns`.

```hcl
secrets = {
  API_KEY = module.api_key_secret.secret_arn
}
```

Values are read once at task start; rotating a secret needs a new deployment to take effect.

## Caveats

- Deploy targets before callers: a service referencing another's security group needs it to exist.
- The root filesystem is read-only by default (Security Hub ECS.5). Applications writing to local disk, such as Spring Boot's embedded Tomcat using `/tmp`, need `readonly_root_filesystem = false`.
- `enable_execute_command` needs an `ssmmessages` VPC endpoint or internet egress.
- Changing `image` rolls the service; the deployment circuit breaker rolls back failed deployments.
- The collector sidecar's `cpu` and `memory` come out of the task total. A 1024 MiB task leaves the JVM roughly 768 MiB once the default sidecar is added; raise `memory` if the application was already close to its limit.
- The VPC needs an `aps-workspaces` and an `xray` interface endpoint, or internet egress, for the sidecar to export.

## Example

A runnable example lives in [examples/ecs-service.tf](../examples/ecs-service.tf).

```hcl
module "ctx" {
  source = "git::https://github.com/ebronkhorst94/terraform-shared.git//ctx?ref=v0.6.0"
}

data "aws_security_group" "example_worker" {
  vpc_id = module.ctx.vpc_id
  name   = "example-worker-staging"
}

data "aws_iam_policy_document" "example_api" {
  statement {
    actions   = ["sqs:ReceiveMessage", "sqs:DeleteMessage"]
    resources = [aws_sqs_queue.webhooks.arn]
  }

  statement {
    actions   = ["secretsmanager:GetSecretValue"]
    resources = ["arn:aws:secretsmanager:eu-west-2:111111111111:secret:example/app-AbCdEf"]
  }
}

module "example_api" {
  source = "git::https://github.com/ebronkhorst94/terraform-shared.git//ecs-service?ref=v0.6.0"

  name                       = "example-api"
  environment                = "staging"
  cluster_arn                = module.ctx.ecs_cluster_arn
  vpc_id                     = module.ctx.vpc_id
  subnet_ids                 = values(module.ctx.private_subnet_ids)
  baseline_security_group_id = module.ctx.ecs_baseline_security_group_id
  image                      = "111111111111.dkr.ecr.eu-west-2.amazonaws.com/example-api@sha256:<digest>"
  ecr_registry_account_id    = "111111111111"

  connections = {
    example-worker = { security_group_id = data.aws_security_group.example_worker.id, port = 8080 }
  }

  task_policy_json = data.aws_iam_policy_document.example_api.json
}
```

A service calling third parties adds `internet_egress_security_group_id = module.ctx.ecs_internet_egress_security_group_id`.

## Enabling autoscaling_managed_desired_count on an existing service

Bumping the module ref with the flag off produces no diff (a `moved` block maps `aws_ecs_service.main` to `main[0]`).

Setting the flag on an existing service would otherwise replace it. Add a caller-side block in the same change:

```hcl
moved {
  from = module.<name>.aws_ecs_service.main[0]
  to   = module.<name>.aws_ecs_service.autoscaled[0]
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
| [aws_ecs_service.autoscaled](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ecs_service) | resource |
| [aws_ecs_service.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ecs_service) | resource |
| [aws_ecs_task_definition.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ecs_task_definition) | resource |
| [aws_iam_role.execution](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role) | resource |
| [aws_iam_role.task](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role) | resource |
| [aws_iam_role_policy.execution](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy) | resource |
| [aws_iam_role_policy.observability](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy) | resource |
| [aws_iam_role_policy.task](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy) | resource |
| [aws_security_group.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/security_group) | resource |
| [aws_vpc_security_group_egress_rule.connections](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/vpc_security_group_egress_rule) | resource |
| [aws_vpc_security_group_egress_rule.load_balancer](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/vpc_security_group_egress_rule) | resource |
| [aws_vpc_security_group_ingress_rule.connections](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/vpc_security_group_ingress_rule) | resource |
| [aws_vpc_security_group_ingress_rule.load_balancer](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/vpc_security_group_ingress_rule) | resource |
| [aws_caller_identity.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/caller_identity) | data source |
| [aws_iam_policy_document.ecs_tasks_assume](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy_document) | data source |
| [aws_iam_policy_document.execution](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy_document) | data source |
| [aws_iam_policy_document.observability](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy_document) | data source |
| [aws_region.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/region) | data source |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| baseline\_security\_group\_id | Baseline security group attached to every task (HTTPS to VPC endpoints and S3) | `string` | n/a | yes |
| cluster\_arn | ARN of the ECS cluster | `string` | n/a | yes |
| environment | Deployment environment, suffixed to resource names | `string` | n/a | yes |
| image | Full container image reference including tag or digest. Changing this rolls the service. | `string` | n/a | yes |
| name | Service name. Used for the container name, Service Connect DNS name and as the resource name prefix (<name>-<environment>). | `string` | n/a | yes |
| subnet\_ids | Private subnet IDs the tasks run in. Tasks never receive public IPs. | `list(string)` | n/a | yes |
| vpc\_id | ID of the VPC the service security group is created in | `string` | n/a | yes |
| autoscaling\_managed\_desired\_count | True when an autoscaling target owns the task count: desired\_count is only the initial value and later changes to it are ignored | `bool` | `false` | no |
| connections | Outbound connections keyed by target name. The module creates egress on the service security group and ingress on the target security group for the port. | ```map(object({ security_group_id = string port = number }))``` | `{}` | no |
| container\_port | Port the container listens on | `number` | `8080` | no |
| cpu | Task CPU units (256, 512, 1024, 2048, 4096, 8192, 16384) | `number` | `512` | no |
| cpu\_architecture | CPU architecture for the task | `string` | `"X86_64"` | no |
| desired\_count | Number of tasks to run | `number` | `1` | no |
| ecr\_registry\_account\_id | Account holding the ECR repositories. Null uses this account. | `string` | `null` | no |
| enable\_execute\_command | Allow ECS Exec sessions. Requires an ssmmessages VPC endpoint or internet egress. | `bool` | `false` | no |
| environment\_variables | Non-sensitive environment variables for the container | `map(string)` | `{}` | no |
| ephemeral\_storage\_gib | Task ephemeral storage in GiB. Null keeps the Fargate default (20 GiB). | `number` | `null` | no |
| fargate\_spot\_weight | Weight of FARGATE\_SPOT relative to FARGATE (weight 1). 0 keeps every task on on-demand capacity. | `number` | `0` | no |
| health\_check | Container health check. command is the full form, e.g. ["CMD-SHELL", "curl -f http://localhost:8080/actuator/health \|\| exit 1"]. | ```object({ command = list(string) interval = optional(number, 30) timeout = optional(number, 5) retries = optional(number, 3) start_period = optional(number, 60) })``` | `null` | no |
| health\_check\_grace\_period\_seconds | Seconds to ignore load balancer health checks after a task starts. Only applies with load\_balancer. | `number` | `60` | no |
| internet\_egress\_security\_group\_id | Shared internet egress security group. Set only for services calling third parties; null keeps the service off the internet. | `string` | `null` | no |
| load\_balancer | Target group to register the container with, and the ALB security group allowed to reach the container port. Null for internal-only services. | ```object({ target_group_arn = string security_group_id = string })``` | `null` | no |
| log\_retention\_days | Retention in days for the service log group | `number` | `30` | no |
| memory | Task memory in MiB. Must be a valid Fargate combination for the chosen CPU. | `number` | `1024` | no |
| observability | ADOT collector sidecar: scrapes the application's Prometheus endpoint to AMP and receives OTLP spans for X-Ray. Null runs the task without a sidecar. | ```object({ collector_image = string amp_workspace_arn = string amp_remote_write_url = string management_port = optional(number, null) scrape_interval = optional(string, "30s") sample_ratio = optional(number, 1) cpu = optional(number, 64) memory = optional(number, 256) })``` | `null` | no |
| readonly\_root\_filesystem | Mount the container root filesystem read-only. Set false for applications that write to local disk (e.g. /tmp). | `bool` | `true` | no |
| secrets | Secrets Manager values injected as environment variables at task start, keyed by variable name. Values are secret ARNs, optionally suffixed with :<json-key>:: to select one key. The execution role is granted GetSecretValue on each secret. | `map(string)` | `{}` | no |
| service\_connect\_register | Publish the service in the cluster's Service Connect namespace as <name>. False makes it client-only: it can call other services but cannot be called. | `bool` | `true` | no |
| stop\_timeout | Seconds ECS waits after SIGTERM before SIGKILL on the main container. Null keeps the ECS default (30s). Fargate max is 120. | `number` | `null` | no |
| tags | Tags applied to all resources | `map(string)` | `{}` | no |
| task\_policy\_json | Rendered aws\_iam\_policy\_document JSON for the application's AWS access, including any secrets it reads at runtime. Null creates the task role without permissions. | `string` | `null` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| execution\_role\_arn | ARN of the execution role |
| log\_group\_name | Name of the service log group |
| security\_group\_id | ID of the service security group. Reference it in other services' connections. |
| service\_arn | ARN of the ECS service |
| service\_connect\_dns\_name | Service Connect DNS name, null when the service is client-only |
| service\_name | Name of the ECS service |
| task\_definition\_arn | ARN (with revision) of the task definition |
| task\_role\_arn | ARN of the application task role |
| task\_role\_name | Name of the application task role |
<!-- END_TF_DOCS -->

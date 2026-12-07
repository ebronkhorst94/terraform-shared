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

## Inputs

| Name | Type | Default | Description |
| ---- | ---- | ------- | ----------- |
| `name` | `string` | n/a | Service name, container name and Service Connect DNS name |
| `environment` | `string` | n/a | Environment suffix |
| `cluster_arn` | `string` | n/a | ECS cluster ARN |
| `vpc_id` | `string` | n/a | VPC for the service security group |
| `subnet_ids` | `list(string)` | n/a | Private subnets |
| `baseline_security_group_id` | `string` | n/a | Baseline task security group |
| `internet_egress_security_group_id` | `string` | `null` | Shared internet egress group; null keeps the service off the internet |
| `ecr_registry_account_id` | `string` | `null` | Account ID holding the ECR repositories; null uses this account |
| `connections` | `map(object)` | `{}` | Target name to `{ security_group_id, port }` |
| `load_balancer` | `object` | `null` | `{ target_group_arn, security_group_id }` |
| `image` | `string` | n/a | Container image with tag or digest |
| `container_port` | `number` | `8080` | Container port |
| `cpu` / `memory` | `number` | `512` / `1024` | Fargate task size |
| `cpu_architecture` | `string` | `"X86_64"` | `X86_64` or `ARM64` |
| `desired_count` | `number` | `1` | Task count (initial value when `autoscaling_managed_desired_count` is true) |
| `autoscaling_managed_desired_count` | `bool` | `false` | Ignore later `desired_count` changes so an App Autoscaling target owns the count; see "Enabling autoscaling_managed_desired_count on an existing service" |
| `fargate_spot_weight` | `number` | `0` | FARGATE_SPOT weight against FARGATE |
| `environment_variables` | `map(string)` | `{}` | Plain environment variables |
| `secrets` | `map(string)` | `{}` | Variable name to secret ARN (optionally `:<json-key>::`), injected at task start |
| `task_policy_json` | `string` | `null` | Application permissions, including runtime secret reads |
| `health_check` | `object` | `null` | Container health check |
| `health_check_grace_period_seconds` | `number` | `60` | LB health check grace period |
| `readonly_root_filesystem` | `bool` | `true` | Read-only root filesystem; false for apps writing to local disk |
| `service_connect_register` | `bool` | `true` | Publish in Service Connect; false for client-only |
| `stop_timeout` | `number` | `null` | Seconds between SIGTERM and SIGKILL for the main container (2-120); null keeps the ECS default |
| `ephemeral_storage_gib` | `number` | `null` | Task ephemeral storage in GiB (21-200); null keeps the Fargate default of 20 |
| `enable_execute_command` | `bool` | `false` | ECS Exec |
| `log_retention_days` | `number` | `30` | Log retention |
| `observability` | `object` | `null` | ADOT collector sidecar; see below |
| `tags` | `map(string)` | `{}` | Tags |

## Outputs

| Name | Description |
| ---- | ----------- |
| `service_name`, `service_arn` | ECS service |
| `task_definition_arn` | Task definition with revision |
| `security_group_id` | Service security group, for other services' `connections` |
| `task_role_arn`, `task_role_name` | Application role |
| `execution_role_arn` | Execution role |
| `log_group_name` | Service log group |
| `service_connect_dns_name` | Service Connect name, null when client-only |

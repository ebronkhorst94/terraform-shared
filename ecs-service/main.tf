data "aws_caller_identity" "current" {}

data "aws_region" "current" {}

locals {
  service_name = "${var.name}-${var.environment}"
  account_id   = data.aws_caller_identity.current.account_id
  region       = data.aws_region.current.region

  # Drop any :<json-key>:<version-stage>:<version-id> selector; the first 7 ARN fields name the secret
  secret_arns = distinct([for v in values(var.secrets) : join(":", slice(split(":", v), 0, 7))])

  container_definition = merge(
    {
      name      = var.name
      image     = var.image
      essential = true

      portMappings = [{
        name          = "http"
        containerPort = var.container_port
        protocol      = "tcp"
      }]

      environment = [for k, v in merge(var.environment_variables, local.observability_environment) : { name = k, value = v }]
      secrets     = [for k, v in var.secrets : { name = k, valueFrom = v }]

      readonlyRootFilesystem = var.readonly_root_filesystem

      logConfiguration = {
        logDriver = "awslogs"
        options = {
          awslogs-group         = aws_cloudwatch_log_group.main.name
          awslogs-region        = local.region
          awslogs-stream-prefix = var.name
        }
      }
    },
    var.health_check == null ? {} : {
      healthCheck = {
        command     = var.health_check.command
        interval    = var.health_check.interval
        timeout     = var.health_check.timeout
        retries     = var.health_check.retries
        startPeriod = var.health_check.start_period
      }
    },
    var.stop_timeout == null ? {} : { stopTimeout = var.stop_timeout }
  )
}

resource "aws_ecs_task_definition" "main" {
  family                   = local.service_name
  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc"
  cpu                      = var.cpu
  memory                   = var.memory
  execution_role_arn       = aws_iam_role.execution.arn
  task_role_arn            = aws_iam_role.task.arn

  runtime_platform {
    operating_system_family = "LINUX"
    cpu_architecture        = var.cpu_architecture
  }

  container_definitions = jsonencode(concat([local.container_definition], local.observability_containers))

  dynamic "ephemeral_storage" {
    for_each = var.ephemeral_storage_gib != null ? { main = var.ephemeral_storage_gib } : {}

    content {
      size_in_gib = ephemeral_storage.value
    }
  }

  tags = merge(var.tags, { Name = local.service_name })
}

# keep main and autoscaled identical except count and lifecycle
moved {
  from = aws_ecs_service.main
  to   = aws_ecs_service.main[0]
}

resource "aws_ecs_service" "main" {
  count = var.autoscaling_managed_desired_count ? 0 : 1

  name            = local.service_name
  cluster         = var.cluster_arn
  task_definition = aws_ecs_task_definition.main.arn
  desired_count   = var.desired_count

  enable_execute_command            = var.enable_execute_command
  propagate_tags                    = "SERVICE"
  health_check_grace_period_seconds = var.load_balancer != null ? var.health_check_grace_period_seconds : null

  capacity_provider_strategy {
    capacity_provider = "FARGATE"
    weight            = 1
  }

  dynamic "capacity_provider_strategy" {
    for_each = var.fargate_spot_weight > 0 ? { FARGATE_SPOT = var.fargate_spot_weight } : {}

    content {
      capacity_provider = capacity_provider_strategy.key
      weight            = capacity_provider_strategy.value
    }
  }

  deployment_circuit_breaker {
    enable   = true
    rollback = true
  }

  network_configuration {
    subnets          = var.subnet_ids
    assign_public_ip = false
    security_groups = compact([
      aws_security_group.main.id,
      var.baseline_security_group_id,
      var.internet_egress_security_group_id,
    ])
  }

  dynamic "load_balancer" {
    for_each = var.load_balancer != null ? { main = var.load_balancer } : {}

    content {
      target_group_arn = load_balancer.value.target_group_arn
      container_name   = var.name
      container_port   = var.container_port
    }
  }

  service_connect_configuration {
    enabled = true

    dynamic "service" {
      for_each = var.service_connect_register ? toset(["http"]) : toset([])

      content {
        port_name      = service.value
        discovery_name = var.name

        client_alias {
          port     = var.container_port
          dns_name = var.name
        }
      }
    }
  }

  tags = merge(var.tags, { Name = local.service_name })
}

resource "aws_ecs_service" "autoscaled" {
  count = var.autoscaling_managed_desired_count ? 1 : 0

  name            = local.service_name
  cluster         = var.cluster_arn
  task_definition = aws_ecs_task_definition.main.arn
  desired_count   = var.desired_count

  enable_execute_command            = var.enable_execute_command
  propagate_tags                    = "SERVICE"
  health_check_grace_period_seconds = var.load_balancer != null ? var.health_check_grace_period_seconds : null

  capacity_provider_strategy {
    capacity_provider = "FARGATE"
    weight            = 1
  }

  dynamic "capacity_provider_strategy" {
    for_each = var.fargate_spot_weight > 0 ? { FARGATE_SPOT = var.fargate_spot_weight } : {}

    content {
      capacity_provider = capacity_provider_strategy.key
      weight            = capacity_provider_strategy.value
    }
  }

  deployment_circuit_breaker {
    enable   = true
    rollback = true
  }

  network_configuration {
    subnets          = var.subnet_ids
    assign_public_ip = false
    security_groups = compact([
      aws_security_group.main.id,
      var.baseline_security_group_id,
      var.internet_egress_security_group_id,
    ])
  }

  dynamic "load_balancer" {
    for_each = var.load_balancer != null ? { main = var.load_balancer } : {}

    content {
      target_group_arn = load_balancer.value.target_group_arn
      container_name   = var.name
      container_port   = var.container_port
    }
  }

  service_connect_configuration {
    enabled = true

    dynamic "service" {
      for_each = var.service_connect_register ? toset(["http"]) : toset([])

      content {
        port_name      = service.value
        discovery_name = var.name

        client_alias {
          port     = var.container_port
          dns_name = var.name
        }
      }
    }
  }

  tags = merge(var.tags, { Name = local.service_name })

  lifecycle {
    ignore_changes = [desired_count]
  }
}

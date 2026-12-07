mock_provider "aws" {
  override_during = plan

  mock_resource "aws_security_group" {
    defaults = {
      id = "sg-0000000000000000e"
    }
  }
}

override_data {
  target = data.aws_caller_identity.current
  values = {
    account_id = "111111111111"
  }
}

override_data {
  target = data.aws_region.current
  values = {
    region = "eu-west-2"
  }
}

override_data {
  target = data.aws_iam_policy_document.ecs_tasks_assume
  values = {
    json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}"
  }
}

override_data {
  target = data.aws_iam_policy_document.execution
  values = {
    json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}"
  }
}

override_data {
  target = data.aws_iam_policy_document.observability
  values = {
    json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}"
  }
}

variables {
  name                       = "example-api"
  environment                = "staging"
  cluster_arn                = "arn:aws:ecs:eu-west-2:111111111111:cluster/example"
  vpc_id                     = "vpc-0123456789abcdef0"
  subnet_ids                 = ["subnet-0000000000000000a", "subnet-0000000000000000b"]
  baseline_security_group_id = "sg-0000000000000000a"
  image                      = "111111111111.dkr.ecr.eu-west-2.amazonaws.com/example-api@sha256:0000000000000000000000000000000000000000000000000000000000000000"
}

run "defaults" {
  command = plan

  assert {
    condition     = aws_ecs_service.main[0].name == "example-api-staging" && length(aws_ecs_service.autoscaled) == 0
    error_message = "service must be named <name>-<environment>"
  }

  assert {
    condition     = aws_ecs_service.main[0].network_configuration[0].assign_public_ip == false
    error_message = "tasks must never receive a public IP"
  }

  assert {
    condition     = toset(aws_ecs_service.main[0].network_configuration[0].subnets) == toset(["subnet-0000000000000000a", "subnet-0000000000000000b"])
    error_message = "tasks must run in the given subnets"
  }

  assert {
    condition     = aws_ecs_service.main[0].network_configuration[0].security_groups == toset(["sg-0000000000000000e", "sg-0000000000000000a"])
    error_message = "tasks must get the service and baseline security groups only, without internet egress by default"
  }

  assert {
    condition     = jsondecode(aws_ecs_task_definition.main.container_definitions)[0].readonlyRootFilesystem == true
    error_message = "root filesystem must be read-only by default"
  }

  assert {
    condition     = length(jsondecode(aws_ecs_task_definition.main.container_definitions)[0].secrets) == 0
    error_message = "no secrets must be injected by default"
  }

  assert {
    condition     = length([for s in data.aws_iam_policy_document.execution.statement : s if s.sid == "Secrets"]) == 0
    error_message = "execution role must not get GetSecretValue without secrets"
  }

  assert {
    condition     = aws_ecs_service.main[0].enable_execute_command == false
    error_message = "ECS Exec must be disabled by default"
  }

  assert {
    condition     = length(aws_vpc_security_group_ingress_rule.connections) == 0 && length(aws_vpc_security_group_ingress_rule.load_balancer) == 0
    error_message = "service security group must have no ingress by default"
  }

  assert {
    condition     = length(aws_iam_role_policy.task) == 0 && length(aws_iam_role_policy.observability) == 0
    error_message = "task role must have no permissions by default"
  }
}

run "secrets_scoped" {
  command = plan

  variables {
    secrets = {
      API_KEY  = "arn:aws:secretsmanager:eu-west-2:111111111111:secret:example/api-AbCdEf"
      PASSWORD = "arn:aws:secretsmanager:eu-west-2:111111111111:secret:example/db-GhIjKl:password::"
      USERNAME = "arn:aws:secretsmanager:eu-west-2:111111111111:secret:example/db-GhIjKl:username::"
    }
  }

  assert {
    condition = toset(one([for s in data.aws_iam_policy_document.execution.statement : s.resources if s.sid == "Secrets"])) == toset([
      "arn:aws:secretsmanager:eu-west-2:111111111111:secret:example/api-AbCdEf",
      "arn:aws:secretsmanager:eu-west-2:111111111111:secret:example/db-GhIjKl",
    ])
    error_message = "execution role must get GetSecretValue on exactly the provided secrets"
  }

  assert {
    condition     = toset(one([for s in data.aws_iam_policy_document.execution.statement : s.actions if s.sid == "Secrets"])) == toset(["secretsmanager:GetSecretValue"])
    error_message = "execution role secrets statement must only allow GetSecretValue"
  }

  assert {
    condition     = length(jsondecode(aws_ecs_task_definition.main.container_definitions)[0].secrets) == 3
    error_message = "secrets must be injected into the container"
  }
}

run "ingress_from_security_groups_only" {
  command = plan

  variables {
    connections = {
      example-worker = { security_group_id = "sg-0000000000000000c", port = 8080 }
    }
    load_balancer = {
      target_group_arn  = "arn:aws:elasticloadbalancing:eu-west-2:111111111111:targetgroup/example/0123456789abcdef"
      security_group_id = "sg-0000000000000000d"
    }
  }

  assert {
    condition     = alltrue([for r in concat(values(aws_vpc_security_group_ingress_rule.connections), values(aws_vpc_security_group_ingress_rule.load_balancer)) : r.cidr_ipv4 == null && r.cidr_ipv6 == null && r.prefix_list_id == null])
    error_message = "ingress rules must never allow CIDR ranges such as 0.0.0.0/0 or ::/0"
  }

  assert {
    condition     = aws_vpc_security_group_ingress_rule.load_balancer["main"].referenced_security_group_id == "sg-0000000000000000d" && aws_vpc_security_group_ingress_rule.load_balancer["main"].from_port == 8080
    error_message = "service ingress must only come from the load balancer security group on the container port"
  }

  assert {
    condition     = alltrue([for r in values(aws_vpc_security_group_egress_rule.connections) : r.cidr_ipv4 == null && r.cidr_ipv6 == null])
    error_message = "connection egress must reference security groups, not CIDR ranges"
  }
}

run "readonly_root_filesystem_opt_out" {
  command = plan

  variables {
    readonly_root_filesystem = false
  }

  assert {
    condition     = jsondecode(aws_ecs_task_definition.main.container_definitions)[0].readonlyRootFilesystem == false
    error_message = "readonly_root_filesystem = false must be honoured"
  }
}

run "autoscaled" {
  command = plan

  variables {
    autoscaling_managed_desired_count = true
  }

  assert {
    condition     = length(aws_ecs_service.main) == 0 && aws_ecs_service.autoscaled[0].network_configuration[0].assign_public_ip == false
    error_message = "autoscaled service must never assign a public IP"
  }
}

run "observability" {
  command = plan

  variables {
    observability = {
      collector_image      = "111111111111.dkr.ecr.eu-west-2.amazonaws.com/adot-collector@sha256:0000000000000000000000000000000000000000000000000000000000000000"
      amp_workspace_arn    = "arn:aws:aps:eu-west-2:111111111111:workspace/ws-example"
      amp_remote_write_url = "https://aps-workspaces.eu-west-2.amazonaws.com/workspaces/ws-example/api/v1/remote_write"
    }
  }

  assert {
    condition     = one([for s in data.aws_iam_policy_document.observability[0].statement : s.resources if s.sid == "RemoteWriteMetrics"]) == toset(["arn:aws:aps:eu-west-2:111111111111:workspace/ws-example"])
    error_message = "task role must only remote-write to the given workspace"
  }

  assert {
    condition     = length(jsondecode(aws_ecs_task_definition.main.container_definitions)) == 2
    error_message = "collector sidecar must be added"
  }
}

run "invalid_name" {
  command = plan

  variables {
    name = "Invalid_Name"
  }

  expect_failures = [var.name]
}

run "invalid_cpu_architecture" {
  command = plan

  variables {
    cpu_architecture = "AMD64"
  }

  expect_failures = [var.cpu_architecture]
}

run "invalid_secret_arn" {
  command = plan

  variables {
    secrets = {
      API_KEY = "example/api"
    }
  }

  expect_failures = [var.secrets]
}

run "invalid_ecr_registry_account_id" {
  command = plan

  variables {
    ecr_registry_account_id = "1234"
  }

  expect_failures = [var.ecr_registry_account_id]
}

run "invalid_target_group_arn" {
  command = plan

  variables {
    load_balancer = {
      target_group_arn  = "example-target-group"
      security_group_id = "sg-0000000000000000d"
    }
  }

  expect_failures = [var.load_balancer]
}

run "invalid_observability_sample_ratio" {
  command = plan

  variables {
    observability = {
      collector_image      = "111111111111.dkr.ecr.eu-west-2.amazonaws.com/adot-collector@sha256:0000000000000000000000000000000000000000000000000000000000000000"
      amp_workspace_arn    = "arn:aws:aps:eu-west-2:111111111111:workspace/ws-example"
      amp_remote_write_url = "https://aps-workspaces.eu-west-2.amazonaws.com/workspaces/ws-example/api/v1/remote_write"
      sample_ratio         = 1.5
    }
  }

  expect_failures = [var.observability]
}

run "invalid_observability_collector_image" {
  command = plan

  variables {
    observability = {
      collector_image      = "111111111111.dkr.ecr.eu-west-2.amazonaws.com/adot-collector:latest"
      amp_workspace_arn    = "arn:aws:aps:eu-west-2:111111111111:workspace/ws-example"
      amp_remote_write_url = "https://aps-workspaces.eu-west-2.amazonaws.com/workspaces/ws-example/api/v1/remote_write"
    }
  }

  expect_failures = [var.observability]
}

run "invalid_observability_amp_workspace_arn" {
  command = plan

  variables {
    observability = {
      collector_image      = "111111111111.dkr.ecr.eu-west-2.amazonaws.com/adot-collector@sha256:0000000000000000000000000000000000000000000000000000000000000000"
      amp_workspace_arn    = "ws-example"
      amp_remote_write_url = "https://aps-workspaces.eu-west-2.amazonaws.com/workspaces/ws-example/api/v1/remote_write"
    }
  }

  expect_failures = [var.observability]
}

run "invalid_stop_timeout" {
  command = plan

  variables {
    stop_timeout = 121
  }

  expect_failures = [var.stop_timeout]
}

run "invalid_ephemeral_storage_gib" {
  command = plan

  variables {
    ephemeral_storage_gib = 20
  }

  expect_failures = [var.ephemeral_storage_gib]
}

mock_provider "aws" {}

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
  target = data.terraform_remote_state.main
  values = {
    outputs = {
      route53_zone_id                       = "Z0000000000EXAMPLE"
      route53_zone_name_servers             = ["ns-1.example.com", "ns-2.example.com"]
      acm_regional_certificate_arn          = "arn:aws:acm:eu-west-2:111111111111:certificate/00000000-0000-0000-0000-000000000000"
      vpc_id                                = "vpc-0123456789abcdef0"
      vpc_cidr                              = "10.0.0.0/16"
      availability_zones                    = ["eu-west-2a", "eu-west-2b"]
      public_subnet_ids                     = { "eu-west-2a" = "subnet-0000000000000000a", "eu-west-2b" = "subnet-0000000000000000b" }
      private_subnet_ids                    = { "eu-west-2a" = "subnet-0000000000000001a", "eu-west-2b" = "subnet-0000000000000001b" }
      data_subnet_ids                       = { "eu-west-2a" = "subnet-0000000000000002a", "eu-west-2b" = "subnet-0000000000000002b" }
      nat_public_ip                         = "203.0.113.10"
      vpc_endpoints_security_group_id       = "sg-0000000000000000a"
      vpc_s3_gateway_prefix_list_id         = "pl-00000000"
      ecs_cluster_arn                       = "arn:aws:ecs:eu-west-2:111111111111:cluster/example"
      ecs_cluster_name                      = "example"
      ecs_baseline_security_group_id        = "sg-0000000000000000b"
      ecs_internet_egress_security_group_id = "sg-0000000000000000c"
      ecs_service_connect_namespace_arn     = "arn:aws:servicediscovery:eu-west-2:111111111111:namespace/ns-example"
      ecs_service_connect_namespace_name    = "example"
      ecs_log_group_name                    = "/ecs/example"
    }
  }
}

run "defaults" {
  command = plan

  assert {
    condition     = data.terraform_remote_state.main.config.bucket == "tf-backend-111111111111"
    error_message = "state bucket must default to tf-backend-<account_id>"
  }

  assert {
    condition     = data.terraform_remote_state.main.config.key == "terraform.tfstate"
    error_message = "state key must default to terraform.tfstate"
  }

  assert {
    condition     = data.terraform_remote_state.main.config.region == "eu-west-2"
    error_message = "state must be read from the provider region"
  }

  assert {
    condition     = output.account_id == "111111111111" && output.region == "eu-west-2"
    error_message = "account_id and region must come from the provider"
  }

  assert {
    condition     = output.vpc_id == "vpc-0123456789abcdef0" && output.vpc_cidr == "10.0.0.0/16"
    error_message = "VPC outputs must map through from remote state"
  }

  assert {
    condition     = output.private_subnet_ids["eu-west-2a"] == "subnet-0000000000000001a" && length(output.data_subnet_ids) == 2
    error_message = "subnet outputs must map through from remote state"
  }

  assert {
    condition     = output.ecs_cluster_arn == "arn:aws:ecs:eu-west-2:111111111111:cluster/example" && output.ecs_baseline_security_group_id == "sg-0000000000000000b"
    error_message = "ECS outputs must map through from remote state"
  }

  assert {
    condition     = output.route53_zone_id == "Z0000000000EXAMPLE" && output.acm_regional_certificate_arn == "arn:aws:acm:eu-west-2:111111111111:certificate/00000000-0000-0000-0000-000000000000"
    error_message = "zone and certificate outputs must map through from remote state"
  }

  assert {
    condition     = output.acm_cloudfront_certificate_arn == null && output.api_gateway_id == null
    error_message = "optional outputs absent from remote state must be null"
  }

  assert {
    condition     = output.all.ecs_log_group_name == "/ecs/example"
    error_message = "all must expose the full outputs map"
  }
}

run "state_overrides" {
  command = plan

  variables {
    state_bucket = "example-state-bucket"
    state_key    = "core/terraform.tfstate"
  }

  assert {
    condition     = data.terraform_remote_state.main.config.bucket == "example-state-bucket"
    error_message = "state_bucket override must take effect"
  }

  assert {
    condition     = data.terraform_remote_state.main.config.key == "core/terraform.tfstate"
    error_message = "state_key override must take effect"
  }
}

run "invalid_state_bucket" {
  command = plan

  variables {
    state_bucket = "Invalid_Bucket"
  }

  expect_failures = [var.state_bucket]
}

run "invalid_state_key" {
  command = plan

  variables {
    state_key = ""
  }

  expect_failures = [var.state_key]
}

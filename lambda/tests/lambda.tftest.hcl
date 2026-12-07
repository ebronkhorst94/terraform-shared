mock_provider "aws" {
  mock_resource "aws_iam_role" {
    defaults = {
      arn = "arn:aws:iam::111111111111:role/example"
    }
  }

  mock_resource "aws_cloudwatch_log_group" {
    defaults = {
      arn = "arn:aws:logs:eu-west-2:111111111111:log-group:/aws/lambda/example"
    }
  }

  mock_resource "aws_lambda_function" {
    defaults = {
      arn     = "arn:aws:lambda:eu-west-2:111111111111:function:example"
      version = "1"
    }
  }
}

override_data {
  target = data.aws_iam_policy_document.assume_role
  values = {
    json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}"
  }
}

override_data {
  target = data.aws_iam_policy_document.logs
  values = {
    json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}"
  }
}

override_data {
  target = data.aws_iam_policy_document.vpc
  values = {
    json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}"
  }
}

variables {
  name     = "example"
  filename = "versions.tf"
  handler  = "example.handler.handler"
}

run "defaults" {
  command = plan

  assert {
    condition     = aws_lambda_function.main.function_name == "example"
    error_message = "function name must be name when environment is null"
  }

  assert {
    condition     = aws_iam_role.main.name == "example"
    error_message = "execution role must be created with the function name"
  }

  assert {
    condition     = one(data.aws_iam_policy_document.assume_role.statement[0].principals).identifiers == toset(["lambda.amazonaws.com"])
    error_message = "execution role must only be assumable by Lambda"
  }

  assert {
    condition     = aws_cloudwatch_log_group.main.name == "/aws/lambda/example" && aws_cloudwatch_log_group.main.retention_in_days == 30
    error_message = "log group must exist with retention"
  }

  assert {
    condition     = aws_lambda_function.main.logging_config[0].log_format == "JSON" && aws_lambda_function.main.logging_config[0].log_group == "/aws/lambda/example"
    error_message = "function must log JSON to its own log group"
  }

  assert {
    condition     = toset(data.aws_iam_policy_document.logs.statement[0].actions) == toset(["logs:CreateLogStream", "logs:PutLogEvents"])
    error_message = "execution role must only get log stream and put permissions"
  }

  assert {
    condition     = length(aws_lambda_function.main.vpc_config) == 0 && length(aws_iam_role_policy.vpc) == 0
    error_message = "VPC config and ENI permissions must be absent without vpc_config"
  }

  assert {
    condition     = length(aws_iam_role_policy.application) == 0
    error_message = "no application policy without policy_json"
  }

  assert {
    condition     = aws_lambda_function.main.publish == true
    error_message = "function must publish versions"
  }

  assert {
    condition     = aws_lambda_alias.main.name == "live" && aws_lambda_alias.main.function_name == "example"
    error_message = "alias must be live on the function"
  }
}

run "environment_suffix" {
  command = plan

  variables {
    environment = "staging"
  }

  assert {
    condition     = aws_lambda_function.main.function_name == "example-staging" && aws_iam_role.main.name == "example-staging"
    error_message = "names must be suffixed with environment"
  }
}

run "vpc_attached" {
  command = plan

  variables {
    vpc_config = {
      subnet_ids         = ["subnet-0000000000000000a"]
      security_group_ids = ["sg-0000000000000000a"]
    }
    policy_json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}"
  }

  assert {
    condition     = toset(aws_lambda_function.main.vpc_config[0].subnet_ids) == toset(["subnet-0000000000000000a"])
    error_message = "function must attach to the given subnets"
  }

  assert {
    condition     = length(aws_iam_role_policy.vpc) == 1
    error_message = "ENI permissions must be granted with vpc_config"
  }

  assert {
    condition     = length(aws_iam_role_policy.application) == 1
    error_message = "application policy must be attached with policy_json"
  }
}

run "alias_targets_published_version" {
  command = apply

  assert {
    condition     = aws_lambda_alias.main.function_version == aws_lambda_function.main.version
    error_message = "alias must target the published version"
  }
}

run "invalid_name" {
  command = plan

  variables {
    name = "Invalid_Name"
  }

  expect_failures = [var.name]
}

run "invalid_architecture" {
  command = plan

  variables {
    architecture = "arm"
  }

  expect_failures = [var.architecture]
}

run "invalid_timeout" {
  command = plan

  variables {
    timeout = 901
  }

  expect_failures = [var.timeout]
}

run "invalid_log_level" {
  command = plan

  variables {
    log_level = "VERBOSE"
  }

  expect_failures = [var.log_level]
}

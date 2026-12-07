mock_provider "aws" {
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
    target = data.aws_iam_policy_document.main
    values = {
      json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}"
    }
  }

  override_resource {
    target          = aws_wafv2_web_acl.main
    override_during = plan
    values = {
      arn = "arn:aws:wafv2:eu-west-2:111111111111:regional/webacl/example-test/00000000-0000-0000-0000-000000000000"
    }
  }

  override_resource {
    target          = aws_cloudwatch_log_group.main
    override_during = plan
    values = {
      arn = "arn:aws:logs:eu-west-2:111111111111:log-group:aws-waf-logs-example-test"
    }
  }
}

variables {
  name        = "example"
  environment = "test"
}

run "defaults" {
  command = plan

  assert {
    condition     = aws_wafv2_web_acl.main.name == "example-test"
    error_message = "Web ACL must be named <name>-<environment>."
  }

  assert {
    condition     = aws_wafv2_web_acl.main.scope == "REGIONAL"
    error_message = "Web ACL must be regional."
  }

  assert {
    condition     = length(aws_wafv2_web_acl.main.default_action[0].allow) == 1 && length(aws_wafv2_web_acl.main.default_action[0].block) == 0
    error_message = "Default action must be allow."
  }

  assert {
    condition     = length([for rule in aws_wafv2_web_acl.main.rule : rule if rule.name == "rate-limit"]) == 1
    error_message = "A rate-limit rule must exist."
  }

  assert {
    condition     = [for rule in aws_wafv2_web_acl.main.rule : rule.statement[0].rate_based_statement[0].limit if rule.name == "rate-limit"][0] == 1000
    error_message = "Rate limit must default to 1000."
  }

  assert {
    condition     = [for rule in aws_wafv2_web_acl.main.rule : rule.statement[0].rate_based_statement[0].aggregate_key_type if rule.name == "rate-limit"][0] == "IP"
    error_message = "Rate limit must aggregate by source IP."
  }

  assert {
    condition     = length([for rule in aws_wafv2_web_acl.main.rule : rule if rule.name == "rate-limit" && length(rule.action[0].block) == 1]) == 1
    error_message = "Rate-limit rule must block."
  }

  assert {
    condition     = length(aws_wafv2_web_acl.main.rule) == 1
    error_message = "Only the rate-limit rule is created by default."
  }

  assert {
    condition     = aws_cloudwatch_log_group.main.name == "aws-waf-logs-example-test"
    error_message = "Log group name must start with aws-waf-logs-."
  }

  assert {
    condition     = aws_cloudwatch_log_group.main.retention_in_days == 30
    error_message = "Log retention must default to 30 days."
  }

  assert {
    condition     = aws_wafv2_web_acl_logging_configuration.main.resource_arn == aws_wafv2_web_acl.main.arn
    error_message = "Logging configuration must target the module's web ACL."
  }

  assert {
    condition     = tolist(aws_wafv2_web_acl_logging_configuration.main.log_destination_configs) == tolist([aws_cloudwatch_log_group.main.arn])
    error_message = "Logging configuration must deliver only to the module's log group."
  }

  assert {
    condition     = toset([for field in aws_wafv2_web_acl_logging_configuration.main.redacted_fields : field.single_header[0].name]) == toset(["authorization", "cookie"])
    error_message = "Authorization and cookie headers must always be redacted."
  }

  assert {
    condition     = length(aws_wafv2_web_acl_association.main) == 0
    error_message = "No associations by default."
  }
}

run "log_delivery_policy" {
  command = plan

  assert {
    condition     = aws_cloudwatch_log_resource_policy.main.policy_name == "aws-waf-logs-example-test"
    error_message = "Log resource policy must be named after the log group."
  }

  assert {
    condition     = tolist(data.aws_iam_policy_document.main.statement[0].principals)[0].identifiers == toset(["delivery.logs.amazonaws.com"])
    error_message = "Only the log delivery service may write to the log group."
  }

  assert {
    condition     = toset([for c in data.aws_iam_policy_document.main.statement[0].condition : c.variable]) == toset(["aws:SourceAccount", "aws:SourceArn"])
    error_message = "Log delivery must be scoped by aws:SourceAccount and aws:SourceArn."
  }
}

run "custom_rules" {
  command = plan

  variables {
    rate_limit             = 500
    protected_path_prefix  = "/v1/"
    required_header        = "X-Example-Signature"
    redacted_headers       = ["X-Example-Signature"]
    enable_common_rule_set = true
    log_retention_days     = 90
    resource_arns = {
      alb = "arn:aws:elasticloadbalancing:eu-west-2:111111111111:loadbalancer/app/example/0123456789abcdef"
    }
  }

  assert {
    condition     = [for rule in aws_wafv2_web_acl.main.rule : rule.statement[0].rate_based_statement[0].limit if rule.name == "rate-limit"][0] == 500
    error_message = "Rate limit must use the configured value."
  }

  assert {
    condition     = [for rule in aws_wafv2_web_acl.main.rule : rule.statement[0].rate_based_statement[0].scope_down_statement[0].byte_match_statement[0].search_string if rule.name == "rate-limit"][0] == "/v1/"
    error_message = "Rate limit must be scoped to the protected path prefix."
  }

  assert {
    condition     = toset([for rule in aws_wafv2_web_acl.main.rule : rule.name]) == toset(["rate-limit", "require-header", "common-rule-set"])
    error_message = "Header and common rule set rules must be created when enabled."
  }

  assert {
    condition     = [for rule in aws_wafv2_web_acl.main.rule : rule.statement[0].and_statement[0].statement[1].not_statement[0].statement[0].size_constraint_statement[0].field_to_match[0].single_header[0].name if rule.name == "require-header"][0] == "x-example-signature"
    error_message = "Required header must be matched lower-cased."
  }

  assert {
    condition     = toset([for field in aws_wafv2_web_acl_logging_configuration.main.redacted_fields : field.single_header[0].name]) == toset(["authorization", "cookie", "x-example-signature"])
    error_message = "Additional redacted headers must be added to the baseline."
  }

  assert {
    condition     = aws_cloudwatch_log_group.main.retention_in_days == 90
    error_message = "Log retention must use the configured value."
  }

  assert {
    condition     = aws_wafv2_web_acl_association.main["alb"].web_acl_arn == aws_wafv2_web_acl.main.arn
    error_message = "Association must attach the module's web ACL."
  }
}

run "invalid_name" {
  command = plan

  variables {
    name = "example site"
  }

  expect_failures = [var.name]
}

run "invalid_environment" {
  command = plan

  variables {
    environment = "test/env"
  }

  expect_failures = [var.environment]
}

run "invalid_resource_arns" {
  command = plan

  variables {
    resource_arns = { alb = "example-alb" }
  }

  expect_failures = [var.resource_arns]
}

run "invalid_protected_path_prefix" {
  command = plan

  variables {
    protected_path_prefix = "v1/"
  }

  expect_failures = [var.protected_path_prefix]
}

run "invalid_required_header" {
  command = plan

  variables {
    required_header = "X Example"
  }

  expect_failures = [var.required_header]
}

run "rate_limit_too_low" {
  command = plan

  variables {
    rate_limit = 9
  }

  expect_failures = [var.rate_limit]
}

run "rate_limit_too_high" {
  command = plan

  variables {
    rate_limit = 2000000001
  }

  expect_failures = [var.rate_limit]
}

run "rate_limit_fractional" {
  command = plan

  variables {
    rate_limit = 100.5
  }

  expect_failures = [var.rate_limit]
}

run "invalid_redacted_headers" {
  command = plan

  variables {
    redacted_headers = ["X Example"]
  }

  expect_failures = [var.redacted_headers]
}

run "invalid_log_retention_days" {
  command = plan

  variables {
    log_retention_days = 31
  }

  expect_failures = [var.log_retention_days]
}

locals {
  function_name = var.environment == null ? var.name : "${var.name}-${var.environment}"
}

resource "aws_lambda_function" "main" {
  #checkov:skip=CKV_AWS_116:DLQ applies only to async invocation; failure destinations are configured by the caller
  #checkov:skip=CKV_AWS_173:Environment variables use the Lambda service key; secrets are read from Secrets Manager, not env
  #checkov:skip=CKV_AWS_272:Code signing depends on the consumer's build pipeline and signing profile
  #checkov:skip=CKV_AWS_50:X-Ray tracing is a consumer choice with per-trace cost
  function_name = local.function_name
  description   = var.description
  role          = aws_iam_role.main.arn

  filename         = var.filename
  source_code_hash = filebase64sha256(var.filename)
  handler          = var.handler
  runtime          = var.runtime
  architectures    = [var.architecture]
  memory_size      = var.memory_size
  timeout          = var.timeout
  publish          = true

  reserved_concurrent_executions = var.reserved_concurrent_executions

  dynamic "environment" {
    for_each = length(var.environment_variables) > 0 ? { main = var.environment_variables } : {}

    content {
      variables = environment.value
    }
  }

  dynamic "vpc_config" {
    for_each = var.vpc_config != null ? { main = var.vpc_config } : {}

    content {
      subnet_ids         = vpc_config.value.subnet_ids
      security_group_ids = vpc_config.value.security_group_ids
    }
  }

  logging_config {
    log_format            = "JSON"
    log_group             = aws_cloudwatch_log_group.main.name
    application_log_level = var.log_level
    system_log_level      = "INFO"
  }

  tags = merge(var.tags, { Name = local.function_name })

  depends_on = [aws_iam_role_policy.logs]
}

resource "aws_lambda_alias" "main" {
  name             = var.alias_name
  function_name    = aws_lambda_function.main.function_name
  function_version = aws_lambda_function.main.version
}

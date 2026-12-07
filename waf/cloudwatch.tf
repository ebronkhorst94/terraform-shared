resource "aws_cloudwatch_log_group" "main" {
  #checkov:skip=CKV_AWS_158:Log groups use CloudWatch service-side encryption; a per-log-group CMK is a consumer decision
  #checkov:skip=CKV_AWS_338:Retention is the log_retention_days input; the 30-day default avoids imposing 1-year storage cost
  name              = "aws-waf-logs-${local.name}"
  retention_in_days = var.log_retention_days
  tags              = var.tags
}

resource "aws_wafv2_web_acl_logging_configuration" "main" {
  resource_arn            = aws_wafv2_web_acl.main.arn
  log_destination_configs = [aws_cloudwatch_log_group.main.arn]

  dynamic "redacted_fields" {
    for_each = local.redacted_headers

    content {
      single_header {
        name = redacted_fields.value
      }
    }
  }

  depends_on = [aws_cloudwatch_log_resource_policy.main]
}

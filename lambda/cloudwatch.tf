resource "aws_cloudwatch_log_group" "main" {
  #checkov:skip=CKV_AWS_158:Log groups use CloudWatch service-side encryption; a per-log-group CMK is a consumer decision
  #checkov:skip=CKV_AWS_338:Retention is the log_retention_days input; the 30-day default avoids imposing 1-year storage cost
  name              = "/aws/lambda/${local.function_name}"
  retention_in_days = var.log_retention_days

  tags = merge(var.tags, { Name = local.function_name })
}

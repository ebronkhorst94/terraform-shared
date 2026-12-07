data "aws_caller_identity" "current" {}

locals {
  account_id = data.aws_caller_identity.current.account_id

  # Every secret lives under one prefix so console and CLI listings group by owner
  # and IAM policies can scope with a single /secret/* wildcard
  secret_name = "/secret/${var.name}"

  kms_key_arn = var.create_kms_key ? module.kms[0].key_arn : var.kms_key_arn
}

resource "aws_secretsmanager_secret" "main" {
  #checkov:skip=CKV2_AWS_57:Values are set out of band (ADR-0004); rotation Lambdas are secret-specific and configured by the consumer
  name                    = local.secret_name
  description             = var.description
  kms_key_id              = local.kms_key_arn
  recovery_window_in_days = var.recovery_window_days
  tags                    = var.tags
}

resource "aws_secretsmanager_secret_version" "main" {
  secret_id     = aws_secretsmanager_secret.main.id
  secret_string = var.placeholder_value

  lifecycle {
    ignore_changes = [secret_string]
  }
}

resource "aws_secretsmanager_secret_policy" "main" {
  secret_arn          = aws_secretsmanager_secret.main.arn
  policy              = data.aws_iam_policy_document.main.json
  block_public_policy = true
}

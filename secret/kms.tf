data "aws_region" "current" {}

resource "aws_kms_key" "main" {
  count = var.create_kms_key ? 1 : 0

  description             = "Encrypts the ${local.secret_name} secret"
  enable_key_rotation     = true
  deletion_window_in_days = var.kms_deletion_window_days
  policy                  = data.aws_iam_policy_document.kms[0].json
  tags                    = var.tags
}

resource "aws_kms_alias" "main" {
  count = var.create_kms_key ? 1 : 0

  name          = "alias/secret/${replace(var.name, "/[^a-zA-Z0-9/_-]/", "-")}"
  target_key_id = aws_kms_key.main[0].key_id
}

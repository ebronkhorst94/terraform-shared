resource "aws_kms_key" "main" {
  description             = "Encrypts the ${var.name} DynamoDB table"
  enable_key_rotation     = true
  deletion_window_in_days = var.kms_deletion_window_days
  policy                  = data.aws_iam_policy_document.kms.json
  tags                    = var.tags
}

resource "aws_kms_alias" "main" {
  name          = "alias/dynamodb/${replace(var.name, "/[^a-zA-Z0-9/_-]/", "-")}"
  target_key_id = aws_kms_key.main.key_id
}

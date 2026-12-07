module "kms" {
  source = "../kms"

  name                    = "dynamodb/${replace(var.name, "/[^a-zA-Z0-9/_-]/", "-")}"
  description             = "Encrypts the ${var.name} DynamoDB table"
  via_services            = ["dynamodb"]
  user_principal_arns     = var.reader_writer_principal_arns
  decrypt_principal_arns  = var.stream_reader_principal_arns
  service_principals      = ["dynamodb.amazonaws.com"]
  admin_role_name         = var.admin_role_name
  admin_principal_arns    = var.admin_principal_arns
  deletion_window_in_days = var.kms_deletion_window_days
  tags                    = var.tags
}

moved {
  from = aws_kms_key.main
  to   = module.kms.aws_kms_key.main
}

moved {
  from = aws_kms_alias.main
  to   = module.kms.aws_kms_alias.main
}

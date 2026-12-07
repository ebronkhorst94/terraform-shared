module "kms" {
  source = "../kms"
  count  = var.create_kms_key ? 1 : 0

  name                        = "secret/${replace(var.name, "/[^a-zA-Z0-9/_-]/", "-")}"
  description                 = "Encrypts the ${local.secret_name} secret"
  via_services                = ["secretsmanager"]
  decrypt_principal_arns      = local.kms_reader_principal_arns
  allow_cross_account_decrypt = true
  admin_role_name             = var.admin_role_name
  admin_principal_arns        = var.admin_principal_arns
  deletion_window_in_days     = var.kms_deletion_window_days
  tags                        = var.tags
}

moved {
  from = aws_kms_key.main[0]
  to   = module.kms[0].aws_kms_key.main
}

moved {
  from = aws_kms_alias.main[0]
  to   = module.kms[0].aws_kms_alias.main
}

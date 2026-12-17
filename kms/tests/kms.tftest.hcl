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
}

variables {
  name         = "secret/example-app"
  description  = "Encrypts the example secret"
  via_services = ["secretsmanager"]
}

run "defaults_are_secure" {
  command = plan

  assert {
    condition     = aws_kms_key.main.enable_key_rotation == true
    error_message = "Key rotation must be enabled"
  }

  assert {
    condition     = aws_kms_key.main.deletion_window_in_days == 30
    error_message = "Default deletion window must be 30 days"
  }

  assert {
    condition     = aws_kms_alias.main.name == "alias/secret/example-app"
    error_message = "Alias must be alias/<name>"
  }

  assert {
    condition     = [for s in data.aws_iam_policy_document.main.statement : s.sid] == ["AllowAdminManageKey", "AllowAdminUseThroughService", "DenyUseExceptAllowedPrincipals"]
    error_message = "Without users, decrypters or services only the admin and deny statements exist"
  }

  assert {
    condition = alltrue([
      for s in data.aws_iam_policy_document.main.statement :
      !contains(flatten([for p in try(tolist(s.principals), []) : tolist(p.identifiers)]), "arn:aws:iam::111111111111:root")
    ])
    error_message = "The account root must not be delegated"
  }

  assert {
    condition = toset(one([
      for s in data.aws_iam_policy_document.main.statement : [
        for c in s.condition : c.values if c.variable == "aws:PrincipalArn"
      ][0] if s.sid == "AllowAdminManageKey"
      ])) == toset([
      "arn:aws:iam::111111111111:role/aws-reserved/sso.amazonaws.com/AWSReservedSSO_SAML_FullAccess_*",
      "arn:aws:iam::111111111111:role/aws-reserved/sso.amazonaws.com/*/AWSReservedSSO_SAML_FullAccess_*",
    ])
    error_message = "Admin must be the SSO permission set in this account, with and without a region in the role path"
  }

  assert {
    condition = !anytrue([
      for s in data.aws_iam_policy_document.main.statement : contains(s.actions, "kms:*")
    ])
    error_message = "No statement may grant kms:*"
  }

  assert {
    condition = toset(one([
      for s in data.aws_iam_policy_document.main.statement : [
        for c in s.condition : c.values if c.variable == "kms:ViaService"
      ][0] if s.sid == "AllowAdminUseThroughService"
    ])) == toset(["secretsmanager.eu-west-2.amazonaws.com"])
    error_message = "Admin use must be limited to the via service in this region"
  }
}

run "grants_are_scoped_and_denied_otherwise" {
  command = plan

  variables {
    via_services           = ["dynamodb"]
    user_principal_arns    = ["arn:aws:iam::111111111111:role/example-app"]
    decrypt_principal_arns = ["arn:aws:iam::111111111111:role/example-stream-reader"]
    service_principals     = ["dynamodb.amazonaws.com"]
  }

  assert {
    condition     = [for s in data.aws_iam_policy_document.main.statement : s.sid] == ["AllowAdminManageKey", "AllowAdminUseThroughService", "AllowUserUseThroughService", "AllowDecryptThroughService", "AllowServiceDescribeKey", "DenyUseExceptAllowedPrincipals"]
    error_message = "All grant statements must be present"
  }

  assert {
    condition = alltrue([
      for s in data.aws_iam_policy_document.main.statement :
      contains([for c in s.condition : c.variable], "kms:ViaService") && contains([for c in s.condition : c.variable], "kms:CallerAccount")
      if contains(["AllowAdminUseThroughService", "AllowUserUseThroughService", "AllowDecryptThroughService"], s.sid)
    ])
    error_message = "Every use grant must be limited by kms:ViaService and kms:CallerAccount"
  }

  assert {
    condition = one([
      for s in data.aws_iam_policy_document.main.statement : s.actions if s.sid == "AllowDecryptThroughService"
    ]) == toset(["kms:Decrypt", "kms:DescribeKey"])
    error_message = "Decrypt principals get Decrypt and DescribeKey only"
  }

  assert {
    condition = !contains(one([
      for s in data.aws_iam_policy_document.main.statement : s.actions if s.sid == "AllowUserUseThroughService"
    ]), "kms:CreateGrant")
    error_message = "Users must not get CreateGrant"
  }

  assert {
    condition = toset(one([
      for s in data.aws_iam_policy_document.main.statement : [
        for c in s.condition : c.values if c.variable == "aws:PrincipalArn"
      ][0] if s.sid == "DenyUseExceptAllowedPrincipals"
      ])) == toset([
      "arn:aws:iam::111111111111:role/aws-reserved/sso.amazonaws.com/AWSReservedSSO_SAML_FullAccess_*",
      "arn:aws:iam::111111111111:role/aws-reserved/sso.amazonaws.com/*/AWSReservedSSO_SAML_FullAccess_*",
      "arn:aws:iam::111111111111:role/example-app",
      "arn:aws:iam::111111111111:role/example-stream-reader",
    ])
    error_message = "The deny must exempt exactly admin, users and decrypt principals"
  }

  assert {
    condition = one([
      for s in data.aws_iam_policy_document.main.statement : s.effect if s.sid == "DenyUseExceptAllowedPrincipals"
    ]) == "Deny"
    error_message = "DenyUseExceptAllowedPrincipals must be a Deny"
  }
}

run "cross_account_decrypt" {
  command = plan

  variables {
    decrypt_principal_arns      = ["arn:aws:iam::222222222222:role/example-reader"]
    allow_cross_account_decrypt = true
  }

  assert {
    condition = !contains(one([
      for s in data.aws_iam_policy_document.main.statement : [for c in s.condition : c.variable] if s.sid == "AllowDecryptThroughService"
    ]), "kms:CallerAccount")
    error_message = "Cross-account decrypt must drop the CallerAccount condition"
  }
}

run "invalid_name" {
  command = plan

  variables {
    name = "aws/reserved"
  }

  expect_failures = [var.name]
}

run "invalid_description" {
  command = plan

  variables {
    description = format("%8193s", "")
  }

  expect_failures = [var.description]
}

run "invalid_via_services" {
  command = plan

  variables {
    via_services = []
  }

  expect_failures = [var.via_services]
}

run "invalid_user_principal_arns" {
  command = plan

  variables {
    user_principal_arns = ["example-app"]
  }

  expect_failures = [var.user_principal_arns]
}

run "invalid_decrypt_principal_arns" {
  command = plan

  variables {
    decrypt_principal_arns = ["example-reader"]
  }

  expect_failures = [var.decrypt_principal_arns]
}

run "invalid_service_principals" {
  command = plan

  variables {
    service_principals = ["dynamodb"]
  }

  expect_failures = [var.service_principals]
}

run "invalid_admin_role_name" {
  command = plan

  variables {
    admin_role_name = "Admin*"
  }

  expect_failures = [var.admin_role_name]
}

run "invalid_admin_principal_arns" {
  command = plan

  variables {
    admin_principal_arns = ["ci-role"]
  }

  expect_failures = [var.admin_principal_arns]
}

run "invalid_deletion_window_in_days" {
  command = plan

  variables {
    deletion_window_in_days = 3
  }

  expect_failures = [var.deletion_window_in_days]
}

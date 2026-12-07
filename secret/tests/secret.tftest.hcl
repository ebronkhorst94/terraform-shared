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

  override_data {
    target = data.aws_iam_policy_document.kms
    values = {
      json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}"
    }
  }

  override_resource {
    target          = aws_kms_key.main
    override_during = plan
    values = {
      arn    = "arn:aws:kms:eu-west-2:111111111111:key/00000000-0000-0000-0000-000000000000"
      key_id = "00000000-0000-0000-0000-000000000000"
    }
  }
}

variables {
  name = "example-api-key"
}

run "defaults_are_secure" {
  command = plan

  assert {
    condition     = aws_secretsmanager_secret.main.name == "/secret/example-api-key"
    error_message = "Secret name must be prefixed with /secret/."
  }

  assert {
    condition     = length(aws_kms_key.main) == 1 && aws_kms_key.main[0].enable_key_rotation == true
    error_message = "A dedicated KMS key with rotation must be created by default."
  }

  assert {
    condition     = aws_secretsmanager_secret.main.kms_key_id == aws_kms_key.main[0].arn
    error_message = "The secret must be encrypted with the module's KMS key."
  }

  assert {
    condition     = aws_kms_alias.main[0].name == "alias/secret/example-api-key"
    error_message = "Key alias must be alias/secret/<name>."
  }

  assert {
    condition     = aws_secretsmanager_secret_policy.main.block_public_policy == true
    error_message = "block_public_policy must be true."
  }

  assert {
    condition     = nonsensitive(aws_secretsmanager_secret_version.main.secret_string == "PLACEHOLDER")
    error_message = "The module may only write the placeholder value."
  }

  assert {
    condition     = local.admin_role_arn_pattern == "arn:aws:iam::111111111111:role/aws-reserved/sso.amazonaws.com/*/AWSReservedSSO_SAML_FullAccess_*"
    error_message = "Admin pattern must match the default SAML_FullAccess permission set."
  }
}

run "secret_policy_denies_by_default" {
  command = plan

  variables {
    reader_principal_arns  = ["arn:aws:iam::111111111111:role/example-reader"]
    allowed_principal_arns = ["arn:aws:iam::111111111111:role/example-rotation"]
  }

  assert {
    condition = anytrue([
      for s in data.aws_iam_policy_document.main.statement : s.sid == "DenyAllExceptAllowedPrincipals" && s.effect == "Deny" && contains(s.actions, "secretsmanager:*") && anytrue([
        for c in s.condition : c.test == "ArnNotLike" && c.variable == "aws:PrincipalArn" && toset(c.values) == toset([
          "arn:aws:iam::111111111111:role/aws-reserved/sso.amazonaws.com/*/AWSReservedSSO_SAML_FullAccess_*",
          "arn:aws:iam::111111111111:role/example-reader",
          "arn:aws:iam::111111111111:role/example-rotation",
        ])
      ])
    ])
    error_message = "DenyAllExceptAllowedPrincipals must deny secretsmanager:* to everyone except admin, readers and allowed principals."
  }

  assert {
    condition = anytrue([
      for s in data.aws_iam_policy_document.main.statement : s.sid == "AllowPrincipalRead" && s.effect == "Allow" && toset(s.actions) == toset(["secretsmanager:GetSecretValue", "secretsmanager:DescribeSecret"])
    ])
    error_message = "Readers must be granted only GetSecretValue and DescribeSecret."
  }

  assert {
    condition = anytrue([
      for s in data.aws_iam_policy_document.main.statement : s.sid == "AllowAdminManage" && anytrue([
        for c in s.condition : c.test == "StringEquals" && c.variable == "aws:PrincipalAccount" && toset(c.values) == toset(["111111111111"])
      ])
    ])
    error_message = "AllowAdminManage must be scoped to the secret's account."
  }
}

run "key_policy_grants_only_named_principals" {
  command = plan

  variables {
    reader_principal_arns = ["arn:aws:iam::111111111111:role/example-reader"]
  }

  assert {
    condition = alltrue([
      for s in data.aws_iam_policy_document.kms[0].statement : anytrue([
        for c in s.condition : c.test == "ArnLike" && c.variable == "aws:PrincipalArn"
      ])
    ])
    error_message = "Every key policy statement must be restricted by aws:PrincipalArn."
  }

  assert {
    condition = alltrue(flatten([
      for s in data.aws_iam_policy_document.kms[0].statement : [
        for p in s.principals : !contains(p.identifiers, "arn:aws:iam::111111111111:root")
      ]
    ]))
    error_message = "The key policy must not delegate to the account root."
  }

  assert {
    condition = anytrue([
      for s in data.aws_iam_policy_document.kms[0].statement : s.sid == "AllowPrincipalDecryptThroughSecretsManager" && toset(s.actions) == toset(["kms:Decrypt", "kms:DescribeKey"]) && anytrue([
        for c in s.condition : c.test == "StringEquals" && c.variable == "kms:ViaService" && toset(c.values) == toset(["secretsmanager.eu-west-2.amazonaws.com"])
      ])
    ])
    error_message = "Readers may only Decrypt through Secrets Manager in the key's region."
  }
}

run "no_reader_statements_without_readers" {
  command = plan

  assert {
    condition     = !contains([for s in data.aws_iam_policy_document.main.statement : s.sid], "AllowPrincipalRead")
    error_message = "AllowPrincipalRead must be absent without readers."
  }

  assert {
    condition     = !contains([for s in data.aws_iam_policy_document.kms[0].statement : s.sid], "AllowPrincipalDecryptThroughSecretsManager")
    error_message = "Key decrypt statement must be absent without readers."
  }
}

run "existing_kms_key" {
  command = plan

  variables {
    create_kms_key = false
    kms_key_arn    = "arn:aws:kms:eu-west-2:111111111111:key/11111111-1111-1111-1111-111111111111"
  }

  assert {
    condition     = length(aws_kms_key.main) == 0 && length(aws_kms_alias.main) == 0
    error_message = "No key must be created when create_kms_key is false."
  }

  assert {
    condition     = aws_secretsmanager_secret.main.kms_key_id == "arn:aws:kms:eu-west-2:111111111111:key/11111111-1111-1111-1111-111111111111"
    error_message = "The secret must use kms_key_arn."
  }
}

run "invalid_name_characters" {
  command = plan

  variables {
    name = "example api key"
  }

  expect_failures = [var.name]
}

run "invalid_name_leading_slash" {
  command = plan

  variables {
    name = "/example-api-key"
  }

  expect_failures = [var.name]
}

run "invalid_name_repeated_prefix" {
  command = plan

  variables {
    name = "secret/example-api-key"
  }

  expect_failures = [var.name]
}

run "invalid_reader_principal_arns" {
  command = plan

  variables {
    reader_principal_arns = ["example-reader"]
  }

  expect_failures = [var.reader_principal_arns]
}

run "invalid_admin_role_name" {
  command = plan

  variables {
    admin_role_name = "SAML_*"
  }

  expect_failures = [var.admin_role_name]
}

run "invalid_admin_principal_arns" {
  command = plan

  variables {
    admin_principal_arns = ["example-ci"]
  }

  expect_failures = [var.admin_principal_arns]
}

run "invalid_allowed_principal_arns" {
  command = plan

  variables {
    allowed_principal_arns = ["example-rotation"]
  }

  expect_failures = [var.allowed_principal_arns]
}

run "invalid_kms_key_arn_with_created_key" {
  command = plan

  variables {
    kms_key_arn = "arn:aws:kms:eu-west-2:111111111111:key/11111111-1111-1111-1111-111111111111"
  }

  expect_failures = [var.kms_key_arn]
}

run "invalid_kms_deletion_window_days" {
  command = plan

  variables {
    kms_deletion_window_days = 6
  }

  expect_failures = [var.kms_deletion_window_days]
}

run "invalid_recovery_window_days" {
  command = plan

  variables {
    recovery_window_days = 3
  }

  expect_failures = [var.recovery_window_days]
}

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
    target = module.kms.data.aws_caller_identity.current
    values = {
      account_id = "111111111111"
    }
  }

  override_data {
    target = module.kms.data.aws_region.current
    values = {
      region = "eu-west-2"
    }
  }

  override_data {
    target = module.kms.data.aws_iam_policy_document.main
    values = {
      json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}"
    }
  }

  override_resource {
    target          = module.kms.aws_kms_key.main
    override_during = plan
    values = {
      arn    = "arn:aws:kms:eu-west-2:111111111111:key/00000000-0000-0000-0000-000000000000"
      key_id = "00000000-0000-0000-0000-000000000000"
    }
  }
}

variables {
  name = "example-table"
}

run "defaults_are_secure" {
  command = plan

  assert {
    condition     = aws_dynamodb_table.main.deletion_protection_enabled == true
    error_message = "Deletion protection must be enabled by default."
  }

  assert {
    condition     = aws_dynamodb_table.main.point_in_time_recovery[0].enabled == true
    error_message = "Point-in-time recovery must be enabled by default."
  }

  assert {
    condition     = aws_dynamodb_table.main.server_side_encryption[0].enabled == true
    error_message = "Server-side encryption must be enabled."
  }

  assert {
    condition     = aws_dynamodb_table.main.server_side_encryption[0].kms_key_arn == module.kms.key_arn
    error_message = "The table must be encrypted with the module's KMS key."
  }

  assert {
    condition     = module.kms.alias_name == "alias/dynamodb/example-table"
    error_message = "Key alias must be alias/dynamodb/<name>."
  }

  assert {
    condition     = aws_dynamodb_table.main.billing_mode == "PAY_PER_REQUEST"
    error_message = "Table must be on-demand."
  }

  assert {
    condition     = aws_dynamodb_table.main.stream_enabled == false && length(aws_dynamodb_resource_policy.stream) == 0
    error_message = "Streams and the stream policy must be absent by default."
  }

  assert {
    condition = toset(local.admin_role_arn_patterns) == toset([
      "arn:aws:iam::111111111111:role/aws-reserved/sso.amazonaws.com/AWSReservedSSO_SAML_FullAccess_*",
      "arn:aws:iam::111111111111:role/aws-reserved/sso.amazonaws.com/*/AWSReservedSSO_SAML_FullAccess_*",
    ])
    error_message = "Admin patterns must match the default SAML_FullAccess permission set, with and without a region in the role path."
  }
}

run "table_policy_denies_by_default" {
  command = plan

  variables {
    reader_writer_principal_arns = ["arn:aws:iam::111111111111:role/example-app"]
  }

  assert {
    condition = anytrue([
      for s in data.aws_iam_policy_document.main.statement : s.sid == "DenyDataPlaneExceptReaderWriters" && s.effect == "Deny" && contains(s.actions, "dynamodb:GetItem") && contains(s.actions, "dynamodb:Scan") && anytrue([
        for c in s.condition : c.test == "ArnNotLike" && c.variable == "aws:PrincipalArn" && toset(c.values) == toset([
          "arn:aws:iam::111111111111:role/aws-reserved/sso.amazonaws.com/AWSReservedSSO_SAML_FullAccess_*",
          "arn:aws:iam::111111111111:role/aws-reserved/sso.amazonaws.com/*/AWSReservedSSO_SAML_FullAccess_*",
          "arn:aws:iam::111111111111:role/example-app",
        ])
      ])
    ])
    error_message = "DenyDataPlaneExceptReaderWriters must deny the data plane to everyone except admin and reader/writers."
  }

  assert {
    condition = anytrue([
      for s in data.aws_iam_policy_document.main.statement : s.sid == "DenyManagementExceptAdmin" && s.effect == "Deny" && contains(s.actions, "dynamodb:DeleteTable") && contains(s.actions, "dynamodb:PutResourcePolicy") && anytrue([
        for c in s.condition : c.test == "ArnNotLike" && c.variable == "aws:PrincipalArn" && toset(c.values) == toset([
          "arn:aws:iam::111111111111:role/aws-reserved/sso.amazonaws.com/AWSReservedSSO_SAML_FullAccess_*",
          "arn:aws:iam::111111111111:role/aws-reserved/sso.amazonaws.com/*/AWSReservedSSO_SAML_FullAccess_*",
        ])
      ])
    ])
    error_message = "DenyManagementExceptAdmin must deny management to everyone except admin."
  }

  assert {
    condition = anytrue([
      for s in data.aws_iam_policy_document.main.statement : s.sid == "DenyInsecureTransport" && s.effect == "Deny" && contains(s.actions, "dynamodb:*") && anytrue([
        for c in s.condition : c.test == "Bool" && c.variable == "aws:SecureTransport" && toset(c.values) == toset(["false"])
      ])
    ])
    error_message = "DenyInsecureTransport must deny dynamodb:* when aws:SecureTransport is false."
  }
}

run "key_policy_denies_by_default" {
  command = plan

  module {
    source = "../kms"
  }

  variables {
    name                   = "dynamodb/example-table"
    description            = "Encrypts the example-table DynamoDB table"
    via_services           = ["dynamodb"]
    user_principal_arns    = ["arn:aws:iam::111111111111:role/example-app"]
    decrypt_principal_arns = ["arn:aws:iam::111111111111:role/example-consumer"]
    service_principals     = ["dynamodb.amazonaws.com"]
  }

  assert {
    condition     = aws_kms_key.main.enable_key_rotation == true
    error_message = "Key rotation must be enabled."
  }

  assert {
    condition     = aws_kms_alias.main.name == "alias/dynamodb/example-table"
    error_message = "Key alias must be alias/dynamodb/<name>."
  }

  assert {
    condition = anytrue([
      for s in data.aws_iam_policy_document.main.statement : s.sid == "DenyUseExceptAllowedPrincipals" && s.effect == "Deny" && contains(s.actions, "kms:Decrypt") && contains(s.actions, "kms:CreateGrant") && anytrue([
        for c in s.condition : c.test == "ArnNotLike" && c.variable == "aws:PrincipalArn" && toset(c.values) == toset([
          "arn:aws:iam::111111111111:role/aws-reserved/sso.amazonaws.com/AWSReservedSSO_SAML_FullAccess_*",
          "arn:aws:iam::111111111111:role/aws-reserved/sso.amazonaws.com/*/AWSReservedSSO_SAML_FullAccess_*",
          "arn:aws:iam::111111111111:role/example-app",
          "arn:aws:iam::111111111111:role/example-consumer",
        ])
      ])
    ])
    error_message = "DenyUseExceptAllowedPrincipals must deny key use to everyone except admin, reader/writers and stream readers."
  }

  assert {
    condition = alltrue([
      for s in data.aws_iam_policy_document.main.statement : anytrue([
        for c in s.condition : c.test == "StringEquals" && c.variable == "kms:ViaService" && toset(c.values) == toset(["dynamodb.eu-west-2.amazonaws.com"])
      ]) if s.effect != "Deny" && length(setintersection(toset(s.actions), toset(["kms:Decrypt", "kms:Encrypt", "kms:GenerateDataKey*", "kms:ReEncrypt*", "kms:CreateGrant"]))) > 0
    ])
    error_message = "Every key use grant must be limited to DynamoDB in the key's region."
  }

  assert {
    condition = length([
      for s in data.aws_iam_policy_document.main.statement : s if contains(["AllowAdminUseThroughService", "AllowUserUseThroughService", "AllowDecryptThroughService"], s.sid)
    ]) == 3
    error_message = "Admin, reader/writer and stream reader grants must all be present."
  }

  assert {
    condition = anytrue([
      for s in data.aws_iam_policy_document.main.statement : s.sid == "AllowDecryptThroughService" && toset(s.actions) == toset(["kms:Decrypt", "kms:DescribeKey"]) && anytrue([
        for c in s.condition : c.test == "StringEquals" && c.variable == "kms:CallerAccount" && toset(c.values) == toset(["111111111111"])
      ])
    ])
    error_message = "Stream reader decrypt must be limited to callers in this account."
  }

  assert {
    condition = anytrue([
      for s in data.aws_iam_policy_document.main.statement : s.sid == "AllowServiceDescribeKey" && alltrue([
        for p in s.principals : p.type == "Service" && toset(p.identifiers) == toset(["dynamodb.amazonaws.com"])
      ])
    ])
    error_message = "Only dynamodb.amazonaws.com may describe the key as a service principal."
  }

  assert {
    condition = alltrue(flatten([
      for s in data.aws_iam_policy_document.main.statement : [
        for p in s.principals : !contains(p.identifiers, "arn:aws:iam::111111111111:root")
      ]
    ]))
    error_message = "The key policy must not delegate to the account root."
  }
}

run "stream_policy" {
  command = plan

  variables {
    stream_view_type             = "NEW_AND_OLD_IMAGES"
    stream_reader_principal_arns = ["arn:aws:iam::111111111111:role/example-consumer"]
  }

  assert {
    condition     = aws_dynamodb_table.main.stream_enabled == true && aws_dynamodb_table.main.stream_view_type == "NEW_AND_OLD_IMAGES"
    error_message = "Stream must be enabled with the requested view type."
  }

  assert {
    condition     = length(aws_dynamodb_resource_policy.stream) == 1
    error_message = "A stream resource policy must be created when streams are enabled."
  }

  assert {
    condition = anytrue([
      for s in data.aws_iam_policy_document.stream[0].statement : s.sid == "DenyReadExceptStreamReaders" && s.effect == "Deny" && toset(s.actions) == toset(["dynamodb:DescribeStream", "dynamodb:GetRecords", "dynamodb:GetShardIterator"]) && anytrue([
        for c in s.condition : c.test == "ArnNotLike" && c.variable == "aws:PrincipalArn" && toset(c.values) == toset([
          "arn:aws:iam::111111111111:role/aws-reserved/sso.amazonaws.com/AWSReservedSSO_SAML_FullAccess_*",
          "arn:aws:iam::111111111111:role/aws-reserved/sso.amazonaws.com/*/AWSReservedSSO_SAML_FullAccess_*",
          "arn:aws:iam::111111111111:role/example-consumer",
        ])
      ])
    ])
    error_message = "DenyReadExceptStreamReaders must deny stream reads to everyone except admin and stream readers."
  }

  assert {
    condition = anytrue([
      for s in data.aws_iam_policy_document.stream[0].statement : s.sid == "DenyInsecureTransport" && s.effect == "Deny" && anytrue([
        for c in s.condition : c.test == "Bool" && c.variable == "aws:SecureTransport" && toset(c.values) == toset(["false"])
      ])
    ])
    error_message = "Stream policy must deny insecure transport."
  }
}

run "invalid_name" {
  command = plan

  variables {
    name = "ex"
  }

  expect_failures = [var.name]
}

run "invalid_attribute_type" {
  command = plan

  variables {
    attributes = [
      { name = "pk", type = "X" },
      { name = "sk", type = "S" },
    ]
  }

  expect_failures = [var.attributes]
}

run "invalid_duplicate_attributes" {
  command = plan

  variables {
    attributes = [
      { name = "pk", type = "S" },
      { name = "sk", type = "S" },
      { name = "sk", type = "N" },
    ]
  }

  expect_failures = [var.attributes]
}

run "invalid_hash_key_not_declared" {
  command = plan

  variables {
    hash_key = "id"
  }

  expect_failures = [var.attributes]
}

run "invalid_range_key_not_declared" {
  command = plan

  variables {
    range_key = "created_at"
  }

  expect_failures = [var.attributes]
}

run "invalid_reader_writer_principal_arns" {
  command = plan

  variables {
    reader_writer_principal_arns = ["example-app"]
  }

  expect_failures = [var.reader_writer_principal_arns]
}

run "invalid_stream_view_type" {
  command = plan

  variables {
    stream_view_type = "ALL"
  }

  expect_failures = [var.stream_view_type]
}

run "invalid_stream_reader_principal_arns" {
  command = plan

  variables {
    stream_reader_principal_arns = ["example-consumer"]
  }

  expect_failures = [var.stream_reader_principal_arns]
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

run "invalid_kms_deletion_window_days" {
  command = plan

  variables {
    kms_deletion_window_days = 31
  }

  expect_failures = [var.kms_deletion_window_days]
}

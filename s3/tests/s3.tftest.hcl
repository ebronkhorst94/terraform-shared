mock_provider "aws" {
  override_data {
    target = data.aws_caller_identity.current
    values = {
      account_id = "111111111111"
    }
  }
}

variables {
  name = "example-bucket"
}

run "defaults_are_secure" {
  command = plan

  assert {
    condition     = aws_s3_bucket.main.bucket == "example-bucket-111111111111"
    error_message = "Bucket name must be <name>-<account_id>."
  }

  assert {
    condition = alltrue([
      aws_s3_bucket_public_access_block.main.block_public_acls,
      aws_s3_bucket_public_access_block.main.block_public_policy,
      aws_s3_bucket_public_access_block.main.ignore_public_acls,
      aws_s3_bucket_public_access_block.main.restrict_public_buckets,
    ])
    error_message = "All four public access block flags must be true."
  }

  assert {
    condition     = aws_s3_bucket_ownership_controls.main.rule[0].object_ownership == "BucketOwnerEnforced"
    error_message = "Object ownership must be BucketOwnerEnforced."
  }

  assert {
    condition     = one(aws_s3_bucket_server_side_encryption_configuration.main.rule).apply_server_side_encryption_by_default[0].sse_algorithm == "AES256"
    error_message = "SSE must default to AES256."
  }

  assert {
    condition     = one(aws_s3_bucket_server_side_encryption_configuration.main.rule).bucket_key_enabled == false
    error_message = "Bucket key must be disabled without a KMS key."
  }

  assert {
    condition     = aws_s3_bucket_versioning.main.versioning_configuration[0].status == "Suspended"
    error_message = "Versioning must default to Suspended."
  }

  assert {
    condition     = length(aws_s3_bucket_lifecycle_configuration.main) == 0
    error_message = "No lifecycle configuration without expiration_days."
  }

  assert {
    condition     = length(aws_s3_bucket_cors_configuration.main) == 0
    error_message = "No CORS configuration without cors_rules."
  }
}

run "bucket_policy_denies_by_default" {
  command = plan

  variables {
    allowed_principal_arns = ["arn:aws:iam::111111111111:role/example-reader"]
    admin_principal_arns   = ["arn:aws:iam::111111111111:role/example-ci"]
  }

  assert {
    condition = anytrue([
      for s in data.aws_iam_policy_document.main.statement : s.sid == "DenyAllExceptAllowedPrincipals" && s.effect == "Deny" && contains(s.actions, "s3:*") && anytrue([
        for c in s.condition : c.test == "ArnNotLike" && c.variable == "aws:PrincipalArn" && toset(c.values) == toset([
          "arn:aws:iam::111111111111:role/aws-reserved/sso.amazonaws.com/AWSReservedSSO_SAML_FullAccess_*",
          "arn:aws:iam::111111111111:role/aws-reserved/sso.amazonaws.com/*/AWSReservedSSO_SAML_FullAccess_*",
          "arn:aws:iam::111111111111:role/example-ci",
          "arn:aws:iam::111111111111:role/example-reader",
        ])
      ])
    ])
    error_message = "DenyAllExceptAllowedPrincipals must deny s3:* to everyone except the admin pattern, admin_principal_arns and allowed_principal_arns."
  }

  assert {
    condition = anytrue([
      for s in data.aws_iam_policy_document.main.statement : s.sid == "DenyInsecureTransport" && s.effect == "Deny" && contains(s.actions, "s3:*") && anytrue([
        for c in s.condition : c.test == "Bool" && c.variable == "aws:SecureTransport" && toset(c.values) == toset(["false"])
      ])
    ])
    error_message = "DenyInsecureTransport must deny s3:* when aws:SecureTransport is false."
  }

  assert {
    condition = anytrue([
      for s in data.aws_iam_policy_document.main.statement : s.sid == "AllowAdminReadWrite" && s.effect == "Allow" && anytrue([
        for c in s.condition : c.test == "StringEquals" && c.variable == "aws:PrincipalAccount" && toset(c.values) == toset(["111111111111"])
      ])
    ])
    error_message = "AllowAdminReadWrite must be scoped to the bucket's account."
  }
}

run "custom_admin_role_name" {
  command = plan

  variables {
    admin_role_name = "ExampleAdmin"
  }

  assert {
    condition = toset(local.admin_role_arn_patterns) == toset([
      "arn:aws:iam::111111111111:role/aws-reserved/sso.amazonaws.com/AWSReservedSSO_ExampleAdmin_*",
      "arn:aws:iam::111111111111:role/aws-reserved/sso.amazonaws.com/*/AWSReservedSSO_ExampleAdmin_*",
    ])
    error_message = "Admin patterns must follow admin_role_name."
  }
}

run "kms_encryption" {
  command = plan

  variables {
    kms_key_arn = "arn:aws:kms:eu-west-2:111111111111:key/00000000-0000-0000-0000-000000000000"
  }

  assert {
    condition     = one(aws_s3_bucket_server_side_encryption_configuration.main.rule).apply_server_side_encryption_by_default[0].sse_algorithm == "aws:kms"
    error_message = "SSE must be aws:kms when kms_key_arn is set."
  }

  assert {
    condition     = one(aws_s3_bucket_server_side_encryption_configuration.main.rule).apply_server_side_encryption_by_default[0].kms_master_key_id == "arn:aws:kms:eu-west-2:111111111111:key/00000000-0000-0000-0000-000000000000"
    error_message = "SSE must use kms_key_arn."
  }

  assert {
    condition     = one(aws_s3_bucket_server_side_encryption_configuration.main.rule).bucket_key_enabled == true
    error_message = "Bucket key must be enabled with a KMS key."
  }
}

run "versioning_and_expiry" {
  command = plan

  variables {
    versioning_enabled = true
    expiration_days    = 30
  }

  assert {
    condition     = aws_s3_bucket_versioning.main.versioning_configuration[0].status == "Enabled"
    error_message = "Versioning must be Enabled when versioning_enabled is true."
  }

  assert {
    condition     = one(aws_s3_bucket_lifecycle_configuration.main["example-bucket"].rule).expiration[0].days == 30
    error_message = "Current objects must expire after expiration_days."
  }

  assert {
    condition     = one(aws_s3_bucket_lifecycle_configuration.main["example-bucket"].rule).noncurrent_version_expiration[0].noncurrent_days == 30
    error_message = "Noncurrent versions must expire after expiration_days when versioned."
  }
}

run "cors_rules" {
  command = plan

  variables {
    cors_rules = [{
      allowed_methods = ["PUT"]
      allowed_origins = ["https://example.com"]
    }]
  }

  assert {
    condition     = length(aws_s3_bucket_cors_configuration.main) == 1
    error_message = "CORS configuration must be created when cors_rules is set."
  }
}

run "invalid_name" {
  command = plan

  variables {
    name = "Example_Bucket"
  }

  expect_failures = [var.name]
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
    allowed_principal_arns = ["arn:aws:sts::111111111111:assumed-role/example/session"]
  }

  expect_failures = [var.allowed_principal_arns]
}

run "invalid_expiration_days" {
  command = plan

  variables {
    expiration_days = 0
  }

  expect_failures = [var.expiration_days]
}

run "invalid_cors_methods" {
  command = plan

  variables {
    cors_rules = [{
      allowed_methods = ["PATCH"]
      allowed_origins = ["https://example.com"]
    }]
  }

  expect_failures = [var.cors_rules]
}

run "invalid_cors_origins" {
  command = plan

  variables {
    cors_rules = [{
      allowed_methods = ["GET"]
      allowed_origins = [" "]
    }]
  }

  expect_failures = [var.cors_rules]
}

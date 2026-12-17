locals {
  admin_role_arn_patterns = [
    "arn:aws:iam::${local.account_id}:role/aws-reserved/sso.amazonaws.com/AWSReservedSSO_${var.admin_role_name}_*",
    "arn:aws:iam::${local.account_id}:role/aws-reserved/sso.amazonaws.com/*/AWSReservedSSO_${var.admin_role_name}_*",
  ]
  admin_principal_arns = concat(local.admin_role_arn_patterns, var.admin_principal_arns)

  via_service_endpoints = [for s in var.via_services : "${s}.${local.region}.amazonaws.com"]

  use_exempt_principal_arns = concat(local.admin_principal_arns, var.user_principal_arns, var.decrypt_principal_arns)

  admin_actions = [
    "kms:DescribeKey",
    "kms:GetKeyPolicy",
    "kms:GetKeyRotationStatus",
    "kms:ListAliases",
    "kms:ListGrants",
    "kms:ListKeyPolicies",
    "kms:ListResourceTags",
    "kms:PutKeyPolicy",
    "kms:UpdateKeyDescription",
    "kms:EnableKey",
    "kms:DisableKey",
    "kms:EnableKeyRotation",
    "kms:DisableKeyRotation",
    "kms:RotateKeyOnDemand",
    "kms:CreateAlias",
    "kms:UpdateAlias",
    "kms:DeleteAlias",
    "kms:TagResource",
    "kms:UntagResource",
    "kms:RevokeGrant",
    "kms:RetireGrant",
    "kms:ScheduleKeyDeletion",
    "kms:CancelKeyDeletion",
  ]

  use_actions = [
    "kms:Decrypt",
    "kms:Encrypt",
    "kms:GenerateDataKey*",
    "kms:ReEncrypt*",
    "kms:DescribeKey",
  ]

  denied_use_actions = [
    "kms:Decrypt",
    "kms:Encrypt",
    "kms:GenerateDataKey*",
    "kms:ReEncrypt*",
    "kms:CreateGrant",
  ]
}

data "aws_iam_policy_document" "main" {
  #checkov:skip=CKV_AWS_356:Key policy; Resource * refers to the key the policy is attached to
  source_policy_documents = var.policy_json != null ? [var.policy_json] : []

  statement {
    sid       = "AllowAdminManageKey"
    actions   = local.admin_actions
    resources = ["*"]

    principals {
      type        = "AWS"
      identifiers = ["*"]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:PrincipalAccount"
      values   = [local.account_id]
    }

    condition {
      test     = "ArnLike"
      variable = "aws:PrincipalArn"
      values   = local.admin_principal_arns
    }
  }

  statement {
    sid       = "AllowAdminUseThroughService"
    actions   = concat(local.use_actions, ["kms:CreateGrant"])
    resources = ["*"]

    principals {
      type        = "AWS"
      identifiers = ["*"]
    }

    condition {
      test     = "ArnLike"
      variable = "aws:PrincipalArn"
      values   = local.admin_principal_arns
    }

    condition {
      test     = "StringEquals"
      variable = "kms:CallerAccount"
      values   = [local.account_id]
    }

    condition {
      test     = "StringEquals"
      variable = "kms:ViaService"
      values   = local.via_service_endpoints
    }
  }

  dynamic "statement" {
    for_each = length(var.user_principal_arns) > 0 ? toset([var.name]) : toset([])

    content {
      sid       = "AllowUserUseThroughService"
      actions   = local.use_actions
      resources = ["*"]

      principals {
        type        = "AWS"
        identifiers = ["*"]
      }

      condition {
        test     = "ArnLike"
        variable = "aws:PrincipalArn"
        values   = var.user_principal_arns
      }

      condition {
        test     = "StringEquals"
        variable = "kms:CallerAccount"
        values   = [local.account_id]
      }

      condition {
        test     = "StringEquals"
        variable = "kms:ViaService"
        values   = local.via_service_endpoints
      }
    }
  }

  dynamic "statement" {
    for_each = length(var.decrypt_principal_arns) > 0 ? toset([var.name]) : toset([])

    content {
      sid       = "AllowDecryptThroughService"
      actions   = ["kms:Decrypt", "kms:DescribeKey"]
      resources = ["*"]

      principals {
        type        = "AWS"
        identifiers = ["*"]
      }

      condition {
        test     = "ArnLike"
        variable = "aws:PrincipalArn"
        values   = var.decrypt_principal_arns
      }

      dynamic "condition" {
        for_each = var.allow_cross_account_decrypt ? toset([]) : toset([var.name])

        content {
          test     = "StringEquals"
          variable = "kms:CallerAccount"
          values   = [local.account_id]
        }
      }

      condition {
        test     = "StringEquals"
        variable = "kms:ViaService"
        values   = local.via_service_endpoints
      }
    }
  }

  dynamic "statement" {
    for_each = length(var.service_principals) > 0 ? toset([var.name]) : toset([])

    content {
      sid       = "AllowServiceDescribeKey"
      actions   = ["kms:Describe*", "kms:Get*", "kms:List*"]
      resources = ["*"]

      principals {
        type        = "Service"
        identifiers = var.service_principals
      }
    }
  }

  statement {
    sid       = "DenyUseExceptAllowedPrincipals"
    effect    = "Deny"
    actions   = local.denied_use_actions
    resources = ["*"]

    principals {
      type        = "*"
      identifiers = ["*"]
    }

    condition {
      test     = "ArnNotLike"
      variable = "aws:PrincipalArn"
      values   = local.use_exempt_principal_arns
    }

    condition {
      test     = "BoolIfExists"
      variable = "aws:PrincipalIsAWSService"
      values   = ["false"]
    }
  }
}

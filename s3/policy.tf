locals {
  admin_role_arn_patterns = [
    "arn:aws:iam::${local.account_id}:role/aws-reserved/sso.amazonaws.com/AWSReservedSSO_${var.admin_role_name}_*",
    "arn:aws:iam::${local.account_id}:role/aws-reserved/sso.amazonaws.com/*/AWSReservedSSO_${var.admin_role_name}_*",
  ]
  admin_principal_arns = concat(local.admin_role_arn_patterns, var.admin_principal_arns)

  bucket_resources = [
    aws_s3_bucket.main.arn,
    "${aws_s3_bucket.main.arn}/*",
  ]

  admin_read_write_actions = [
    "s3:GetBucketLocation",
    "s3:ListBucket",
    "s3:ListBucketVersions",
    "s3:ListBucketMultipartUploads",
    "s3:ListMultipartUploadParts",
    "s3:GetObject",
    "s3:GetObjectVersion",
    "s3:GetObjectAttributes",
    "s3:GetObjectTagging",
    "s3:PutObject",
    "s3:PutObjectTagging",
    "s3:DeleteObject",
    "s3:DeleteObjectVersion",
    "s3:AbortMultipartUpload",
  ]
}

data "aws_iam_policy_document" "main" {
  source_policy_documents = var.policy_json != null ? [var.policy_json] : []

  statement {
    sid       = "DenyAllExceptAllowedPrincipals"
    effect    = "Deny"
    actions   = ["s3:*"]
    resources = local.bucket_resources

    principals {
      type        = "*"
      identifiers = ["*"]
    }

    condition {
      test     = "ArnNotLike"
      variable = "aws:PrincipalArn"
      values   = concat(local.admin_principal_arns, var.allowed_principal_arns)
    }

    condition {
      test     = "BoolIfExists"
      variable = "aws:PrincipalIsAWSService"
      values   = ["false"]
    }
  }

  statement {
    sid       = "DenyInsecureTransport"
    effect    = "Deny"
    actions   = ["s3:*"]
    resources = local.bucket_resources

    principals {
      type        = "*"
      identifiers = ["*"]
    }

    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["false"]
    }
  }

  statement {
    sid       = "AllowAdminReadWrite"
    effect    = "Allow"
    actions   = local.admin_read_write_actions
    resources = local.bucket_resources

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
}

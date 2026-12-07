data "aws_caller_identity" "current" {}

data "aws_region" "current" {}

locals {
  account_id = data.aws_caller_identity.current.account_id
}

resource "aws_dynamodb_table" "main" {
  name                        = var.name
  billing_mode                = "PAY_PER_REQUEST"
  hash_key                    = var.hash_key
  range_key                   = var.range_key
  deletion_protection_enabled = var.deletion_protection
  stream_enabled              = var.stream_view_type != null
  stream_view_type            = var.stream_view_type
  tags                        = var.tags

  dynamic "attribute" {
    for_each = { for attribute in var.attributes : attribute.name => attribute.type }

    content {
      name = attribute.key
      type = attribute.value
    }
  }

  server_side_encryption {
    enabled     = true
    kms_key_arn = aws_kms_key.main.arn
  }

  point_in_time_recovery {
    enabled = var.point_in_time_recovery
  }

  dynamic "ttl" {
    for_each = var.ttl_attribute != null ? toset([var.ttl_attribute]) : toset([])

    content {
      attribute_name = ttl.value
      enabled        = true
    }
  }
}

resource "aws_dynamodb_resource_policy" "main" {
  resource_arn = aws_dynamodb_table.main.arn
  policy       = data.aws_iam_policy_document.main.json
}

resource "aws_dynamodb_resource_policy" "stream" {
  count = var.stream_view_type != null ? 1 : 0

  resource_arn = aws_dynamodb_table.main.stream_arn
  policy       = data.aws_iam_policy_document.stream[0].json
}

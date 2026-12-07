data "aws_iam_policy_document" "assume_role" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["lambda.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "main" {
  name               = local.function_name
  description        = "Execution role for the ${local.function_name} Lambda function"
  assume_role_policy = data.aws_iam_policy_document.assume_role.json

  tags = var.tags
}

data "aws_iam_policy_document" "logs" {
  statement {
    sid       = "Logs"
    actions   = ["logs:CreateLogStream", "logs:PutLogEvents"]
    resources = ["${aws_cloudwatch_log_group.main.arn}:*"]
  }
}

resource "aws_iam_role_policy" "logs" {
  name   = "logs"
  role   = aws_iam_role.main.id
  policy = data.aws_iam_policy_document.logs.json
}

resource "aws_iam_role_policy" "application" {
  count = var.policy_json != null ? 1 : 0

  name   = "application"
  role   = aws_iam_role.main.id
  policy = var.policy_json
}

# ENI management actions do not support resource-level permissions
data "aws_iam_policy_document" "vpc" {
  #checkov:skip=CKV_AWS_111:EC2 ENI actions required for VPC attachment do not support resource-level permissions
  #checkov:skip=CKV_AWS_356:EC2 ENI actions required for VPC attachment do not support resource-level permissions
  count = var.vpc_config != null ? 1 : 0

  statement {
    sid = "NetworkInterfaces"

    actions = [
      "ec2:CreateNetworkInterface",
      "ec2:DescribeNetworkInterfaces",
      "ec2:DescribeSubnets",
      "ec2:DeleteNetworkInterface",
      "ec2:AssignPrivateIpAddresses",
      "ec2:UnassignPrivateIpAddresses",
    ]

    resources = ["*"]
  }
}

resource "aws_iam_role_policy" "vpc" {
  count = var.vpc_config != null ? 1 : 0

  name   = "vpc"
  role   = aws_iam_role.main.id
  policy = data.aws_iam_policy_document.vpc[0].json
}

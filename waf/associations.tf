resource "aws_wafv2_web_acl_association" "main" {
  for_each = var.resource_arns

  resource_arn = each.value
  web_acl_arn  = aws_wafv2_web_acl.main.arn
}

resource "aws_route53_zone" "main" {
  #checkov:skip=CKV2_AWS_38:DNSSEC needs a us-east-1 KMS key and a registrar DS record; enabled outside this module
  #checkov:skip=CKV2_AWS_39:Query logging needs a us-east-1 log group; enabled outside this module
  name = var.name
  tags = var.tags
}

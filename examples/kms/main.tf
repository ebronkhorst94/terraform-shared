provider "aws" {
  region = "eu-west-2"
}

module "kms" {
  source = "../../kms"

  name                = "s3/example-artifacts"
  description         = "Encrypts the example-artifacts bucket"
  via_services        = ["s3"]
  user_principal_arns = ["arn:aws:iam::111111111111:role/example-app"]
}

module "bucket" {
  source = "../../s3"

  name                   = "example-artifacts"
  kms_key_arn            = module.kms.key_arn
  allowed_principal_arns = ["arn:aws:iam::111111111111:role/example-app"]
}

output "key_arn" {
  value = module.kms.key_arn
}

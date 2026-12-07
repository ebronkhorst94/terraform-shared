provider "aws" {
  region = "eu-west-2"
}

module "secret" {
  source = "../../secret"

  name        = "example-api-key"
  description = "Example third-party API key"

  reader_principal_arns = ["arn:aws:iam::111111111111:role/example-service-execution"]

  tags = {
    Environment = "example"
  }
}

output "secret_arn" {
  value = module.secret.secret_arn
}

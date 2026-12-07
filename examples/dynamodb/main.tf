provider "aws" {
  region = "eu-west-2"
}

module "table" {
  source = "../../dynamodb"

  name          = "example-orders"
  ttl_attribute = "expires_at"

  reader_writer_principal_arns = ["arn:aws:iam::111111111111:role/example-app"]

  tags = {
    Environment = "example"
  }
}

output "table_arn" {
  value = module.table.table_arn
}

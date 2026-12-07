provider "aws" {
  region = "eu-west-2"
}

module "zone" {
  source = "../../hosted-zone"

  name = "example.com"

  tags = {
    Environment = "example"
  }
}

output "name_servers" {
  value = module.zone.name_servers
}

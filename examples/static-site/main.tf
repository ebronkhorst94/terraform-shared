provider "aws" {
  region = "eu-west-2"
}

provider "aws" {
  alias  = "us_east_1"
  region = "us-east-1"
}

module "zone" {
  source = "../../hosted-zone"

  name = "example.com"
}

module "site" {
  source = "../../static-site"

  providers = {
    aws           = aws
    aws.us_east_1 = aws.us_east_1
  }

  name                     = "example-site"
  domain_name              = "example.com"
  alternative_domain_names = ["www.example.com"]
  zone_id                  = module.zone.zone_id

  tags = {
    Environment = "example"
  }
}

output "bucket_id" {
  value = module.site.bucket_id
}

output "distribution_id" {
  value = module.site.distribution_id
}

output "name_servers" {
  value = module.zone.name_servers
}

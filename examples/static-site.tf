module "site_zone" {
  source = "../hosted-zone"

  name = "example.com"
}

module "site" {
  source = "../static-site"

  providers = {
    aws           = aws
    aws.us_east_1 = aws.us_east_1
  }

  name                     = "example-site"
  domain_name              = "example.com"
  alternative_domain_names = ["www.example.com"]
  zone_id                  = module.site_zone.zone_id

  tags = {
    Environment = "example"
  }
}

output "site_bucket_id" {
  value = module.site.bucket_id
}

output "distribution_id" {
  value = module.site.distribution_id
}

output "site_name_servers" {
  value = module.site_zone.name_servers
}

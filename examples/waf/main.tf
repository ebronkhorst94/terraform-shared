provider "aws" {
  region = "eu-west-2"
}

module "waf" {
  source = "../../waf"

  name        = "example"
  environment = "staging"

  resource_arns = {
    alb = "arn:aws:elasticloadbalancing:eu-west-2:111111111111:loadbalancer/app/example-alb/0123456789abcdef"
  }

  protected_path_prefix = "/v1/"
  rate_limit            = 500
  required_header       = "X-Example-Signature"
  redacted_headers      = ["X-Example-Signature"]

  tags = {
    Environment = "example"
  }
}

output "web_acl_arn" {
  value = module.waf.web_acl_arn
}

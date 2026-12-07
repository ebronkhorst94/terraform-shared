data "aws_caller_identity" "current" {}

data "aws_region" "current" {}

locals {
  account_id   = data.aws_caller_identity.current.account_id
  region       = data.aws_region.current.region
  state_bucket = coalesce(var.state_bucket, "tf-backend-${local.account_id}")
}

data "terraform_remote_state" "main" {
  backend = "s3"

  config = {
    bucket = local.state_bucket
    key    = var.state_key
    region = local.region
  }
}

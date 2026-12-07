mock_provider "aws" {
  override_data {
    target = data.aws_caller_identity.current
    values = {
      account_id = "111111111111"
    }
  }

  override_data {
    target = data.aws_iam_policy_document.main
    values = {
      json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}"
    }
  }

  override_resource {
    target          = aws_s3_bucket.main
    override_during = plan
    values = {
      id                          = "example-site-111111111111"
      arn                         = "arn:aws:s3:::example-site-111111111111"
      bucket_regional_domain_name = "example-site-111111111111.s3.eu-west-2.amazonaws.com"
    }
  }

  override_resource {
    target          = aws_cloudfront_distribution.main
    override_during = plan
    values = {
      arn            = "arn:aws:cloudfront::111111111111:distribution/EEXAMPLE"
      domain_name    = "d111111abcdef8.cloudfront.net"
      hosted_zone_id = "Z2FDTNDATAQYW2"
    }
  }
}

mock_provider "aws" {
  alias = "us_east_1"

  override_resource {
    target          = aws_acm_certificate.main
    override_during = plan
    values = {
      arn = "arn:aws:acm:us-east-1:111111111111:certificate/00000000-0000-0000-0000-000000000000"
      domain_validation_options = [
        {
          domain_name           = "example.com"
          resource_record_name  = "_a.example.com."
          resource_record_type  = "CNAME"
          resource_record_value = "_a.acm-validations.aws."
        },
        {
          domain_name           = "www.example.com"
          resource_record_name  = "_b.www.example.com."
          resource_record_type  = "CNAME"
          resource_record_value = "_b.acm-validations.aws."
        },
      ]
    }
  }
}

variables {
  name                     = "example-site"
  domain_name              = "example.com"
  alternative_domain_names = ["www.example.com"]
  zone_id                  = "Z0123456789ABCDEFGHIJ"
}

run "private_bucket" {
  command = plan

  providers = {
    aws           = aws
    aws.us_east_1 = aws.us_east_1
  }

  assert {
    condition     = aws_s3_bucket.main.bucket == "example-site-111111111111"
    error_message = "Bucket must be named <name>-<account_id>."
  }

  assert {
    condition = alltrue([
      aws_s3_bucket_public_access_block.main.block_public_acls,
      aws_s3_bucket_public_access_block.main.block_public_policy,
      aws_s3_bucket_public_access_block.main.ignore_public_acls,
      aws_s3_bucket_public_access_block.main.restrict_public_buckets,
    ])
    error_message = "All public access block settings must be enabled."
  }

  assert {
    condition     = aws_s3_bucket_ownership_controls.main.rule[0].object_ownership == "BucketOwnerEnforced"
    error_message = "Bucket ACLs must be disabled (BucketOwnerEnforced)."
  }

  assert {
    condition     = one(aws_s3_bucket_server_side_encryption_configuration.main.rule).apply_server_side_encryption_by_default[0].sse_algorithm == "AES256"
    error_message = "Bucket must be encrypted with SSE-S3."
  }
}

run "bucket_policy" {
  command = plan

  providers = {
    aws           = aws
    aws.us_east_1 = aws.us_east_1
  }

  assert {
    condition     = length([for s in data.aws_iam_policy_document.main.statement : s if s.effect != "Deny"]) == 1
    error_message = "Bucket policy must contain exactly one allow statement."
  }

  assert {
    condition = alltrue([
      for s in data.aws_iam_policy_document.main.statement : (
        tolist(s.principals)[0].type == "Service" &&
        tolist(s.principals)[0].identifiers == toset(["cloudfront.amazonaws.com"]) &&
        s.actions == toset(["s3:GetObject"])
      ) if s.effect != "Deny"
    ])
    error_message = "Only cloudfront.amazonaws.com may be allowed, and only s3:GetObject."
  }

  assert {
    condition = alltrue([
      for s in data.aws_iam_policy_document.main.statement : anytrue([
        for c in s.condition : c.test == "StringEquals" && c.variable == "AWS:SourceArn" && length(c.values) == 1 && contains(c.values, "arn:aws:cloudfront::111111111111:distribution/EEXAMPLE")
      ]) if s.effect != "Deny"
    ])
    error_message = "CloudFront access must be scoped by AWS:SourceArn to this distribution."
  }

  assert {
    condition = anytrue([
      for s in data.aws_iam_policy_document.main.statement : s.effect == "Deny" && anytrue([
        for c in s.condition : c.variable == "aws:SecureTransport" && length(c.values) == 1 && contains(c.values, "false")
      ])
    ])
    error_message = "Bucket policy must deny insecure transport."
  }

  assert {
    condition     = aws_s3_bucket_policy.main.bucket == "example-site-111111111111"
    error_message = "Bucket policy must be attached to the site bucket."
  }
}

run "cloudfront" {
  command = plan

  providers = {
    aws           = aws
    aws.us_east_1 = aws.us_east_1
  }

  assert {
    condition     = aws_cloudfront_origin_access_control.main.origin_access_control_origin_type == "s3"
    error_message = "OAC must be for an S3 origin."
  }

  assert {
    condition     = aws_cloudfront_origin_access_control.main.signing_behavior == "always"
    error_message = "OAC must always sign requests."
  }

  assert {
    condition     = aws_cloudfront_origin_access_control.main.signing_protocol == "sigv4"
    error_message = "OAC must sign with sigv4."
  }

  assert {
    condition     = one(aws_cloudfront_distribution.main.origin).domain_name == "example-site-111111111111.s3.eu-west-2.amazonaws.com"
    error_message = "Distribution must use the bucket's regional domain as its origin."
  }

  assert {
    condition     = length(one(aws_cloudfront_distribution.main.origin).s3_origin_config) == 0 && length(one(aws_cloudfront_distribution.main.origin).custom_origin_config) == 0
    error_message = "Origin must use OAC, not a legacy OAI or custom origin."
  }

  assert {
    condition     = aws_cloudfront_distribution.main.default_cache_behavior[0].viewer_protocol_policy == "redirect-to-https"
    error_message = "Viewers must be redirected to HTTPS."
  }

  assert {
    condition     = toset(aws_cloudfront_distribution.main.default_cache_behavior[0].allowed_methods) == toset(["GET", "HEAD"])
    error_message = "Only GET and HEAD may be allowed."
  }

  assert {
    condition     = aws_cloudfront_distribution.main.viewer_certificate[0].minimum_protocol_version == "TLSv1.2_2021"
    error_message = "Minimum viewer TLS version must be TLSv1.2_2021."
  }

  assert {
    condition     = aws_cloudfront_distribution.main.viewer_certificate[0].ssl_support_method == "sni-only"
    error_message = "Viewer certificate must use SNI."
  }

  assert {
    condition     = toset(aws_cloudfront_distribution.main.aliases) == toset(["example.com", "www.example.com"])
    error_message = "Distribution aliases must be domain_name plus alternative_domain_names."
  }

  assert {
    condition     = aws_cloudfront_distribution.main.price_class == "PriceClass_100"
    error_message = "Price class must default to PriceClass_100."
  }
}

run "certificate_and_dns" {
  command = plan

  providers = {
    aws           = aws
    aws.us_east_1 = aws.us_east_1
  }

  assert {
    condition     = aws_acm_certificate.main.domain_name == "example.com"
    error_message = "Certificate must cover domain_name."
  }

  assert {
    condition     = toset(aws_acm_certificate.main.subject_alternative_names) == toset(["www.example.com"])
    error_message = "Certificate must cover alternative_domain_names."
  }

  assert {
    condition     = aws_acm_certificate.main.validation_method == "DNS"
    error_message = "Certificate must validate via DNS."
  }

  assert {
    condition     = length(aws_route53_record.validation) == 2
    error_message = "One validation record per certificate domain."
  }

  assert {
    condition     = toset(keys(aws_route53_record.alias)) == toset(["example.com-A", "example.com-AAAA", "www.example.com-A", "www.example.com-AAAA"])
    error_message = "A and AAAA alias records must exist for every domain."
  }
}

run "invalid_name" {
  command = plan

  providers = {
    aws           = aws
    aws.us_east_1 = aws.us_east_1
  }

  variables {
    name = "Example_Site"
  }

  expect_failures = [var.name]
}

run "invalid_domain_name" {
  command = plan

  providers = {
    aws           = aws
    aws.us_east_1 = aws.us_east_1
  }

  variables {
    domain_name = "https://example.com"
  }

  expect_failures = [var.domain_name]
}

run "invalid_alternative_domain_names" {
  command = plan

  providers = {
    aws           = aws
    aws.us_east_1 = aws.us_east_1
  }

  variables {
    alternative_domain_names = ["www.example.com."]
  }

  expect_failures = [var.alternative_domain_names]
}

run "invalid_zone_id" {
  command = plan

  providers = {
    aws           = aws
    aws.us_east_1 = aws.us_east_1
  }

  variables {
    zone_id = "example.com"
  }

  expect_failures = [var.zone_id]
}

run "invalid_not_found_page" {
  command = plan

  providers = {
    aws           = aws
    aws.us_east_1 = aws.us_east_1
  }

  variables {
    not_found_page = "404.html"
  }

  expect_failures = [var.not_found_page]
}

run "invalid_price_class" {
  command = plan

  providers = {
    aws           = aws
    aws.us_east_1 = aws.us_east_1
  }

  variables {
    price_class = "PriceClass_50"
  }

  expect_failures = [var.price_class]
}

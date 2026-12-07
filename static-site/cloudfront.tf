data "aws_cloudfront_cache_policy" "main" {
  name = "Managed-CachingOptimized"
}

data "aws_cloudfront_response_headers_policy" "main" {
  name = "Managed-SecurityHeadersPolicy"
}

resource "aws_cloudfront_origin_access_control" "main" {
  name                              = local.bucket_name
  origin_access_control_origin_type = "s3"
  signing_behavior                  = "always"
  signing_protocol                  = "sigv4"
}

resource "aws_cloudfront_function" "main" {
  name    = "${var.name}-viewer-request"
  runtime = "cloudfront-js-2.0"
  publish = true
  code    = templatefile("${path.module}/functions/viewer-request.js", { domain_name = var.domain_name })
}

# Static content from a private origin; a CloudFront web ACL is optional per site and adds cost
#trivy:ignore:AWS-0011
resource "aws_cloudfront_distribution" "main" {
  #checkov:skip=CKV2_AWS_47:No web ACL is attached by default; see CKV_AWS_68
  #checkov:skip=CKV_AWS_68:Static content from a private origin; a CloudFront web ACL is optional per site and adds cost
  #checkov:skip=CKV_AWS_86:Access logging needs a log bucket outside this module's scope
  #checkov:skip=CKV_AWS_310:Single S3 origin; S3 durability makes origin failover unnecessary
  #checkov:skip=CKV_AWS_374:Public website; geo restriction is not applicable by default
  enabled             = true
  is_ipv6_enabled     = true
  http_version        = "http2and3"
  price_class         = var.price_class
  default_root_object = "index.html"
  aliases             = local.domains
  tags                = var.tags

  origin {
    origin_id                = aws_s3_bucket.main.id
    domain_name              = aws_s3_bucket.main.bucket_regional_domain_name
    origin_access_control_id = aws_cloudfront_origin_access_control.main.id
  }

  default_cache_behavior {
    target_origin_id           = aws_s3_bucket.main.id
    viewer_protocol_policy     = "redirect-to-https"
    allowed_methods            = ["GET", "HEAD"]
    cached_methods             = ["GET", "HEAD"]
    compress                   = true
    cache_policy_id            = data.aws_cloudfront_cache_policy.main.id
    response_headers_policy_id = data.aws_cloudfront_response_headers_policy.main.id

    function_association {
      event_type   = "viewer-request"
      function_arn = aws_cloudfront_function.main.arn
    }
  }

  dynamic "custom_error_response" {
    for_each = toset([403, 404])

    content {
      error_code            = custom_error_response.value
      response_code         = 404
      response_page_path    = var.not_found_page
      error_caching_min_ttl = 60
    }
  }

  restrictions {
    geo_restriction {
      restriction_type = "none"
    }
  }

  viewer_certificate {
    acm_certificate_arn      = aws_acm_certificate_validation.main.certificate_arn
    ssl_support_method       = "sni-only"
    minimum_protocol_version = "TLSv1.2_2021"
  }
}

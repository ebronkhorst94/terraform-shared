output "bucket_id" {
  description = "Name (ID) of the bucket holding the site content"
  value       = aws_s3_bucket.main.id
}

output "bucket_arn" {
  description = "ARN of the bucket holding the site content"
  value       = aws_s3_bucket.main.arn
}

output "distribution_id" {
  description = "CloudFront distribution ID, for cache invalidation"
  value       = aws_cloudfront_distribution.main.id
}

output "distribution_arn" {
  description = "CloudFront distribution ARN"
  value       = aws_cloudfront_distribution.main.arn
}

output "distribution_domain_name" {
  description = "CloudFront generated domain name"
  value       = aws_cloudfront_distribution.main.domain_name
}

output "certificate_arn" {
  description = "ARN of the us-east-1 ACM certificate"
  value       = aws_acm_certificate.main.arn
}

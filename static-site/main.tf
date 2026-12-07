data "aws_caller_identity" "current" {}

locals {
  account_id  = data.aws_caller_identity.current.account_id
  bucket_name = "${var.name}-${local.account_id}"
  domains     = concat([var.domain_name], var.alternative_domain_names)
}

resource "aws_s3_bucket" "main" {
  #checkov:skip=CKV_AWS_144:Cross-region replication is a consumer decision with cost; needs a second bucket and role
  #checkov:skip=CKV_AWS_18:Access logging needs a dedicated log bucket outside this module's scope
  #checkov:skip=CKV_AWS_145:Public site content served via CloudFront OAC; SSE-S3 avoids a CloudFront key grant for no confidentiality gain
  #checkov:skip=CKV_AWS_21:Content is redeployed from source on every release; versioning adds cost without recovery value
  #checkov:skip=CKV2_AWS_61:Objects are replaced on deploy; no expiry applies to live site content
  #checkov:skip=CKV2_AWS_62:Event notifications depend on consumer workflows
  bucket = local.bucket_name
  tags   = var.tags
}

resource "aws_s3_bucket_ownership_controls" "main" {
  bucket = aws_s3_bucket.main.id

  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_public_access_block" "main" {
  bucket = aws_s3_bucket.main.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Public site content served via CloudFront OAC; SSE-KMS would need a CloudFront key grant for no confidentiality gain
#trivy:ignore:AWS-0132
resource "aws_s3_bucket_server_side_encryption_configuration" "main" {
  bucket = aws_s3_bucket.main.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_policy" "main" {
  bucket = aws_s3_bucket.main.id
  policy = data.aws_iam_policy_document.main.json

  depends_on = [aws_s3_bucket_public_access_block.main]
}

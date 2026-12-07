provider "aws" {
  region = "eu-west-2"
}

data "aws_iam_policy_document" "reader" {
  statement {
    sid       = "AllowExampleReaderGetObject"
    actions   = ["s3:GetObject"]
    resources = ["${module.bucket.bucket_arn}/*"]

    principals {
      type        = "AWS"
      identifiers = ["arn:aws:iam::111111111111:role/example-reader"]
    }
  }
}

module "bucket" {
  source = "../../s3"

  name               = "example-artifacts"
  policy_json        = data.aws_iam_policy_document.reader.json
  versioning_enabled = true
  expiration_days    = 90

  allowed_principal_arns = ["arn:aws:iam::111111111111:role/example-reader"]

  tags = {
    Environment = "example"
  }
}

output "bucket_id" {
  value = module.bucket.bucket_id
}

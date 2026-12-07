provider "aws" {
  region = "eu-west-2"
}

data "archive_file" "main" {
  type                    = "zip"
  source_content          = "def handler(event, context):\n    return {\"statusCode\": 200}\n"
  source_content_filename = "handler.py"
  output_path             = "${path.module}/.terraform/build/function.zip"
}

data "aws_iam_policy_document" "application" {
  statement {
    actions   = ["secretsmanager:GetSecretValue"]
    resources = ["arn:aws:secretsmanager:eu-west-2:111111111111:secret:example/app-AbCdEf"]
  }
}

module "lambda" {
  source = "../../lambda"

  name        = "example"
  environment = "staging"
  filename    = data.archive_file.main.output_path
  handler     = "handler.handler"
  policy_json = data.aws_iam_policy_document.application.json

  environment_variables = {
    SECRET_ID = "example/app"
  }
}

output "alias_arn" {
  value = module.lambda.alias_arn
}

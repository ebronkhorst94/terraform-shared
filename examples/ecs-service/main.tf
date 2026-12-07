provider "aws" {
  region = "eu-west-2"
}

data "aws_iam_policy_document" "task" {
  statement {
    actions   = ["sqs:ReceiveMessage", "sqs:DeleteMessage"]
    resources = ["arn:aws:sqs:eu-west-2:111111111111:example-queue"]
  }
}

module "ecs_service" {
  source = "../../ecs-service"

  name                       = "example-api"
  environment                = "staging"
  cluster_arn                = "arn:aws:ecs:eu-west-2:111111111111:cluster/example"
  vpc_id                     = "vpc-0123456789abcdef0"
  subnet_ids                 = ["subnet-0123456789abcdef0", "subnet-0123456789abcdef1"]
  baseline_security_group_id = "sg-0123456789abcdef0"
  image                      = "111111111111.dkr.ecr.eu-west-2.amazonaws.com/example-api@sha256:0000000000000000000000000000000000000000000000000000000000000000"

  secrets = {
    API_KEY = "arn:aws:secretsmanager:eu-west-2:111111111111:secret:example/api-AbCdEf"
  }

  task_policy_json = data.aws_iam_policy_document.task.json
}

output "service_name" {
  value = module.ecs_service.service_name
}

output "security_group_id" {
  value = module.ecs_service.security_group_id
}

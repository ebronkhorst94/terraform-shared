provider "aws" {
  region = "eu-west-2"
}

module "ctx" {
  source = "../../ctx"
}

output "vpc_id" {
  value = module.ctx.vpc_id
}

output "private_subnet_ids" {
  value = module.ctx.private_subnet_ids
}

output "ecs_cluster_arn" {
  value = module.ctx.ecs_cluster_arn
}

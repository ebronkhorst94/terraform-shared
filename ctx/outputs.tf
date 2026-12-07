output "account_id" {
  description = "ID of the AWS account the context was read from"
  value       = local.account_id
}

output "region" {
  description = "Region of the configured provider"
  value       = local.region
}

output "route53_zone_id" {
  description = "ID of the public hosted zone"
  value       = data.terraform_remote_state.main.outputs.route53_zone_id
}

output "route53_zone_name_servers" {
  description = "Name servers of the public hosted zone, delegated manually at the registrar"
  value       = data.terraform_remote_state.main.outputs.route53_zone_name_servers
}

output "acm_regional_certificate_arn" {
  description = "ARN of the regional certificate for resources in the provider's region"
  value       = data.terraform_remote_state.main.outputs.acm_regional_certificate_arn
}

output "acm_cloudfront_certificate_arn" {
  description = "ARN of the us-east-1 certificate for CloudFront distributions, null when the account has none"
  value       = try(data.terraform_remote_state.main.outputs.acm_cloudfront_certificate_arn, null)
}

output "vpc_id" {
  description = "ID of the VPC"
  value       = data.terraform_remote_state.main.outputs.vpc_id
}

output "vpc_cidr" {
  description = "CIDR block of the VPC"
  value       = data.terraform_remote_state.main.outputs.vpc_cidr
}

output "availability_zones" {
  description = "Availability zones in use"
  value       = data.terraform_remote_state.main.outputs.availability_zones
}

output "public_subnet_ids" {
  description = "Map of availability zone to public subnet ID"
  value       = data.terraform_remote_state.main.outputs.public_subnet_ids
}

output "private_subnet_ids" {
  description = "Map of availability zone to private (app) subnet ID"
  value       = data.terraform_remote_state.main.outputs.private_subnet_ids
}

output "data_subnet_ids" {
  description = "Map of availability zone to data subnet ID. No internet route."
  value       = data.terraform_remote_state.main.outputs.data_subnet_ids
}

output "nat_public_ip" {
  description = "Public IP of the NAT gateway, null when disabled"
  value       = data.terraform_remote_state.main.outputs.nat_public_ip
}

output "vpc_endpoints_security_group_id" {
  description = "ID of the interface VPC endpoint security group"
  value       = data.terraform_remote_state.main.outputs.vpc_endpoints_security_group_id
}

output "vpc_s3_gateway_prefix_list_id" {
  description = "Managed prefix list ID of the S3 gateway VPC endpoint"
  value       = data.terraform_remote_state.main.outputs.vpc_s3_gateway_prefix_list_id
}

output "ecs_cluster_arn" {
  description = "ARN of the ECS cluster"
  value       = data.terraform_remote_state.main.outputs.ecs_cluster_arn
}

output "ecs_cluster_name" {
  description = "Name of the ECS cluster"
  value       = data.terraform_remote_state.main.outputs.ecs_cluster_name
}

output "ecs_baseline_security_group_id" {
  description = "ID of the baseline security group attached to every Fargate task"
  value       = data.terraform_remote_state.main.outputs.ecs_baseline_security_group_id
}

output "ecs_internet_egress_security_group_id" {
  description = "ID of the opt-in internet egress security group"
  value       = data.terraform_remote_state.main.outputs.ecs_internet_egress_security_group_id
}

output "ecs_service_connect_namespace_arn" {
  description = "ARN of the Service Connect HTTP namespace"
  value       = data.terraform_remote_state.main.outputs.ecs_service_connect_namespace_arn
}

output "ecs_service_connect_namespace_name" {
  description = "Name of the Service Connect HTTP namespace"
  value       = data.terraform_remote_state.main.outputs.ecs_service_connect_namespace_name
}

output "ecs_log_group_name" {
  description = "Name of the cluster CloudWatch log group"
  value       = data.terraform_remote_state.main.outputs.ecs_log_group_name
}

output "api_gateway_id" {
  description = "ID of the shared HTTP API to attach routes and integrations to, null when the account has none"
  value       = try(data.terraform_remote_state.main.outputs.api_gateway_id, null)
}

output "api_gateway_execution_arn" {
  description = "Execution ARN of the shared HTTP API, for aws_lambda_permission source_arn, null when the account has none"
  value       = try(data.terraform_remote_state.main.outputs.api_gateway_execution_arn, null)
}

output "api_gateway_stage_name" {
  description = "Auto-deployed stage of the shared HTTP API, null when the account has none"
  value       = try(data.terraform_remote_state.main.outputs.api_gateway_stage_name, null)
}

output "api_gateway_domain_name" {
  description = "Custom domain of the shared HTTP API, null when the account has none"
  value       = try(data.terraform_remote_state.main.outputs.api_gateway_domain_name, null)
}

output "api_gateway_url" {
  description = "Base URL of the shared HTTP API, null when the account has none"
  value       = try(data.terraform_remote_state.main.outputs.api_gateway_url, null)
}

output "all" {
  description = "Full terraform-core outputs map for values not exposed individually"
  value       = data.terraform_remote_state.main.outputs
}

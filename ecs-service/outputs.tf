output "service_name" {
  description = "Name of the ECS service"
  value       = one(concat(aws_ecs_service.main[*].name, aws_ecs_service.autoscaled[*].name))
}

output "service_arn" {
  description = "ARN of the ECS service"
  value       = one(concat(aws_ecs_service.main[*].id, aws_ecs_service.autoscaled[*].id))
}

output "task_definition_arn" {
  description = "ARN (with revision) of the task definition"
  value       = aws_ecs_task_definition.main.arn
}

output "security_group_id" {
  description = "ID of the service security group. Reference it in other services' connections."
  value       = aws_security_group.main.id
}

output "task_role_arn" {
  description = "ARN of the application task role"
  value       = aws_iam_role.task.arn
}

output "task_role_name" {
  description = "Name of the application task role"
  value       = aws_iam_role.task.name
}

output "execution_role_arn" {
  description = "ARN of the execution role"
  value       = aws_iam_role.execution.arn
}

output "log_group_name" {
  description = "Name of the service log group"
  value       = aws_cloudwatch_log_group.main.name
}

output "service_connect_dns_name" {
  description = "Service Connect DNS name, null when the service is client-only"
  value       = var.service_connect_register ? var.name : null
}

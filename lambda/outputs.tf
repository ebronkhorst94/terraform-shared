output "function_name" {
  description = "Name of the function"
  value       = aws_lambda_function.main.function_name
}

output "function_arn" {
  description = "Unqualified ARN of the function"
  value       = aws_lambda_function.main.arn
}

output "alias_name" {
  description = "Name of the alias callers invoke"
  value       = aws_lambda_alias.main.name
}

output "alias_arn" {
  description = "ARN of the alias. Point schedules, triggers and invoke permissions here, not at the function."
  value       = aws_lambda_alias.main.arn
}

output "role_arn" {
  description = "ARN of the execution role"
  value       = aws_iam_role.main.arn
}

output "role_name" {
  description = "Name of the execution role"
  value       = aws_iam_role.main.name
}

output "log_group_name" {
  description = "Name of the function log group"
  value       = aws_cloudwatch_log_group.main.name
}

output "log_group_arn" {
  description = "ARN of the function log group"
  value       = aws_cloudwatch_log_group.main.arn
}

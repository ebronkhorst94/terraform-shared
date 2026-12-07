output "table_name" {
  description = "Name of the table"
  value       = aws_dynamodb_table.main.name
}

output "table_arn" {
  description = "ARN of the table"
  value       = aws_dynamodb_table.main.arn
}

output "stream_arn" {
  description = "ARN of the table's stream; null when streams are disabled"
  value       = var.stream_view_type != null ? aws_dynamodb_table.main.stream_arn : null
}

output "kms_key_arn" {
  description = "ARN of the KMS key encrypting the table"
  value       = aws_kms_key.main.arn
}

output "kms_key_alias" {
  description = "Alias name of the KMS key encrypting the table"
  value       = aws_kms_alias.main.name
}

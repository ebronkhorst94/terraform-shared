output "key_arn" {
  description = "ARN of the key"
  value       = aws_kms_key.main.arn
}

output "key_id" {
  description = "ID of the key"
  value       = aws_kms_key.main.key_id
}

output "alias_name" {
  description = "Alias name (alias/<name>)"
  value       = aws_kms_alias.main.name
}

output "alias_arn" {
  description = "ARN of the alias"
  value       = aws_kms_alias.main.arn
}

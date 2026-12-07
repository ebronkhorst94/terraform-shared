output "secret_id" {
  description = "ID (ARN) of the secret"
  value       = aws_secretsmanager_secret.main.id
}

output "secret_arn" {
  description = "ARN of the secret"
  value       = aws_secretsmanager_secret.main.arn
}

output "secret_name" {
  description = "Name of the secret"
  value       = aws_secretsmanager_secret.main.name
}

output "kms_key_arn" {
  description = "ARN of the KMS key encrypting the secret. Null when the AWS-managed aws/secretsmanager key is used."
  value       = local.kms_key_arn
}

output "kms_key_id" {
  description = "KMS key encrypting the secret, as recorded on the secret. Null when the AWS-managed aws/secretsmanager key is used."
  value       = aws_secretsmanager_secret.main.kms_key_id
}

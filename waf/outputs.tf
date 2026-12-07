output "web_acl_arn" {
  description = "ARN of the web ACL, for association with additional resources"
  value       = aws_wafv2_web_acl.main.arn
}

output "web_acl_id" {
  description = "ID of the web ACL"
  value       = aws_wafv2_web_acl.main.id
}

output "log_group_name" {
  description = "Name of the log group WAF delivers request logs to"
  value       = aws_cloudwatch_log_group.main.name
}

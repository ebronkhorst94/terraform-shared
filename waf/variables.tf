variable "name" {
  description = "Service name used as the resource name prefix."
  type        = string
}

variable "environment" {
  description = "Deployment environment, suffixed to resource names."
  type        = string
}

variable "resource_arns" {
  description = "Regional resource ARNs the web ACL is associated with, keyed by name."
  type        = map(string)
  default     = {}
}

variable "protected_path_prefix" {
  description = "Path prefix the rate limit and header rules are scoped to. Requests outside it are not evaluated."
  type        = string
  default     = "/"
}

variable "required_header" {
  description = "Header that must be present on requests under the protected path prefix. Null disables the rule. Presence only, the value is not inspected."
  type        = string
  default     = null
}

variable "rate_limit" {
  description = "Requests per five-minute window from one IP before it is blocked."
  type        = number
  default     = 1000

  validation {
    condition     = var.rate_limit >= 10
    error_message = "AWS WAF requires a rate limit of at least 10."
  }
}

variable "enable_common_rule_set" {
  description = "Adds AWSManagedRulesCommonRuleSet. Its body and size rules reject large form posts and websocket upgrades, so enable it deliberately with measured exclusions."
  type        = bool
  default     = false
}

variable "redacted_headers" {
  description = "Additional headers redacted from the WAF logs, on top of authorization and cookie which are always redacted."
  type        = list(string)
  default     = []
}

variable "log_retention_days" {
  description = "Retention of the WAF log group."
  type        = number
  default     = 30
}

variable "tags" {
  description = "Tags applied to all resources."
  type        = map(string)
  default     = {}
}

variable "name" {
  description = "Service name used as the resource name prefix."
  type        = string

  validation {
    condition     = can(regex("^[A-Za-z0-9_-]{1,126}$", var.name))
    error_message = "Name must be 1-126 alphanumeric characters, hyphens or underscores."
  }
}

variable "environment" {
  description = "Deployment environment, suffixed to resource names."
  type        = string

  validation {
    condition     = can(regex("^[A-Za-z0-9_-]{1,126}$", var.environment))
    error_message = "Environment must be 1-126 alphanumeric characters, hyphens or underscores."
  }
}

variable "resource_arns" {
  description = "Regional resource ARNs the web ACL is associated with, keyed by name."
  type        = map(string)
  default     = {}

  validation {
    condition     = alltrue([for arn in values(var.resource_arns) : can(regex("^arn:aws[a-z-]*:", arn))])
    error_message = "Resource ARNs must be ARNs, e.g. arn:aws:elasticloadbalancing:eu-west-2:111111111111:loadbalancer/app/example/0123456789abcdef."
  }
}

variable "protected_path_prefix" {
  description = "Path prefix the rate limit and header rules are scoped to. Requests outside it are not evaluated."
  type        = string
  default     = "/"

  validation {
    condition     = startswith(var.protected_path_prefix, "/") && length(var.protected_path_prefix) <= 200
    error_message = "Protected path prefix must begin with / and be at most 200 characters."
  }
}

variable "required_header" {
  description = "Header that must be present on requests under the protected path prefix. Null disables the rule. Presence only, the value is not inspected."
  type        = string
  default     = null

  validation {
    condition     = var.required_header == null || can(regex("^[!#$%&'*+.^_`|~0-9A-Za-z-]{1,64}$", var.required_header))
    error_message = "Required header must be a valid HTTP header name of at most 64 characters, or null."
  }
}

variable "rate_limit" {
  description = "Requests per five-minute window from one IP before it is blocked."
  type        = number
  default     = 1000

  validation {
    condition     = var.rate_limit >= 10 && var.rate_limit <= 2000000000 && floor(var.rate_limit) == var.rate_limit
    error_message = "AWS WAF requires a whole-number rate limit between 10 and 2,000,000,000."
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

  validation {
    condition     = alltrue([for header in var.redacted_headers : can(regex("^[!#$%&'*+.^_`|~0-9A-Za-z-]{1,64}$", header))])
    error_message = "Redacted headers must be valid HTTP header names of at most 64 characters."
  }
}

variable "log_retention_days" {
  description = "Retention of the WAF log group."
  type        = number
  default     = 30

  validation {
    condition     = contains([0, 1, 3, 5, 7, 14, 30, 60, 90, 120, 150, 180, 365, 400, 545, 731, 1096, 1827, 2192, 2557, 2922, 3288, 3653], var.log_retention_days)
    error_message = "Log retention days must be a CloudWatch Logs retention value: 0 (never expire), 1, 3, 5, 7, 14, 30, 60, 90, 120, 150, 180, 365, 400, 545, 731, 1096, 1827, 2192, 2557, 2922, 3288 or 3653."
  }
}

variable "tags" {
  description = "Tags applied to all resources."
  type        = map(string)
  default     = {}
}

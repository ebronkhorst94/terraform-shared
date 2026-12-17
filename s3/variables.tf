variable "name" {
  description = "Base bucket name. The account ID is appended: \"<name>-<account_id>\"."
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9-]{0,48}[a-z0-9]$", var.name))
    error_message = "name must be 2-50 lowercase alphanumeric or hyphen characters (account ID suffix is added automatically)."
  }
}

variable "policy_json" {
  description = "Rendered aws_iam_policy_document JSON merged into the bucket policy. These statements are the only grants beyond the admin role."
  type        = string
  default     = null
}

variable "admin_role_name" {
  description = "IAM Identity Center permission set name granted admin read/write and exempt from the deny. Matches arn:aws:iam::<account>:role/aws-reserved/sso.amazonaws.com/AWSReservedSSO_<name>_*, with or without a region segment before the role name."
  type        = string
  default     = "SAML_FullAccess"

  validation {
    condition     = can(regex("^[\\w+=,.@-]{1,32}$", var.admin_role_name))
    error_message = "admin_role_name must be a valid permission set name (1-32 characters, no wildcards)."
  }
}

variable "admin_principal_arns" {
  description = "Extra IAM principal ARNs (wildcards allowed) with the same rights as the admin role: exempt from every deny and, where the module creates a KMS key, its key administrators. For CI roles that apply the stack."
  type        = list(string)
  default     = []

  validation {
    condition     = alltrue([for arn in var.admin_principal_arns : startswith(arn, "arn:aws:iam::")])
    error_message = "admin_principal_arns must be IAM ARNs (arn:aws:iam::...)."
  }
}

variable "allowed_principal_arns" {
  description = "IAM principal ARNs (wildcards allowed) exempt from the deny-all statement. Must cover every IAM principal granted access in policy_json. AWS service principals need no entry."
  type        = list(string)
  default     = []

  validation {
    condition     = alltrue([for arn in var.allowed_principal_arns : startswith(arn, "arn:aws:iam::")])
    error_message = "allowed_principal_arns must be IAM ARNs (arn:aws:iam::...)."
  }
}

variable "kms_key_arn" {
  description = "KMS key ARN for SSE-KMS. Null uses SSE-S3 (AES256)."
  type        = string
  default     = null
}

variable "versioning_enabled" {
  description = "Whether object versioning is enabled."
  type        = bool
  default     = false
}

variable "expiration_days" {
  description = "Days before current objects expire (and noncurrent versions, when versioned). Null disables expiry."
  type        = number
  default     = null

  validation {
    condition     = var.expiration_days == null || try(var.expiration_days > 0, false)
    error_message = "expiration_days must be a positive number or null."
  }
}

variable "cors_rules" {
  description = "CORS rules for browser access (e.g. presigned PUT uploads). Only affects preflight; access is still governed by the bucket policy and IAM. Empty disables CORS."
  type = list(object({
    allowed_methods = list(string)
    allowed_origins = list(string)
    allowed_headers = optional(list(string), [])
    expose_headers  = optional(list(string), [])
    max_age_seconds = optional(number)
  }))
  default = []

  validation {
    condition = alltrue([
      for rule in var.cors_rules : length(rule.allowed_methods) > 0 && alltrue([for method in rule.allowed_methods : contains(["GET", "PUT", "POST", "DELETE", "HEAD"], method)])
    ])
    error_message = "cors_rules allowed_methods must be non-empty and contain only GET, PUT, POST, DELETE or HEAD."
  }

  validation {
    condition = alltrue([
      for rule in var.cors_rules : length(rule.allowed_origins) > 0 && alltrue([for origin in rule.allowed_origins : length(trimspace(origin)) > 0])
    ])
    error_message = "cors_rules allowed_origins must be non-empty and contain no empty strings."
  }
}

variable "tags" {
  description = "Tags applied to the bucket."
  type        = map(string)
  default     = {}
}

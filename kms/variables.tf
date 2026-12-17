variable "name" {
  description = "Alias name without the alias/ prefix, e.g. \"secret/example-app\". Creates alias/<name>."
  type        = string

  validation {
    condition     = can(regex("^[a-zA-Z0-9/_-]{1,250}$", var.name)) && !startswith(var.name, "aws/")
    error_message = "name must be 1-250 characters of [a-zA-Z0-9/_-] and must not start with aws/."
  }
}

variable "description" {
  description = "Key description."
  type        = string

  validation {
    condition     = length(var.description) <= 8192
    error_message = "description must be at most 8192 characters."
  }
}

variable "via_services" {
  description = "AWS service prefixes (e.g. \"secretsmanager\", \"dynamodb\", \"s3\") through which the key may be used. Grants are limited to kms:ViaService <service>.<region>.amazonaws.com."
  type        = list(string)

  validation {
    condition     = length(var.via_services) > 0 && alltrue([for s in var.via_services : can(regex("^[a-z0-9-]+$", s))])
    error_message = "via_services must be a non-empty list of AWS service prefixes such as \"secretsmanager\"."
  }
}

variable "user_principal_arns" {
  description = "Same-account IAM principal ARNs (wildcards allowed) granted encrypt, decrypt and data key generation through via_services."
  type        = list(string)
  default     = []

  validation {
    condition     = alltrue([for arn in var.user_principal_arns : startswith(arn, "arn:aws:iam::")])
    error_message = "user_principal_arns must be IAM ARNs (arn:aws:iam::...)."
  }
}

variable "decrypt_principal_arns" {
  description = "IAM principal ARNs (wildcards allowed) granted decrypt and DescribeKey only, through via_services."
  type        = list(string)
  default     = []

  validation {
    condition     = alltrue([for arn in var.decrypt_principal_arns : startswith(arn, "arn:aws:iam::")])
    error_message = "decrypt_principal_arns must be IAM ARNs (arn:aws:iam::...)."
  }
}

variable "allow_cross_account_decrypt" {
  description = "Allow decrypt_principal_arns in other accounts. When false, decrypt is limited to callers in this account."
  type        = bool
  default     = false
}

variable "service_principals" {
  description = "AWS service principals (e.g. \"dynamodb.amazonaws.com\") granted kms:Describe*, kms:Get* and kms:List* on the key."
  type        = list(string)
  default     = []

  validation {
    condition     = alltrue([for p in var.service_principals : endswith(p, ".amazonaws.com")])
    error_message = "service_principals must be AWS service principals ending in .amazonaws.com."
  }
}

variable "policy_json" {
  description = "Rendered aws_iam_policy_document JSON merged into the key policy. Statements reusing a module Sid are dropped."
  type        = string
  default     = null
}

variable "admin_role_name" {
  description = "IAM Identity Center permission set name that administers the key and may use it through via_services. Matches arn:aws:iam::<account>:role/aws-reserved/sso.amazonaws.com/AWSReservedSSO_<name>_*, with or without a region segment before the role name."
  type        = string
  default     = "SAML_FullAccess"

  validation {
    condition     = can(regex("^[\\w+=,.@-]{1,32}$", var.admin_role_name))
    error_message = "admin_role_name must be a valid permission set name (1-32 characters, no wildcards)."
  }
}

variable "admin_principal_arns" {
  description = "Extra IAM principal ARNs (wildcards allowed) with the same rights as the admin role. For CI roles that apply the stack."
  type        = list(string)
  default     = []

  validation {
    condition     = alltrue([for arn in var.admin_principal_arns : startswith(arn, "arn:aws:iam::")])
    error_message = "admin_principal_arns must be IAM ARNs (arn:aws:iam::...)."
  }
}

variable "deletion_window_in_days" {
  description = "Days KMS waits before deleting the key after it is destroyed."
  type        = number
  default     = 30

  validation {
    condition     = var.deletion_window_in_days >= 7 && var.deletion_window_in_days <= 30
    error_message = "deletion_window_in_days must be between 7 and 30."
  }
}

variable "tags" {
  description = "Tags applied to the key."
  type        = map(string)
  default     = {}
}

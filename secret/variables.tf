variable "name" {
  description = "Name of the secret, without the /secret/ prefix the module adds. Account-scoped, so no account ID suffix is added."
  type        = string

  validation {
    condition     = can(regex("^[a-zA-Z0-9/_+=.@-]{1,504}$", var.name))
    error_message = "name must be 1-504 characters of [a-zA-Z0-9/_+=.@-]."
  }

  validation {
    condition     = !startswith(var.name, "/")
    error_message = "name must not start with /; the module adds the /secret/ prefix."
  }

  validation {
    condition     = !startswith(var.name, "secret/")
    error_message = "name must not repeat the secret/ prefix; the module adds it."
  }
}

variable "description" {
  description = "Description of the secret."
  type        = string
  default     = null
}

variable "reader_principal_arns" {
  description = "IAM principal ARNs (wildcards allowed) granted GetSecretValue and DescribeSecret, and exempt from the deny-all statement. Cross-account readers require kms_key_arn."
  type        = list(string)
  default     = []

  validation {
    condition     = alltrue([for arn in var.reader_principal_arns : startswith(arn, "arn:aws:iam::")])
    error_message = "reader_principal_arns must be IAM ARNs (arn:aws:iam::...)."
  }
}

variable "admin_role_name" {
  description = "IAM Identity Center permission set name granted full management of the secret and exempt from the deny. Matches arn:aws:iam::<account>:role/aws-reserved/sso.amazonaws.com/AWSReservedSSO_<name>_*, with or without a region segment before the role name."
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

variable "policy_json" {
  description = "Rendered aws_iam_policy_document JSON merged into the secret policy, for grants the module does not model (service principals, rotation Lambdas). Null adds nothing."
  type        = string
  default     = null
}

variable "allowed_principal_arns" {
  description = "IAM principal ARNs (wildcards allowed) exempt from the deny-all statement but granted nothing by the module. Must cover every IAM principal granted access in policy_json. AWS service principals need no entry."
  type        = list(string)
  default     = []

  validation {
    condition     = alltrue([for arn in var.allowed_principal_arns : startswith(arn, "arn:aws:iam::")])
    error_message = "allowed_principal_arns must be IAM ARNs (arn:aws:iam::...)."
  }
}

variable "create_kms_key" {
  description = "Create a dedicated customer-managed KMS key for the secret, manageable only by the admin role and decryptable only by reader_principal_arns and allowed_principal_arns through Secrets Manager. False uses kms_key_arn."
  type        = bool
  default     = true
}

variable "kms_key_arn" {
  description = "Existing customer-managed KMS key ARN, used only when create_kms_key is false. Null then falls back to the AWS-managed aws/secretsmanager key, which cannot be read cross-account."
  type        = string
  default     = null

  validation {
    condition     = !(var.create_kms_key && var.kms_key_arn != null)
    error_message = "kms_key_arn must be null when create_kms_key is true."
  }
}

variable "kms_deletion_window_days" {
  description = "Days KMS waits before deleting the created key after it is destroyed. Only applies with create_kms_key."
  type        = number
  default     = 30

  validation {
    condition     = var.kms_deletion_window_days >= 7 && var.kms_deletion_window_days <= 30
    error_message = "kms_deletion_window_days must be between 7 and 30."
  }
}

variable "recovery_window_days" {
  description = "Days AWS retains the secret after deletion before purging it. 0 deletes immediately with no recovery."
  type        = number
  default     = 30

  validation {
    condition     = var.recovery_window_days == 0 || (var.recovery_window_days >= 7 && var.recovery_window_days <= 30)
    error_message = "recovery_window_days must be 0 or between 7 and 30."
  }
}

variable "placeholder_value" {
  description = "Value written to the first secret version so the secret is never versionless. Subsequent changes are ignored; the real value is set out-of-band."
  type        = string
  default     = "PLACEHOLDER"
}

variable "tags" {
  description = "Tags applied to the secret."
  type        = map(string)
  default     = {}
}

variable "name" {
  description = "Name of the table. Account-scoped, so no account ID suffix is added."
  type        = string

  validation {
    condition     = can(regex("^[a-zA-Z0-9_.-]{3,255}$", var.name))
    error_message = "name must be 3-255 characters of [a-zA-Z0-9_.-]."
  }
}

variable "hash_key" {
  description = "Partition key attribute name. Must be declared in attributes."
  type        = string
  default     = "pk"
}

variable "range_key" {
  description = "Sort key attribute name. Must be declared in attributes. Null creates a partition-key-only table."
  type        = string
  default     = "sk"
}

variable "attributes" {
  description = "Key attribute definitions. Type is S (string), N (number) or B (binary). Declare only attributes used as table or index keys."
  type = list(object({
    name = string
    type = string
  }))
  default = [
    { name = "pk", type = "S" },
    { name = "sk", type = "S" },
  ]

  validation {
    condition     = alltrue([for attribute in var.attributes : contains(["S", "N", "B"], attribute.type)])
    error_message = "attributes type must be one of S, N or B."
  }

  validation {
    condition     = length(distinct([for attribute in var.attributes : attribute.name])) == length(var.attributes)
    error_message = "attributes names must be unique."
  }

  validation {
    condition     = contains([for attribute in var.attributes : attribute.name], var.hash_key)
    error_message = "hash_key must be declared in attributes."
  }

  validation {
    condition     = var.range_key == null || contains([for attribute in var.attributes : attribute.name], coalesce(var.range_key, "-"))
    error_message = "range_key must be declared in attributes."
  }
}

variable "reader_writer_principal_arns" {
  description = "IAM principal ARNs (wildcards allowed) exempt from the data-plane deny and granted use of the key through DynamoDB. Table permissions still come from their identity policies."
  type        = list(string)
  default     = []

  validation {
    condition     = alltrue([for arn in var.reader_writer_principal_arns : startswith(arn, "arn:aws:iam::")])
    error_message = "reader_writer_principal_arns must be IAM ARNs (arn:aws:iam::...)."
  }
}

variable "stream_view_type" {
  description = "Stream view type: KEYS_ONLY, NEW_IMAGE, OLD_IMAGE or NEW_AND_OLD_IMAGES. Null disables the stream."
  type        = string
  default     = null

  validation {
    condition     = var.stream_view_type == null || contains(["KEYS_ONLY", "NEW_IMAGE", "OLD_IMAGE", "NEW_AND_OLD_IMAGES"], coalesce(var.stream_view_type, "-"))
    error_message = "stream_view_type must be KEYS_ONLY, NEW_IMAGE, OLD_IMAGE or NEW_AND_OLD_IMAGES."
  }
}

variable "stream_reader_principal_arns" {
  description = "IAM principal ARNs (wildcards allowed) exempt from the stream-read deny and granted Decrypt on the key through DynamoDB. Stream permissions still come from their identity policies."
  type        = list(string)
  default     = []

  validation {
    condition     = alltrue([for arn in var.stream_reader_principal_arns : startswith(arn, "arn:aws:iam::")])
    error_message = "stream_reader_principal_arns must be IAM ARNs (arn:aws:iam::...)."
  }
}

variable "admin_role_name" {
  description = "IAM Identity Center permission set name granted management of the table and key and exempt from every deny. Matches arn:aws:iam::<account>:role/aws-reserved/sso.amazonaws.com/AWSReservedSSO_<name>_*, with or without a region segment before the role name."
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

variable "point_in_time_recovery" {
  description = "Whether point-in-time recovery is enabled."
  type        = bool
  default     = true
}

variable "deletion_protection" {
  description = "Whether deletion protection is enabled. Must be disabled in a separate apply before the table can be destroyed."
  type        = bool
  default     = true
}

variable "ttl_attribute" {
  description = "Attribute holding the item expiry as epoch seconds. Null disables TTL."
  type        = string
  default     = null
}

variable "kms_deletion_window_days" {
  description = "Days KMS waits before deleting the key after it is destroyed."
  type        = number
  default     = 30

  validation {
    condition     = var.kms_deletion_window_days >= 7 && var.kms_deletion_window_days <= 30
    error_message = "kms_deletion_window_days must be between 7 and 30."
  }
}

variable "tags" {
  description = "Tags applied to the table and key."
  type        = map(string)
  default     = {}
}

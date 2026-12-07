variable "state_bucket" {
  description = "S3 bucket holding the terraform-core state. Null uses tf-backend-<account_id> of the configured provider."
  type        = string
  default     = null

  validation {
    condition     = var.state_bucket == null || can(regex("^[a-z0-9][a-z0-9.-]{1,61}[a-z0-9]$", var.state_bucket))
    error_message = "state_bucket must be a valid S3 bucket name (3-63 lowercase letters, digits, dots or hyphens) or null."
  }
}

variable "state_key" {
  description = "Object key of the terraform-core state"
  type        = string
  default     = "terraform.tfstate"

  validation {
    condition     = length(trimspace(var.state_key)) > 0
    error_message = "state_key must not be empty."
  }
}

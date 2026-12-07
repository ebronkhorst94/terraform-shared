variable "state_bucket" {
  description = "S3 bucket holding the terraform-core state. Null uses tf-backend-<account_id> of the configured provider."
  type        = string
  default     = null
}

variable "state_key" {
  description = "Object key of the terraform-core state"
  type        = string
  default     = "terraform.tfstate"
}

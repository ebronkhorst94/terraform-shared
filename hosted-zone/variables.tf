variable "name" {
  description = "Domain name of the public hosted zone, e.g. example.com"
  type        = string

  validation {
    condition     = can(regex("^([A-Za-z0-9]([A-Za-z0-9-]{0,61}[A-Za-z0-9])?\\.)+[A-Za-z0-9]([A-Za-z0-9-]{0,61}[A-Za-z0-9])?\\.?$", var.name))
    error_message = "Name must be a fully qualified domain name, e.g. example.com."
  }
}

variable "tags" {
  description = "Tags applied to the hosted zone"
  type        = map(string)
  default     = {}
}

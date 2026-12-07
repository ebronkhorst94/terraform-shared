variable "name" {
  description = "Name prefix for the site's resources; the bucket is named <name>-<account_id>"
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9-]{1,49}$", var.name))
    error_message = "Name must be 2-50 lowercase alphanumeric characters or hyphens."
  }
}

variable "domain_name" {
  description = "Canonical domain the site is served from, e.g. example.com"
  type        = string

  validation {
    condition     = can(regex("^(\\*\\.)?([A-Za-z0-9]([A-Za-z0-9-]{0,61}[A-Za-z0-9])?\\.)+[A-Za-z0-9]([A-Za-z0-9-]{0,61}[A-Za-z0-9])?$", var.domain_name))
    error_message = "Domain name must be a fully qualified domain name without a trailing dot, e.g. example.com."
  }
}

variable "alternative_domain_names" {
  description = "Extra domains that 301 redirect to domain_name, e.g. [\"www.example.com\"]"
  type        = list(string)
  default     = []

  validation {
    condition     = alltrue([for domain in var.alternative_domain_names : can(regex("^(\\*\\.)?([A-Za-z0-9]([A-Za-z0-9-]{0,61}[A-Za-z0-9])?\\.)+[A-Za-z0-9]([A-Za-z0-9-]{0,61}[A-Za-z0-9])?$", domain))])
    error_message = "Alternative domain names must be fully qualified domain names without a trailing dot, e.g. www.example.com."
  }
}

variable "zone_id" {
  description = "Route53 hosted zone ID that holds domain_name and alternative_domain_names"
  type        = string

  validation {
    condition     = can(regex("^(/hostedzone/)?[A-Z0-9]{1,32}$", var.zone_id))
    error_message = "Zone ID must be a Route53 hosted zone ID, e.g. Z0123456789ABCDEFGHIJ."
  }
}

variable "not_found_page" {
  description = "Object key served with a 404 for missing paths"
  type        = string
  default     = "/404.html"

  validation {
    condition     = startswith(var.not_found_page, "/")
    error_message = "Not found page must be a path beginning with /."
  }
}

variable "price_class" {
  description = "CloudFront price class"
  type        = string
  default     = "PriceClass_100"

  validation {
    condition     = contains(["PriceClass_All", "PriceClass_200", "PriceClass_100"], var.price_class)
    error_message = "Price class must be PriceClass_All, PriceClass_200 or PriceClass_100."
  }
}

variable "tags" {
  description = "Tags applied to all resources"
  type        = map(string)
  default     = {}
}

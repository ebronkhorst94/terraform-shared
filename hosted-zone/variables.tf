variable "name" {
  description = "Domain name of the public hosted zone, e.g. example.com"
  type        = string
}

variable "tags" {
  description = "Tags applied to the hosted zone"
  type        = map(string)
  default     = {}
}

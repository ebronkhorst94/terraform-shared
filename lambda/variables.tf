variable "name" {
  description = "Function name. Used as the resource name, suffixed with -<environment> when environment is set."
  type        = string

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{0,39}$", var.name))
    error_message = "name must start with a letter, be lowercase alphanumeric or hyphens, and be at most 40 characters."
  }
}

variable "environment" {
  description = "Deployment environment suffixed to resource names. Null leaves names unsuffixed, for accounts holding a single environment."
  type        = string
  default     = null
}

variable "description" {
  description = "Description of the function"
  type        = string
  default     = null
}

variable "filename" {
  description = "Path to the deployment package. A changed package publishes a new version and moves the alias to it."
  type        = string
}

variable "handler" {
  description = "Function entrypoint, e.g. package.module.handler"
  type        = string
}

variable "runtime" {
  description = "Lambda runtime identifier"
  type        = string
  default     = "python3.13"
}

variable "architecture" {
  description = "Instruction set architecture of the function"
  type        = string
  default     = "arm64"

  validation {
    condition     = contains(["arm64", "x86_64"], var.architecture)
    error_message = "architecture must be arm64 or x86_64."
  }
}

variable "memory_size" {
  description = "Memory in MiB; CPU scales with it"
  type        = number
  default     = 256
}

variable "timeout" {
  description = "Maximum run time in seconds"
  type        = number
  default     = 30

  validation {
    condition     = var.timeout >= 1 && var.timeout <= 900
    error_message = "timeout must be between 1 and 900 seconds."
  }
}

variable "reserved_concurrent_executions" {
  description = "Concurrency reserved for the function. -1 leaves it unreserved."
  type        = number
  default     = -1
}

variable "environment_variables" {
  description = "Non-sensitive environment variables for the function. Pass secret identifiers, never secret values."
  type        = map(string)
  default     = {}
}

variable "policy_json" {
  description = "Rendered aws_iam_policy_document JSON for the function's AWS access, including any secrets it reads. Null creates the role with logging permissions only."
  type        = string
  default     = null
}

variable "vpc_config" {
  description = "Subnets and security groups to attach the function to. Null runs it outside a VPC with AWS-managed outbound internet. Attached functions get no public IP and need a NAT or VPC endpoints for egress."
  type = object({
    subnet_ids         = list(string)
    security_group_ids = list(string)
  })
  default = null
}

variable "alias_name" {
  description = "Name of the alias callers invoke, kept on the latest published version"
  type        = string
  default     = "live"
}

variable "log_level" {
  description = "Application log level emitted in the JSON log format"
  type        = string
  default     = "INFO"

  validation {
    condition     = contains(["TRACE", "DEBUG", "INFO", "WARN", "ERROR", "FATAL"], var.log_level)
    error_message = "log_level must be one of TRACE, DEBUG, INFO, WARN, ERROR, FATAL."
  }
}

variable "log_retention_days" {
  description = "Retention in days for the function log group"
  type        = number
  default     = 30
}

variable "tags" {
  description = "Tags applied to all resources"
  type        = map(string)
  default     = {}
}

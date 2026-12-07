variable "name" {
  description = "Service name. Used for the container name, Service Connect DNS name and as the resource name prefix (<name>-<environment>)."
  type        = string

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{0,31}$", var.name))
    error_message = "name must start with a letter, be lowercase alphanumeric or hyphens, and be at most 32 characters."
  }
}

variable "environment" {
  description = "Deployment environment, suffixed to resource names"
  type        = string
}

variable "cluster_arn" {
  description = "ARN of the ECS cluster"
  type        = string
}

variable "vpc_id" {
  description = "ID of the VPC the service security group is created in"
  type        = string
}

variable "subnet_ids" {
  description = "Private subnet IDs the tasks run in. Tasks never receive public IPs."
  type        = list(string)
}

variable "baseline_security_group_id" {
  description = "Baseline security group attached to every task (HTTPS to VPC endpoints and S3)"
  type        = string
}

variable "internet_egress_security_group_id" {
  description = "Shared internet egress security group. Set only for services calling third parties; null keeps the service off the internet."
  type        = string
  default     = null
}

variable "connections" {
  description = "Outbound connections keyed by target name. The module creates egress on the service security group and ingress on the target security group for the port."
  type = map(object({
    security_group_id = string
    port              = number
  }))
  default = {}
}

variable "load_balancer" {
  description = "Target group to register the container with, and the ALB security group allowed to reach the container port. Null for internal-only services."
  type = object({
    target_group_arn  = string
    security_group_id = string
  })
  default = null

  validation {
    condition     = var.load_balancer == null || try(can(regex("^arn:aws[a-z-]*:elasticloadbalancing:[a-z0-9-]+:[0-9]{12}:targetgroup/", var.load_balancer.target_group_arn)), false)
    error_message = "load_balancer.target_group_arn must be an ELB target group ARN."
  }
}

variable "image" {
  description = "Full container image reference including tag or digest. Changing this rolls the service."
  type        = string
}

variable "container_port" {
  description = "Port the container listens on"
  type        = number
  default     = 8080
}

variable "cpu" {
  description = "Task CPU units (256, 512, 1024, 2048, 4096, 8192, 16384)"
  type        = number
  default     = 512
}

variable "memory" {
  description = "Task memory in MiB. Must be a valid Fargate combination for the chosen CPU."
  type        = number
  default     = 1024
}

variable "cpu_architecture" {
  description = "CPU architecture for the task"
  type        = string
  default     = "X86_64"

  validation {
    condition     = contains(["X86_64", "ARM64"], var.cpu_architecture)
    error_message = "cpu_architecture must be X86_64 or ARM64."
  }
}

variable "desired_count" {
  description = "Number of tasks to run"
  type        = number
  default     = 1
}

variable "fargate_spot_weight" {
  description = "Weight of FARGATE_SPOT relative to FARGATE (weight 1). 0 keeps every task on on-demand capacity."
  type        = number
  default     = 0
}

variable "environment_variables" {
  description = "Non-sensitive environment variables for the container"
  type        = map(string)
  default     = {}
}

variable "secrets" {
  description = "Secrets Manager values injected as environment variables at task start, keyed by variable name. Values are secret ARNs, optionally suffixed with :<json-key>:: to select one key. The execution role is granted GetSecretValue on each secret."
  type        = map(string)
  default     = {}

  validation {
    condition     = alltrue([for v in values(var.secrets) : can(regex("^arn:aws[a-z-]*:secretsmanager:[a-z0-9-]+:[0-9]{12}:secret:", v))])
    error_message = "secrets values must be Secrets Manager secret ARNs."
  }
}

variable "task_policy_json" {
  description = "Rendered aws_iam_policy_document JSON for the application's AWS access, including any secrets it reads at runtime. Null creates the task role without permissions."
  type        = string
  default     = null
}

variable "health_check" {
  description = "Container health check. command is the full form, e.g. [\"CMD-SHELL\", \"curl -f http://localhost:8080/actuator/health || exit 1\"]."
  type = object({
    command      = list(string)
    interval     = optional(number, 30)
    timeout      = optional(number, 5)
    retries      = optional(number, 3)
    start_period = optional(number, 60)
  })
  default = null
}

variable "health_check_grace_period_seconds" {
  description = "Seconds to ignore load balancer health checks after a task starts. Only applies with load_balancer."
  type        = number
  default     = 60
}

variable "readonly_root_filesystem" {
  description = "Mount the container root filesystem read-only. Set false for applications that write to local disk (e.g. /tmp)."
  type        = bool
  default     = true
}

variable "service_connect_register" {
  description = "Publish the service in the cluster's Service Connect namespace as <name>. False makes it client-only: it can call other services but cannot be called."
  type        = bool
  default     = true
}

variable "enable_execute_command" {
  description = "Allow ECS Exec sessions. Requires an ssmmessages VPC endpoint or internet egress."
  type        = bool
  default     = false
}

variable "log_retention_days" {
  description = "Retention in days for the service log group"
  type        = number
  default     = 30
}

variable "tags" {
  description = "Tags applied to all resources"
  type        = map(string)
  default     = {}
}

variable "ecr_registry_account_id" {
  description = "Account holding the ECR repositories. Null uses this account."
  type        = string
  default     = null

  validation {
    condition     = var.ecr_registry_account_id == null || can(regex("^[0-9]{12}$", var.ecr_registry_account_id))
    error_message = "ecr_registry_account_id must be a 12-digit AWS account ID or null."
  }
}

variable "observability" {
  description = "ADOT collector sidecar: scrapes the application's Prometheus endpoint to AMP and receives OTLP spans for X-Ray. Null runs the task without a sidecar."
  type = object({
    collector_image      = string
    amp_workspace_arn    = string
    amp_remote_write_url = string
    management_port      = optional(number, null)
    scrape_interval      = optional(string, "30s")
    sample_ratio         = optional(number, 1)
    cpu                  = optional(number, 64)
    memory               = optional(number, 256)
  })
  default = null

  validation {
    condition     = var.observability == null || try(var.observability.sample_ratio >= 0 && var.observability.sample_ratio <= 1, false)
    error_message = "observability.sample_ratio must be between 0 and 1."
  }

  validation {
    condition     = var.observability == null || try(can(regex("@sha256:", var.observability.collector_image)), false)
    error_message = "observability.collector_image must be pinned to an image digest."
  }

  validation {
    condition     = var.observability == null || try(can(regex("^arn:aws[a-z-]*:aps:[a-z0-9-]+:[0-9]{12}:workspace/", var.observability.amp_workspace_arn)), false)
    error_message = "observability.amp_workspace_arn must be an Amazon Managed Service for Prometheus workspace ARN."
  }
}

variable "autoscaling_managed_desired_count" {
  description = "True when an autoscaling target owns the task count: desired_count is only the initial value and later changes to it are ignored"
  type        = bool
  default     = false
}

variable "stop_timeout" {
  description = "Seconds ECS waits after SIGTERM before SIGKILL on the main container. Null keeps the ECS default (30s). Fargate max is 120."
  type        = number
  default     = null

  validation {
    condition     = var.stop_timeout == null || (var.stop_timeout >= 2 && var.stop_timeout <= 120)
    error_message = "stop_timeout must be between 2 and 120 seconds."
  }
}

variable "ephemeral_storage_gib" {
  description = "Task ephemeral storage in GiB. Null keeps the Fargate default (20 GiB)."
  type        = number
  default     = null

  validation {
    condition     = var.ephemeral_storage_gib == null || (var.ephemeral_storage_gib >= 21 && var.ephemeral_storage_gib <= 200)
    error_message = "ephemeral_storage_gib must be between 21 and 200."
  }
}

variable "aws_region" {
  type = string
}

variable "vpc_id" {
  description = "ID of the VPC"
  type        = string
}

variable "account_id" {
  description = "AWS account id."
  type        = string
}

variable "vpc_cidr_block" {
  description = "CIDR block of the vpc"
  type        = string
}

variable "allowed_source_ip_cidr_blocks" {
  description = "List of CIDR blocks to allow access to the service"
  type        = list(string)
}

variable "listener_rule_base_priority" {
  description = "Base priority for ALB listener rules. Additional rules get base_priority + chunk_index."
  type        = number
  default     = 613
}

variable "private_alb_listener_arn" {
  type = string
}

variable "deployment_env" {
  type        = string
  description = "The deployment environment, values: 'staging', 'production'"
}

variable "root_path" {
  description = "Base path for the API"
  type        = string
}

variable "cors_origins" {
  description = "CORS origins"
  type        = list(string)
}

variable "keycloak_url" {
  description = "Keycloak URL"
  type        = string
}

variable "api_image_url" {
  description = "Image for the API"
  type        = string
}

variable "orchestrator_image_url" {
  description = "Image for the orchestrator"
  type        = string
}

variable "default_executor_image_url" {
  description = "Image for the default executor"
  type        = string
}

variable "python_3_12_openmpi5_neuron9_neurodamus_executor_image_url" {
  description = "Image for the python_3_12_openmpi5_neuron9_neurodamus executor"
}

variable "python_3_12_compiler_cuda_12_8_image_url" {
  description = "Image for the GPU EC2 executor"
  type        = string
}

variable "db_name" {
  description = "Name of the database"
  type        = string
}

variable "db_username" {
  description = "Admin username for the database"
  type        = string
}

variable "db_instance_class" {
  description = "The instance class to use for the RDS instance."
  type        = string
}

variable "db_allocated_storage" {
  description = "The amount of storage to allocate for the RDS instance (in gigabytes)."
  type        = number
}


variable "secrets_arn" {
  # Need the following secrets:
  # DB_PASS
  # AZURE_CLIENT_SECRET
  # AZURE_CLIENT_ID
  # AZURE_TENANT_ID
  # AZ_SUBSCRIPTION_ID
  # AZ_BATCH_ACCOUNT_NAME
  # AZ_BATCH_POOL_NAME
  # AZ_UPLOAD_BLOB_SAS_URL
  # GITHUB_DEPLOY_KEY_B64__inait

  type = string
}

variable "obi_backup_plan" {
  description = "Name of the OBI backup plan"
  type        = string
}


variable "cluster_task_maximum_runtime" {
  type = string
}

variable "simulation_launch_command" {
  description = "Base command used to launch the simulations."
  type        = string
}

variable "emodel_optimisation_launch_command" {
  description = "Base command used to launch the emodel optimisation."
  type        = string
}

variable "entitycore_url" {
  description = "URL of entitycore"
  type        = string
}

variable "auth_manager_url" {
  description = "URL of the auth-manager service"
  type        = string
}

variable "launch_system_api_url" {
  description = "URL of the launch system API"
  type        = string
}

variable "ec_node_type" {
  description = "Type of node for ElastiCache."
}

variable "tags" {
  description = "Tags of the resources."
  type        = map(string)
  default     = { SBO_Billing = "launch_system" }
}

variable "api_task_size" {
  type = object({
    cpu    = any
    memory = any
  })
  description = "CPU and memory limit for the API task (number or string format)"
}

variable "orchestrator_task_size" {
  type = object({
    cpu    = any
    memory = any
  })
  description = "CPU and memory limit for the orchestrator task (number or string format)"
}

variable "executor_task_size" {
  type = object({
    cpu    = any
    memory = any
  })
  description = "CPU and memory limit for the executor tasks (number or string format)"
}

variable "executor_cpu_scale_in_after" {
  description = <<-EOT
    Seconds an EMPTY Managed Instances host is kept before scale-in (cold-start vs idle-cost).
    Running tasks are unaffected; ECS exempts instances with standalone RunTask work.
  EOT
  type        = number
  # 1 hour: keep interactive MI warm between bursts; AWS max for this attribute is 3600.
  default = 3600

  validation {
    condition     = var.executor_cpu_scale_in_after >= 60 && var.executor_cpu_scale_in_after <= 3600
    error_message = "executor_cpu_scale_in_after must be between 60 and 3600 seconds."
  }
}

variable "orchestrator_num_workers" {
  description = "Number of workers processing the queues in the orchestrator task."
  type        = number
}

variable "queues" {
  description = "List of Redis queues."
  type        = list(string)
}


variable "public_launch_data_efs_id" {
  description = "The ID for the EFS on which the public data lives"
  type        = string
}

variable "internal_public_data_access_point_id" {
  description = "The ID for the access point with internal public data"
  type        = string
}

variable "open_public_data_access_point_id" {
  description = "The ID for the access point with open public data"
  type        = string
}

variable "internal_public_data_efs_path" {
  description = "EFS subpath for internal public data (host-mounted, not via access point)."
  type        = string
}

variable "open_public_data_efs_path" {
  description = "EFS subpath for open public data."
  type        = string
}

variable "amazon_linux_ecs_ami_id" {
  description = "ECS-optimized AL2023 AMI for CPU executor instances (same source as obi_one_v2 / cells)."
  type        = string
}

variable "executor_cpu_max_size" {
  description = "Maximum executor instances in the Auto Scaling group."
  type        = number
  default     = 20

  validation {
    condition     = var.executor_cpu_max_size >= 1 && var.executor_cpu_max_size <= 200
    error_message = "executor_cpu_max_size must be between 1 and 200."
  }
}

variable "executor_cpu_target_capacity" {
  description = "ECS managed scaling target percent (below 100 keeps spare capacity for warm starts)."
  type        = number
  default     = 80

  validation {
    condition     = var.executor_cpu_target_capacity > 0 && var.executor_cpu_target_capacity <= 100
    error_message = "executor_cpu_target_capacity must be in (0, 100]."
  }
}

variable "executor_cpu_instance_warmup" {
  description = "Seconds before a new instance counts as available (cover boot + mounts + pull)."
  type        = number
  default     = 300
}

variable "executor_cpu_max_scaling_step" {
  description = "Largest number of instances ECS managed scaling may add or remove at once."
  type        = number
  default     = 10
}

variable "executor_cpu_volume_size_gib" {
  description = "Root volume size (GiB) for OS, image cache, and local task cache."
  type        = number
  default     = 200
}

variable "executor_cpu_reserved_memory_mib" {
  description = "Memory reserved for the agent and host daemons."
  type        = number
  default     = 1024
}

variable "private_data_s3_bucket_name" {
  description = "S3 bucket name containing private project data"
  type        = string
}

variable "private_data_s3_prefix" {
  description = "S3 key prefix under which private project data lives"
  type        = string
}

variable "internet_access_route_id" {
  description = "Route table ID for internet access via NAT"
  type        = string
}

variable "local_store_prefix" {
  description = "Base location where public data is mounted."
  type        = string
}

variable "codeartifact_config" {
  description = "Configuration for AWS CodeArtifact Python repository access"
  type = object({
    domain       = string
    domain_owner = string
    repository   = string
    region       = string
  })

  validation {
    condition = (
      length(var.codeartifact_config.domain) > 0 &&
      length(var.codeartifact_config.domain_owner) > 0 &&
      length(var.codeartifact_config.repository) > 0 &&
      length(var.codeartifact_config.region) > 0
    )
    error_message = "All CodeArtifact configuration fields must be non-empty strings."
  }
}

variable "pcs_ami" {
  description = "AMI to use when launching PCS worker nodes"
  type        = string
}

variable "pcs_slurm_version" {
  description = "Slurm major version of the PCS cluster controller, e.g. 26.05"
  type        = string
}

variable "pcs_nat_gateway_id" {
  description = "NAT Gateway ID for PCS to connect to the internet, instead of public IPs"
  type        = string
  sensitive   = false
}

variable "pcs_cidr_block" {
  description = "CIDR of the PCS network where the workers are launched"
  type        = string
  sensitive   = false
}

variable "pcs_fsx_scratch_s3_bucket_name" {
  description = "Name of the S3 bucket for scratch FSX"
  type        = string
  sensitive   = false
}

variable "pcs_large_alternate_node_types" {
  description = "Names of the node types to be used as alternate or `fallbacks` if the `large` PCS fails, ordered from best to worse"
  type        = list(string)
  default     = []
}

variable "launch_system_capability_secrets_arn" {
  description = "ARN of the secrets stored for `capabilities`"
  type        = string
}

variable "pcs_large_nodes_max_instance_count" {
  description = "Maximum number of cluster nodes for large instances"
  type        = number
}

variable "pcs_large_instance_type" {
  description = "EC2 instance type for the large PCS compute node group"
  type        = string
}

variable "pcs_large_enable_efa" {
  description = "Whether to use the EFA-enabled launch template for the large PCS node group"
  type        = bool
}

variable "azure_compute_cell_enabled" {
  type        = bool
  default     = true
  description = "Whether to offer the Azure compute cell (cell_b) in the compute cell definitions (INFRA #646)"
}

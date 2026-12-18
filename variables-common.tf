data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

variable "terraform_remote_state_bucket_name" {
  type        = string
  description = "Bucket name storing the deployment-common tfstate"
  sensitive   = false
}

variable "cell_svc_bucket_name" {
  type      = string
  sensitive = false
}

variable "cell_svc_docker_image_url" {
  type      = string
  sensitive = false
}

variable "nexus_obp_bucket_name" {
  type      = string
  sensitive = false
}

variable "nexus_ship_bucket_name" {
  type      = string
  sensitive = false
}

variable "nexus_openscience_bucket_name" {
  type      = string
  sensitive = false
}

### Core Web App ###

variable "core_web_app_stripe_publishable_key" {
  type        = string
  description = "Stripe publishable key for the core-web-app"
}

variable "neuroagent_typescript_docker_image_url" {
  type        = string
  description = "ECR image URL for the TypeScript neuroagent stack (module ml_typescript). Override in staging, production, and sandbox-hpc tfvars."
  default     = null
  sensitive   = false
}

variable "ml_neuroagent_typescript_bucket_name" {
  type        = string
  description = "S3 bucket name for the TypeScript neuroagent stack. Override in staging, production, and sandbox-hpc tfvars."
  default     = "ml-neuroagent-typescript-unspecified-env"
  sensitive   = false
}

variable "ml_typescript_instance_key" {
  type        = string
  description = "instance_key passed to module ml_typescript (short suffix, e.g. ts)."
  default     = "ts"
}

variable "ml_typescript_subnet_a_cidr" {
  type        = string
  description = <<-EOT
    First private subnet CIDR for module ml_typescript. Must not overlap module.ml subnets or other subnets in the same VPC.
    The same values are often used across staging/production/sandbox-hpc tfvars because each deployment uses a separate VPC (or account); only in-VPC uniqueness matters.
  EOT
  default     = "10.0.5.0/24"
}

variable "ml_typescript_subnet_b_cidr" {
  type        = string
  description = <<-EOT
    Second private subnet CIDR for module ml_typescript. Must not overlap module.ml subnets or other subnets in the same VPC.
    The same values are often used across staging/production/sandbox-hpc tfvars because each deployment uses a separate VPC (or account); only in-VPC uniqueness matters.
  EOT
  default     = "10.0.7.0/24"
}

variable "ml_typescript_alb_listener_rule_priority" {
  type        = number
  description = "ALB listener rule priority for ml_typescript neuroagent (unique on the listener)."
  default     = 576
}

variable "ml_typescript_agent_path_pattern" {
  type        = list(string)
  description = "Path pattern(s) for the ml_typescript private ALB listener rule."
  default     = ["/api/agent-ts/*"]
}

### Small Scale Simulator ###

variable "small_scale_simulator_api_docker_image_url" {
  type        = string
  description = "Docker image URL for the small scale simulator API"
}

variable "small_scale_simulator_worker_docker_image_url" {
  type        = string
  description = "Docker image URL for the small scale simulator worker"
}

variable "small_scale_simulator_api_task_size" {
  type = object({
    cpu    = any
    memory = any
  })

  description = "CPU and memory limit for the API ECS task (number or string format)"
}

variable "small_scale_simulator_daemon_workers" {
  type = map(object({
    task_size = object({
      cpu    = any
      memory = any
    })
    num_workers_per_task = number
    queues               = list(string)
    num_worker_tasks     = optional(number, 1)
    autoscaler = optional(object({
      enabled              = optional(bool, false)
      max_num_worker_tasks = optional(number, 10)
    }), {})
    capacity_provider_strategy = list(object({
      capacity_provider = string # Valid values: FARGATE, FARGATE_SPOT
      weight            = number
    }))
  }))

  description = "Map of daemon worker configurations for small scale simulator. Each key represents a worker service name with optional auto-scaling configuration."
}

variable "small_scale_simulator_batch_workers" {
  type = map(object({
    task_size = object({
      cpu    = any
      memory = any
    })
    num_workers_per_task = number
    queues               = list(string)
    max_worker_tasks     = number
    capacity_provider    = string           # Valid values: FARGATE, FARGATE_SPOT
    ephemeral_storage    = optional(number) # GiB, 21 to 200. Fargate's 20 GiB when not set
    max_idle_time        = optional(number) # Seconds a single worker waits for a job before it exits
  }))

  description = "Map of batch worker configurations. Each key represents an on-demand worker auto-provisioned based on CloudWatch job queue length metrics."
  default     = {}
}

### Grading Service ###

variable "grading_service_docker_image_url" {
  type        = string
  description = "Docker image URL for the grading service API"
}

### Virtual Lab Manager service ###

variable "virtual_lab_manager_base_path" {
  default     = "/api/virtual-lab-manager"
  type        = string
  description = "The base path for the virtual lab manager"
  sensitive   = false
}

variable "virtual_lab_manager_log_group_name" {
  default     = "virtual_lab_manager"
  type        = string
  description = "The log name within cloudwatch for the virtual lab manager"
  sensitive   = false
}

variable "virtual_lab_manager_docker_image_url" {
  type        = string
  description = "Docker image for the virtual lab manager"
  sensitive   = false
}

variable "virtual_lab_manager_task_size" {
  type = object({
    cpu    = any
    memory = any
  })

  description = "CPU and memory limit for ECS task (number or string format) for virtual lab manager"
}

variable "multiple_vlabs_allowed_user_id" {
  type        = string
  description = "User ID allowed to create multiple virtual labs"
  sensitive   = false
}

### Accounting service ###

variable "accounting_svc_docker_image_url" {
  type        = string
  description = "Docker image for the accounting service"
}

variable "accounting_svc_base_path" {
  default     = "/api/accounting"
  type        = string
  description = "The base path for the accounting service"
}

variable "coreservices_public_key" {
  type        = string
  description = "Public SSH key for the coreservices team"
  sensitive   = true
}

### Notebook service ###

variable "notebook_service_docker_image_url" {
  type        = string
  description = "Docker image for the notebook service"
}

variable "research_agent_docker_image_url" {
  type        = string
  description = "Docker image for the research agent AgentCore Runtime. Unused (and harmless) when research_agent_enabled is false."
  default     = ""
}

variable "research_agent_enabled" {
  type        = bool
  description = "Whether the research agent is live in this environment at all - gates both provisioning the research_agent Terraform module (Runtime, IAM, Memory, subnets) and neuroagent-ts's own MCP tools/endpoints for it. Set explicitly per environment (prod-ai#142) - false in production until Bedrock model access/Marketplace subscription is sorted there."
}

variable "notebook_service_aws_accounting_enabled" {
  type        = bool
  description = "Should accounting be enabled in the notebook service in aws?"
}

variable "notebook_service_azure_accounting_enabled" {
  type        = bool
  description = "Should accounting be enabled in the notebook service in azure?"
}

variable "notebook_service_azure_storage_account" {
  type        = string
  description = "Azure storage account for the notebook service homedirs for jupyter"
}

### Keycloak ###

variable "keycloak_db_instance_class" {
  type        = string
  description = "RDS instance class for the Keycloak database"
}

variable "keycloak_container_image_url" {
  type        = string
  description = "Docker image URL for the Keycloak container"
}

variable "keycloak_features" {
  type        = string
  description = "Comma-separated Keycloak features to enable (KC_FEATURES). Empty leaves KC_FEATURES unset."
  default     = ""
}

variable "keycloak_task_size" {
  type = object({
    cpu    = number
    memory = number
  })

  description = "CPU and memory limit for Keycloak's ECS task (number or string format)"
}

variable "jupyterhub_ec2_type" {
  type        = string
  description = "JupyterHub service Amazon EC2 Instance type"
  default     = "t3.small"
}

### HPC ###
variable "hpc_resource_provisioner_data_bucket" {
  type        = string
  description = "S3 bucket in which OBI data lives. Includes s3:// prefix and sub-path, if any"
}

variable "hpc_resource_provisioner_containers_bucket" {
  type        = string
  description = "S3 bucket in which containers can be found. Includes s3:// prefix and sub-path, if any"
}

variable "hpc_resource_provisioner_scratch_bucket" {
  type        = string
  description = "S3 bucket in which scratch space lives. Includes s3:// prefix and sub-path, if any"
}

variable "hpc_resource_provisioner_scratch_bucket_arn" {
  type        = string
  description = "ARN for the hpc_resource_provisioner_scratch_bucket"
}

variable "infrastructureassets_bucket" {
  type        = string
  description = "S3 bucket in which infrastructure assets are stored"
}

variable "pcluster_ami_id" {
  type = string
}

variable "hpc_av_zone_suffixes" {
  type = list(string)
}

### entitycore ###
variable "entitycore_svc_task_size" {
  type = object({
    cpu    = any
    memory = any
  })
  description = "CPU and memory limit for ECS task (number or string format) for entitycore"
}
variable "entitycore_db_instance_class" {
  type        = string
  description = "RDS instance class for the Entitycore database"
  default     = "db.t4g.medium"
}
variable "entitycore_svc_aws_s3_internal_bucket" {
  type        = string
  description = "S3 bucket name in which entitycore data lives."
}

variable "entitycore_svc_aws_s3_internal_region" {
  type        = string
  description = "S3 region name in which entitycore data lives."
}

variable "entitycore_svc_aws_s3_open_bucket" {
  type        = string
  description = "S3 bucket name in which open data lives."
}

variable "entitycore_svc_aws_s3_open_region" {
  type        = string
  description = "S3 region name in which open data lives."
}

variable "entitycore_svc_s3_bucket_allowed_origins" {
  type        = list(string)
  description = "Allowed origins for the entitycore service"
}

variable "entitycore_svc_image_url" {
  type        = string
  description = "Image URL for entitycore service."
}


### logbook ###
variable "logbook_enabled" {
  type        = bool
  description = "Turns the logbook server on; needs the common secret logbook_service_secrets_arn first."
  default     = false
}

variable "logbook_svc_image_url" {
  type        = string
  description = "Image URL for the logbook server (linux/arm64)."
  default     = ""
}

variable "logbook_router_image_url" {
  type        = string
  description = "Image URL for the logbook page router; must match the logbook_svc_image_url version."
  default     = ""
}

variable "logbook_svc_task_size" {
  type = object({
    cpu    = any
    memory = any
  })
  description = "CPU and memory limit for ECS task (number or string format) for the logbook server"
  # 1 vCPU for the event loop and one Yjs worker; 2 GB for the worst page, queued merges and open pages.
  default = {
    cpu    = 1024
    memory = 2048
  }
}

variable "logbook_svc_desired_count" {
  type        = number
  description = "Fewest logbook server tasks, the autoscaling floor."
  default     = 1
}

variable "logbook_svc_max_count" {
  type        = number
  description = "Most logbook server tasks autoscaling may run, at most 8."
  default     = 1
}

variable "logbook_svc_scale_out_busy_pct" {
  type        = number
  description = "Average busy share (loop.busy.pct, 0 to 100) that adds a logbook server task after 30 s."
  default     = 60 # a starting guess: set the real one from a load test on one task
}

variable "logbook_svc_scale_in_busy_pct" {
  type        = number
  description = "Average busy share that removes a logbook server task after 15 minutes; under half the scale-out level."
  default     = 25
}

variable "logbook_svc_hand_off_busy_pct" {
  type        = number
  description = "Server env COLLABORATION_HAND_OFF_BUSY_PCT: one task's busy share at which it moves pages to other tasks (0 never)."
  default     = 85 # above the scale-out level, so adding a task comes first
}

variable "logbook_svc_shed_loop_delay_ms" {
  type        = number
  description = "Server env COLLABORATION_SHED_LOOP_DELAY_MS: event loop delay (ms) at which a task turns new work away (0 never)."
  default     = 200
}

variable "logbook_db_connections_high_threshold" {
  type        = number
  description = "Logbook database connection alarm level, about 80 % of the class's max_connections; change it with the class."
  default     = 60
}

variable "logbook_db_instance_class" {
  type        = string
  description = "RDS instance class for the logbook database"
  default     = "db.t4g.micro"
}

variable "logbook_redis_node_type" {
  type        = string
  description = "ElastiCache node type for the logbook Redis (relay and caches, no stored data)"
  default     = "cache.t4g.micro"
}

variable "thumbnail_generation_api_docker_image_url" {
  type        = string
  description = "Docker image for the thumbnail generation api (staging and production only)"
  default     = null
  sensitive   = false
}

variable "obi_one_v2_base_image_url" {
  type        = string
  description = "Docker image repository URL for obi-one (without tag)."
}

variable "obi_one_v2_tag" {
  type        = string
  description = "Docker image tag for obi-one. Also used as the second half of the neurodamus executor tag."
}

variable "obi_one_v2_ec2_instance_type" {
  type        = string
  description = "EC2 instance type to run obi-one ECS tasks."
}

variable "obi_one_v2_ec2_root_volume_size" {
  type        = number
  nullable    = true
  description = <<-EOT
    Size in GiB of the root volume of the EC2 instances running obi-one ECS tasks, or null to
    leave the ECS-optimized AMI default (30 GiB).

    Setting it also gives the task a writable scratch directory on that volume, used as its
    TMPDIR, which is what bounds the largest circuit obi-one can stage from a private project.
    No default, so every environment sets it explicitly; null keeps the launch template and
    task definition unchanged.
  EOT
}

variable "obi_one_v2_ecs_task_size" {
  type = object({
    cpu    = any
    memory = any
    tmpfs  = any # tmpfs size in MiB
  })
  description = "CPU and memory limit for obi-one ECS task (number or string format)"
}

variable "notebook_service_aws_k8s_thread_enabled" {
  type        = string
  description = "Enable kubernetes background thread to check how long notebooks run in aws"
}

variable "notebook_service_azure_k8s_thread_enabled" {
  type        = string
  description = "Enable kubernetes background thread to check how long notebooks run in azure"
}

variable "notebook_service_bucket_name" {
  type = string
}

variable "auth_manager_svc_image_url" {
  type        = string
  description = "Image URL for auth manager service."
}


variable "keycloak_client_uuid" {
  type        = string
  description = "UUID of the Keycloak client"
}

variable "keycloak_client_id" {
  type        = string
  description = "ID of the Keycloak client"
}


### launch-system ###

variable "launch_system_base_image_url" {
  type        = string
  description = "Docker image repository base URL for launch-system (without image name or tag)."
}

variable "launch_system_tag" {
  type        = string
  description = "Image tag for launch-system services. Neurodamus uses this plus obi_one_v2_tag."
}

variable "launch_system_api_task_size" {
  type = object({
    cpu    = any
    memory = any
  })
  description = "CPU and memory limit for launch-system API task (number or string format)"
}

variable "launch_system_orchestrator_task_size" {
  type = object({
    cpu    = any
    memory = any
  })
  description = "CPU and memory limit for launch-system orchestrator task (number or string format)"
}

variable "launch_system_executor_task_size" {
  type = object({
    cpu    = any
    memory = any
  })
  description = "CPU and memory limit for launch-system executor tasks (number or string format)"
}

variable "launch_system_orchestrator_num_workers" {
  description = "Number of workers processing the queues in the orchestrator task."
  type        = number
}

variable "launch_system_private_data_s3_bucket_name" {
  type        = string
  description = "Override for the S3 bucket used for launch-system private data."
  default     = null
}

variable "opendata_paths_list" {
  type        = string
  description = "File in which the paths to sync on opendata are listed, one per line. Should exist in modules/public_data_efs"
}

variable "keycloak_sbo_realm_url" {
  type        = string
  description = "Keycloak realm URL for SBO, for example https://staging.cell-a.openbraininstitute.org/auth/realms/SBO"
  sensitive   = false
}

variable "keycloak_url_with_auth" {
  type        = string
  description = "Keycloak URL with auth and slash, for example for example https://staging.cell-a.openbraininstitute.org/auth/"
  sensitive   = false
}

variable "azure_blobstore_opendata_container_url" {
  type        = string
  description = "The URL to the container that will hold opendata"
}

variable "azure_blobstore_internal_public_data_container_url" {
  type        = string
  description = "The URL to the container that will hold internal public data"
}

variable "azure_blobstore_opendata_sas_token" {
  type        = string
  sensitive   = true
  description = "SAS token with write access to the opendata blobstore container"
}

variable "azure_blobstore_internal_public_data_sas_token" {
  type        = string
  sensitive   = true
  description = "SAS token with write access to the internal public data blobstore container"
}

variable "azure_datasync_agent_activation_key_uswest2" {
  type        = string
  sensitive   = true
  description = "Activation key for the AWS DataSync agent deployed on Azure for the uswest2 AWS region. Short-lived, must be set right before deploy."
}

variable "azure_datasync_agent_activation_key_useast1" {
  type        = string
  sensitive   = true
  description = "Activation key for the AWS DataSync agent deployed on Azure for the useast1 AWS region. Short-lived, must be set right before deploy."
}

variable "azure_nfs_server_hostname" {
  type        = string
  description = "Hostname for the NFS share for opendata and internal_public_data"
}

variable "azure_nfs_opendata_path" {
  type        = string
  description = "NFS export path for opendata on azure"
}

variable "azure_nfs_internal_public_data_path" {
  type        = string
  description = "NFS export path for internal_public_data on azure"
}

variable "resource_provisioner_container_hash" {
  type = string
}

variable "resource_provisioner_container_uri" {
  type = string
}

variable "pcs_ami" {
  type = string
}

variable "pcs_slurm_version" {
  description = "Slurm major version of the PCS cluster controller; pcs_ami must contain a compatible Slurm (see launch_system/pcs.tf)"
  type        = string
}

variable "pcs_large_instance_type" {
  description = "EC2 instance type for the large PCS compute node group"
  type        = string
}

variable "pcs_large_enable_efa" {
  description = "Whether to use the EFA-enabled launch template for the large PCS node group"
  type        = bool
}

variable "pcs_large_nodes_max_instance_count" {
  description = "Max nodes in the large PCS node group; keep max * vCPUs of pcs_large_instance_type within the account EC2 On-Demand HPC vCPU quota (L-F7808C92), else PCS scale-ups fail with VcpuLimitExceeded. PCS cluster size SMALL caps all node groups at 32 instances in total"
  type        = number
}
variable "datasync_target_account" {
  type        = string
  default     = ""
  description = "Account to which datasync should sync entitycore data"
}

variable "destination_entitycore_internal_bucket" {
  type        = string
  default     = ""
  description = "Destination bucket in {var.datasync_target_account} to which entitycore data needs to be synced"
}

variable "source_datasync_role" {
  description = "IAM role to allow datasync to write to the S3 bucket. Should exist in the source account data comes from"
  type        = string
  default     = ""
}

variable "create_nas_backup_user" {
  type        = bool
  default     = false
  description = "Set to true if you want to create the NAS backup user in your subscription"
}

variable "backup_s3_buckets" {
  type        = list(string)
  description = "List of S3 bucket names to backup to the NAS"
}

variable "ssm_readonly_access_policy_arn" {
  type        = string
  description = "ARN for the SSM readonly access policy"
}

variable "nas_backup_secret_arns" {
  type        = list(string)
  description = "ARNs for the secrets that nas_backup user has read access to"
}

variable "databases_to_backup_arns" {
  type        = list(string)
  description = "ARNs for the databases that need to be backed up"
}

variable "teams_delivery_failure_alert_email" {
  type        = string
  description = "Email address notified when a message to Teams fails to be delivered. No alarms are created when null"
  default     = null
}

data "aws_region" "current" {}

variable "vpc_id" {
  type = string
}

variable "is_staging" {
  description = "Whether deployment is happening in staging"
  type        = bool
  default     = false
}

variable "is_production" {
  type    = bool
  default = false
}

variable "route_table_private_subnets_id" {
  type = string
}

variable "db_instance_class" {
  type = string
}

variable "aws_coreservices_ssh_key_id" {
  type = string
}

variable "private_alb_https_listener_arn" {
  type = string
}

variable "keycloak_allowed_source_ip_cidr_blocks" {
  type = list(string)
}

variable "keycloak_admin_allowed_source_ip_cidr_blocks" {
  type        = list(string)
  description = "CIDRs allowed to access the Keycloak admin console"
}

variable "domain_name" {
  type      = string
  sensitive = false
}

variable "keycloak_secrets_arn" {
  type        = string
  description = "ARN of the Keycloak secrets manager"
  sensitive   = false
}

variable "keycloak_admin_hostname" {
  type        = string
  description = "Hostname for the Keycloak admin console, as defined in common"
  sensitive   = false
}

variable "keycloak_admin_cert_arn" {
  type        = string
  description = "ARN of the TLS certificate for the keycloak-admin subdomain"
  sensitive   = false
}

variable "cell_a_private_zone_id" {
  type        = string
  description = "Route53 private zone ID for the cell-a domain (used within the VPC)"
  sensitive   = false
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

variable "jupyterhub_secrets_arn" {
  type        = string
  description = "ARN of the JupyterHub secrets manager"
  sensitive   = false
}

variable "jupyterhub_ec2_type" {
  type        = string
  description = "JupyterHub service Amazon EC2 Instance type"
}

variable "route_table_public_subnets_id" {
  description = "Route table ID for public subnets"
  type        = string
  sensitive   = false
}

variable "aws_region" {
  description = "AWS region for availability zones"
  type        = string
  sensitive   = false
}

variable "vpc_cidr_block" {
  description = "VPC CIDR block for network ACL rules"
  type        = string
  sensitive   = false
}

variable "nat_gateway_id" {
  description = "NAT Gateway ID"
  type        = string
  sensitive   = false
}

variable "aws_endpoints_subnet_cidr" {
  description = "CIDR of the network containing the interface endpoints"
  type        = string
  sensitive   = false
}

variable "private_alb_cidr_a" {
  description = "CIDR of the first subnet for the private ALB"
  type        = string
  sensitive   = false
}

variable "private_alb_cidr_b" {
  description = "CIDR of the second subnet for the private ALB"
  type        = string
  sensitive   = false
}

variable "notebook_service_cidr_a" {
  description = "CIDR of the first subnet for the notebook service"
  type        = string
  sensitive   = false
}

variable "notebook_service_cidr_b" {
  description = "CIDR of the second subnet for the notebook service"
  type        = string
  sensitive   = false
}

variable "public_data_efs_ip_address1_as_cidr" {
  description = "IP address 1 as a /32 cidr of the 'public launch data' EFS filesystem, needed for network ACLs"
  type        = string
  sensitive   = false
}

variable "public_data_efs_ip_address2_as_cidr" {
  description = "IP address 2 as a /32 cidr of the 'public launch data' EFS filesystem, needed for network ACLs"
  type        = string
  sensitive   = false
}

variable "public_data_efs_arn" {
  description = "ARN of the 'public launch data' EFS filesystem"
  type        = string
  sensitive   = false
}

variable "bastion_instance_private_ip" {
  description = "Private IP address of the bastion instance"
  type        = string
  sensitive   = false
}

variable "github_ticket_digest_secrets_arn" {
  description = "ARN of the Secrets Manager secret (JSON) holding the obiadministrator GitHub token, used by the github_ticket_digest Lambda (staging only)."
  type        = string
  default     = ""
}

variable "teams_webhook_secrets_arn" {
  description = "ARN of the shared Teams webhook Secrets Manager secret (JSON)."
  type        = string
  default     = ""
}

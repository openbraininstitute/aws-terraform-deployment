locals {
  account_id = data.aws_caller_identity.current.account_id
  aws_region = data.aws_region.current.region
  vpc_id     = data.terraform_remote_state.common.outputs.vpc_id

  is_production = var.deployment_env == "production"
  is_staging    = var.deployment_env == "staging"

  suffix = local.is_staging ? "-staging" : local.is_production ? "production" : var.deployment_env

  private_alb_https_listener_arn = data.terraform_remote_state.common.outputs.private_alb_https_listener_arn
  route_table_private_subnets_id = data.terraform_remote_state.common.outputs.route_table_private_subnets_id
  route_table_public_id          = data.terraform_remote_state.common.outputs.route_table_public_id

  core_web_app_origins = concat(
    ["https://${local.public_primary_domain_in_azure}"],
    local.is_staging ? [
      "https://preview.openbraininstitute.org",
      "https://*.preview.openbraininstitute.org",
      "https://staging.cell-b.openbraininstitute.org",
      "https://staging.cell-a.openbraininstitute.org"
    ] : ["https://cell-a.openbraininstitute.org", "https://cell-b.openbraininstitute.org", "https://www.cell-b.openbraininstitute.org"]
  )

  core_web_app_cors_origin_regex = local.is_staging ? join("|", [
    "https://.*\\.preview\\.openbraininstitute\\.org",
    "http://localhost(:\\d+)?",
    "http://127\\.0\\.0\\.1(:\\d+)?",
  ]) : null

  ml_ts_agent_cors_origins = concat(
    local.core_web_app_origins,
    local.is_staging ? ["http://localhost:3000", "http://127.0.0.1:3000"] : []
  )

  vpc_cidr_block    = data.terraform_remote_state.common.outputs.vpc_cidr_block
  vpc_default_sg_id = data.terraform_remote_state.common.outputs.vpc_default_sg_id

  public_primary_domain_in_azure = data.terraform_remote_state.common.outputs.primary_domain # "staging.openbraininstitute.org" or "www.openbraininstitute.org"
  cell_a_primary_domain          = local.is_production ? "cell-a.openbraininstitute.org" : "staging.cell-a.openbraininstitute.org"

  email_domain_name = data.terraform_remote_state.common.outputs.email_domain_name

  virtual_lab_manager_secrets_arn      = data.terraform_remote_state.common.outputs.virtual_lab_manager_secrets_arn
  keycloak_secrets_arn                 = data.terraform_remote_state.common.outputs.keycloak_secrets_arn
  jupyterhub_secrets_arn               = data.terraform_remote_state.common.outputs.jupyterhub_secrets_arn
  core_webapp_secrets_arn              = data.terraform_remote_state.common.outputs.core_webapp_secrets_arn
  ml_secrets_arn                       = data.terraform_remote_state.common.outputs.ml_secrets_arn
  small_scale_simulator_secrets_arn    = data.terraform_remote_state.common.outputs.small_scale_simulator_secrets_arn
  accounting_service_secrets_arn       = data.terraform_remote_state.common.outputs.accounting_service_secrets_arn
  entitycore_service_secrets_arn       = data.terraform_remote_state.common.outputs.entitycore_service_secrets_arn
  hpc_slurm_secrets_arn                = data.terraform_remote_state.common.outputs.hpc_slurm_secrets_arn
  notebook_service_secrets_arn         = data.terraform_remote_state.common.outputs.notebook_service_secrets_arn
  launch_system_secrets_arn            = data.terraform_remote_state.common.outputs.launch_system_secrets_arn
  launch_system_capability_secrets_arn = data.terraform_remote_state.common.outputs.launch_system_executor_secrets_arn
  virtual_lab_manager_db_ro_secret_arn = data.terraform_remote_state.common.outputs.virtual_lab_manager_database_readonly_secret_arn
  accounting_db_ro_secret_arn          = data.terraform_remote_state.common.outputs.accounting_database_readonly_secret_arn
  teams_webhook_secrets_arn            = data.terraform_remote_state.common.outputs.teams_webhook_secrets_arn
  github_ticket_digest_secrets_arn     = local.is_staging ? data.terraform_remote_state.common.outputs.github_ticket_digest_secrets_arn : ""
  auth_manager_secrets_arn             = data.terraform_remote_state.common.outputs.auth_manager_secrets_arn
  grading_service_secrets_arn          = data.terraform_remote_state.common.outputs.grading_service_secrets_arn
  obi_one_secrets_arn                  = data.terraform_remote_state.common.outputs.obi_one_secrets_arn

  github_organisation = "openbraininstitute"

  webhook_secret_key_for_metrics_alerts = "metric_alerts"

  obi_one_v2_docker_image_url = "${var.obi_one_v2_base_image_url}:${var.obi_one_v2_tag}"

  launch_system_api_image_url              = "${var.launch_system_base_image_url}/api:${var.launch_system_tag}"
  launch_system_orchestrator_image_url     = "${var.launch_system_base_image_url}/orchestrator:${var.launch_system_tag}"
  launch_system_default_executor_image_url = "${var.launch_system_base_image_url}/runtimes/python3.12-compiler:${var.launch_system_tag}"
  launch_system_neurodamus_image_url       = "${var.launch_system_base_image_url}/runtimes/python3.12-compiler-openmpi5-neuron9-neurodamus:${var.launch_system_tag}-${var.obi_one_v2_tag}"
  launch_system_cuda_image_url             = "${var.launch_system_base_image_url}/runtimes/python3.12-compiler-cuda12.8:${var.launch_system_tag}"
}

data "aws_secretsmanager_secret_version" "core_webapp_secrets" {
  count     = local.is_staging ? 1 : 0
  secret_id = local.core_webapp_secrets_arn
}

# manage default SG via terraform, ensures the default security group is locked down (no egress, no ingress)
resource "aws_default_security_group" "default" {
  vpc_id = local.vpc_id

  ingress = []
  egress  = []
}

module "coreservices_key" {
  source = "./ssh_key"

  # Stored at:
  # systems/services/external/aws/ssh/aws_coreservices_public_key
  # systems/services/external/aws/ssh/aws_coreservices_private_key
  # systems/services/external/aws/ssh/aws_coreservices_password
  name       = "aws_coreservices"
  public_key = var.coreservices_public_key
}

module "networking" {
  source = "./networking"

  providers = {
    aws = aws.networking
  }

  vpc_id         = local.vpc_id
  aws_region     = local.aws_region
  vpc_cidr_block = local.vpc_cidr_block
  route_table_id = local.route_table_private_subnets_id
}

module "github_oidc_provider" {
  source  = "terraform-module/github-oidc-provider/aws"
  version = "~> 2"

  create_oidc_provider = true
}


module "cs" {
  source = "./cs"

  is_production                  = local.is_production
  is_staging                     = local.is_staging
  vpc_id                         = local.vpc_id
  route_table_private_subnets_id = local.route_table_private_subnets_id
  route_table_public_subnets_id  = local.route_table_public_id
  db_instance_class              = var.keycloak_db_instance_class
  private_alb_https_listener_arn = local.private_alb_https_listener_arn

  keycloak_secrets_arn         = local.keycloak_secrets_arn
  keycloak_admin_hostname      = data.terraform_remote_state.common.outputs.keycloak_admin_hostname
  keycloak_admin_cert_arn      = data.terraform_remote_state.common.outputs.keycloak_admin_cert_arn
  keycloak_task_size           = var.keycloak_task_size
  keycloak_container_image_url = var.keycloak_container_image_url
  keycloak_features            = var.keycloak_features

  keycloak_allowed_source_ip_cidr_blocks       = ["0.0.0.0/0"]
  keycloak_admin_allowed_source_ip_cidr_blocks = ["${module.bastion_host.bastion_instance_private_ip}/32"]

  cell_a_private_zone_id      = data.terraform_remote_state.common.outputs.cell_a_private_zone_id
  aws_coreservices_ssh_key_id = module.coreservices_key.key_pair_id
  vpc_cidr_block              = local.vpc_cidr_block
  aws_region                  = local.aws_region
  nat_gateway_id              = data.terraform_remote_state.common.outputs.nat_gateway_id
  aws_endpoints_subnet_cidr   = module.networking.endpoints_subnet_cidr

  domain_name = local.cell_a_primary_domain

  jupyterhub_secrets_arn = local.jupyterhub_secrets_arn
  jupyterhub_ec2_type    = var.jupyterhub_ec2_type

  private_alb_cidr_a      = data.terraform_remote_state.common.outputs.private_alb_cidr_a
  private_alb_cidr_b      = data.terraform_remote_state.common.outputs.private_alb_cidr_b
  notebook_service_cidr_a = module.notebook_service.ecs_cidr_block_a
  notebook_service_cidr_b = module.notebook_service.ecs_cidr_block_b

  public_data_efs_ip_address1_as_cidr = module.public_data_efs_storage.mount_target_ip_address1_as_cidr
  public_data_efs_ip_address2_as_cidr = module.public_data_efs_storage.mount_target_ip_address2_as_cidr
  public_data_efs_arn                 = module.public_data_efs_storage.public_launch_data_efs_arn

  bastion_instance_private_ip = module.bastion_host.bastion_instance_private_ip

  # github_ticket_digest (staging only)
  github_ticket_digest_secrets_arn = local.github_ticket_digest_secrets_arn
  teams_webhook_secrets_arn        = local.teams_webhook_secrets_arn
}

module "backups" {
  source = "./backups"
}

module "bastion_host" {
  source                         = "./bastion_host"
  vpc_id                         = local.vpc_id
  route_table_private_subnets_id = local.route_table_private_subnets_id
  instance_type                  = "t3.medium"
  instance_volume_size           = 50

  nas_backup_user_id = var.create_nas_backup_user ? module.nas_backup_user[0].user_id : ""
}

# Requested by Juanjo, https://github.com/openbraininstitute/INFRA/issues/487
# To be able to use that image, had to create a subscription for
# "NVIDIA RTX Virtual Workstation - Ubuntu 24.04" at the AWS marketplace
# at https://aws.amazon.com/marketplace/procurement/?productId=prod-3755r2gl3dkew
module "development_vm_01" {
  count = local.is_staging ? 1 : 0

  source                         = "./development_vm"
  vpc_id                         = local.vpc_id
  route_table_private_subnets_id = local.route_table_private_subnets_id
  instance_type                  = "g6.xlarge"
  instance_volume_size           = 50
  ami_id                         = "ami-0952aa17ba9f254db"
  vm_name                        = "dev_vm_01_Juanjo"
  subnet_cidr_block              = "10.0.3.16/28"
  subnet_name                    = "dev_vm_01_Juanjo"
  vpc_cidr_block                 = local.vpc_cidr_block
  user_groups = {
    obi_users = {
      users = [
        { username = "daniel.fernandez", email = "daniel.fernandez@openbraininstitute.org", public_key = "ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAABAQDnwCEkde+9uNQJ+sUPJwuCGbCQM1NFa5T0uPZNbQFTe1cw3XhW8X+HZg9em5xdX6NrT+R3gHTMvpqhLepmZzcWNpautY7qGG833i/gKO2VrTWf/Vd0aRefvc9ssWChWKWxnJu0IGnOJF7gSA27MMWvFHjIoYzPG0UVmfE+Nr1OYLMjpYEsxqj+bby44xD7ii7/hVJXp1reuRjOiSK+AosO1GNIkXcw7CQJy1gQ9VAc3qpKwv5uqBTlvKG8olL42U0Ndy61slyQrbJm3GVFIQFd4aIpYjEGlY+B1jhY+wvf8RxxjCqpJ8bz+yG+/QPzGEZeaDNYsOTxWIJRVSm9voLf danielfr@aur" },
      ]
      sudo_access = true
    }
  }

  public_nlb_arn                   = data.terraform_remote_state.common.outputs.public_nlb_arn
  udp_port_forward_from_public_nlb = 8443
}

module "ml_typescript" {
  source = "./ml"

  aws_region   = local.aws_region
  account_id   = local.account_id
  instance_key = var.ml_typescript_instance_key

  is_production   = local.is_production
  obi_backup_plan = "obi_plan"

  ml_secrets_arn = local.ml_secrets_arn

  vpc_id                         = local.vpc_id
  vpc_cidr_block                 = local.vpc_cidr_block
  route_table_private_subnets_id = local.route_table_private_subnets_id

  ml_subnet_a_cidr = var.ml_typescript_subnet_a_cidr
  ml_subnet_b_cidr = var.ml_typescript_subnet_b_cidr

  neuroagent_docker_image_url = var.neuroagent_typescript_docker_image_url
  neuroagent_bucket_name      = var.ml_neuroagent_typescript_bucket_name

  primary_domain  = local.cell_a_primary_domain
  frontend_domain = local.public_primary_domain_in_azure

  generic_private_alb_listener_arn      = local.private_alb_https_listener_arn
  generic_private_alb_security_group_id = data.terraform_remote_state.common.outputs.generic_private_alb_security_group_id

  keycloak_sbo_realm_url = var.keycloak_sbo_realm_url

  cors_origins = local.ml_ts_agent_cors_origins

  agent_alb_listener_rule_priority = var.ml_typescript_alb_listener_rule_priority
  agent_path_pattern               = var.ml_typescript_agent_path_pattern
  neuroagent_application_prefix    = "/api/agent-ts"

  research_agent_enabled     = var.research_agent_enabled
  research_agent_runtime_arn = var.research_agent_enabled ? module.research_agent[0].agent_runtime_arn : ""
  research_agent_memory_id   = var.research_agent_enabled ? module.research_agent[0].memory_id : ""
  research_agent_memory_arn  = var.research_agent_enabled ? module.research_agent[0].memory_arn : ""
}

# NOTE: The Nexus service has been fully decommissioned.
# The purpose of this module is to maintain the data backups in S3 Glacier.
# DO NOT DELETE: Deleting this module will also delete the S3 buckets and all backups.
module "nexus" {
  source = "./nexus"

  nexus_obp_bucket_name         = var.nexus_obp_bucket_name
  nexus_ship_bucket_name        = var.nexus_ship_bucket_name
  nexus_openscience_bucket_name = var.nexus_openscience_bucket_name

  temporary_read_user_arn = local.is_production ? module.temporary_nexus_user[0].temporary_user_arn : ""
}

module "cells_svc" {
  source = "./cells_svc"

  aws_region = local.aws_region

  vpc_id         = local.vpc_id
  vpc_cidr_block = local.vpc_cidr_block

  private_alb_https_listener_arn = local.private_alb_https_listener_arn
  route_table_private_subnets_id = local.route_table_private_subnets_id

  cell_svc_perf_bucket_name = aws_s3_bucket.sbo-cell-svc-perf-test.id

  aws_coreservices_ssh_key_id = module.coreservices_key.key_pair_id

  root_path    = "/api/circuit"
  keycloak_url = "${var.keycloak_sbo_realm_url}/"

  allowed_source_ip_cidr_blocks = ["0.0.0.0/0"]

  bastion_instance_private_ip = module.bastion_host.bastion_instance_private_ip

  amazon_linux_ecs_ami_id = data.aws_ami.amazon_linux_2_ecs_arm64.id

  cell_svc_docker_image_url = var.cell_svc_docker_image_url
}

module "small_scale_simulator" {
  source = "./small_scale_simulator"

  aws_region                 = local.aws_region
  vpc_id                     = local.vpc_id
  alb_listener_arn           = local.private_alb_https_listener_arn
  alb_listener_rule_priority = 760
  internet_access_route_id   = local.route_table_private_subnets_id

  secrets_arn = local.small_scale_simulator_secrets_arn

  api_docker_image_url    = var.small_scale_simulator_api_docker_image_url
  worker_docker_image_url = var.small_scale_simulator_worker_docker_image_url

  base_path         = "/api/small-scale-simulator"
  cors_origins      = local.core_web_app_origins
  cors_origin_regex = local.core_web_app_cors_origin_regex

  accounting_base_url = "https://${local.cell_a_primary_domain}${var.accounting_svc_base_path}"
  entitycore_url      = "https://${local.cell_a_primary_domain}/api/entitycore"
  keycloak_server_url = var.keycloak_url_with_auth

  api_task_size = var.small_scale_simulator_api_task_size

  daemon_workers = var.small_scale_simulator_daemon_workers
  batch_workers  = var.small_scale_simulator_batch_workers
}

module "github_ami_build_role" {
  source                   = "./github_ami_build_role"
  account_id               = local.account_id
  aws_region               = local.aws_region
  github_organisation      = local.github_organisation
  github_oidc_provider_arn = module.github_oidc_provider.oidc_provider_arn
  repo_name                = "machine-images"
  bucket_name              = var.infrastructureassets_bucket
}

module "notebook_service" {
  source = "./notebook_service"

  aws_region                 = local.aws_region
  vpc_id                     = local.vpc_id
  private_alb_listener_arn   = local.private_alb_https_listener_arn
  alb_listener_rule_priority = 755
  internet_access_route_id   = local.route_table_private_subnets_id
  ecs_cidr_block_a           = "10.0.2.192/27"
  ecs_cidr_block_b           = "10.0.2.224/27"

  cors_origins      = local.core_web_app_origins
  cors_origin_regex = local.core_web_app_cors_origin_regex

  kubernetes_thread_enabled       = var.notebook_service_aws_k8s_thread_enabled
  azure_kubernetes_thread_enabled = var.notebook_service_azure_k8s_thread_enabled

  kubernetes_thread_check_interval       = 15
  azure_kubernetes_thread_check_interval = 15

  enable_run_command_in_ecs_container = local.is_staging

  task_size = {
    cpu    = 512
    memory = 1024
  }

  docker_image_url = var.notebook_service_docker_image_url
  environment      = var.deployment_env

  base_path = "/api/notebook_service"

  accounting_base_url          = "https://${local.cell_a_primary_domain}${var.accounting_svc_base_path}"
  entitycore_base_url          = "https://${local.cell_a_primary_domain}/api/entitycore"
  keycloak_url                 = var.keycloak_sbo_realm_url
  notebook_service_bucket_name = var.notebook_service_bucket_name

  accounting_enabled       = var.notebook_service_aws_accounting_enabled
  azure_accounting_enabled = var.notebook_service_azure_accounting_enabled

  secrets_arn = local.notebook_service_secrets_arn

  acounting_db_athena_connector_name = module.accounting_svc.athena_data_catalog_name

  jupyterhub_homedirs_efs_file_system_id    = module.cs.jupyterhub_homedirs_efs_file_system_id
  jupyterhub_homedirs_efs_security_group_id = module.cs.jupyterhub_homedirs_efs_security_group_id

  azure_files_storage_account_name = var.notebook_service_azure_storage_account
}

module "research_agent" {
  source = "./research_agent"

  # No Bedrock model access/Marketplace subscription in production yet
  # (prod-ai#142) - research_agent_enabled gates both this module's
  # infra (Runtime, IAM, Memory, subnets) and neuroagent-ts's own MCP
  # tools/endpoints for it, so the two can't drift out of sync.
  count = var.research_agent_enabled ? 1 : 0

  providers = {
    aws = aws.research_agent
  }

  aws_region               = local.aws_region
  vpc_id                   = local.vpc_id
  internet_access_route_id = local.route_table_private_subnets_id

  container_uri = var.research_agent_docker_image_url
  model_id      = "us.anthropic.claude-opus-5-5"

  notebook_service_url = "https://${local.cell_a_primary_domain}/api/notebook_service"
  auth_manager_url     = "https://${local.cell_a_primary_domain}/api/auth-manager"

  # Module defaults (10/8000/50000/15) were POC-era placeholders that
  # would stop a run early regardless of how much budget_time was
  # left. Now that fixed_reservation_credits decouples the upfront
  # credit reservation from agent_max_total_tokens (researchagent#6 -
  # without it, raising total_tokens this high would reserve an
  # unrealistic amount of a project's budget on every single
  # launch-research-run call), these are set to effectively-unbounded
  # safety-net values - not realistic ceilings, just a backstop
  # against a genuinely runaway loop.
  agent_max_turns             = 1000000
  agent_max_output_tokens     = 100000000
  agent_max_total_tokens      = 100000000
  agent_max_tool_calls        = 1000000
  fixed_reservation_credits   = 200
  default_budget_time_minutes = 480 # 8h - matches AgentCore's own max session lifetime on this compute type, so nothing beyond this can actually run anyway

  accounting_base_url = "https://${local.cell_a_primary_domain}${var.accounting_svc_base_path}"
  # No Price entry for the RESEARCH_AGENT subtype in accounting-service
  # yet (prod-ai#138) - _report_accounting_usage's own try/except logs
  # a warning and no-ops on that rather than failing the run, so this
  # is safe to enable now ahead of that, to verify reservation/charge
  # calls reach accounting-service at all before the real price lands.
  accounting_disabled = false
}

module "github_notebook_service_ecs_redeploy_role" {
  source = "./github_ecs_redeploy_role"

  # for now we only want such a redeploy role in staging
  count = local.is_staging ? 1 : 0

  account_id               = local.account_id
  aws_region               = local.aws_region
  github_organisation      = local.github_organisation
  repo_name                = "notebook-service"
  ecs_cluster_name         = module.notebook_service.ecs_cluster_name
  ecs_service_name         = module.notebook_service.ecs_service_name
  ecs_task_definition_name = module.notebook_service.ecs_task_definition_name
  # The ARN of the generated role is needed in GH and is part of the outputs.
}

module "github_keycloak_ecs_redeploy_role" {
  source = "./github_ecs_redeploy_role"

  # for now we only want such a redeploy role in staging
  count = local.is_staging ? 1 : 0

  account_id               = local.account_id
  aws_region               = local.aws_region
  github_organisation      = local.github_organisation
  repo_name                = "obi-keycloak-theme"
  ecs_cluster_name         = module.cs.keycloak_ecs_cluster_name
  ecs_service_name         = module.cs.keycloak_ecs_service_name
  ecs_task_definition_name = module.cs.keycloak_ecs_task_definition_name
}

module "github_grading_service_ecs_redeploy_role" {
  source = "./github_ecs_redeploy_role"

  # Unconditional (no count): grading-service deploys to BOTH staging and
  # production, so this role is needed in both accounts (unlike the staging-only
  # roles above). Real tenants release to prod; the obi test tenant to staging.
  account_id               = local.account_id
  aws_region               = local.aws_region
  github_organisation      = local.github_organisation
  repo_name                = "grading-service"
  ecs_cluster_name         = module.grading_service.ecs_cluster_name
  ecs_service_name         = module.grading_service.ecs_service_name
  ecs_task_definition_name = module.grading_service.ecs_task_definition_name
}


module "hpc" {
  source = "./hpc"

  aws_region                       = local.aws_region
  account_id                       = local.account_id
  obp_vpc_id                       = local.vpc_id
  obp_vpc_default_sg_id            = local.vpc_default_sg_id
  sbo_billing                      = "hpc"
  slurm_mysql_admin_username       = "slurm_admin"
  create_compute_instances         = false
  num_compute_instances            = 0
  create_slurmdb                   = false # TODO-SLURMDB: re-enable when redeploying the cluster
  compute_instance_type            = "m7g.medium"
  create_jumphost                  = false
  compute_nat_access               = false
  compute_subnet_count             = 16
  av_zone_suffixes                 = var.hpc_av_zone_suffixes
  peering_route_tables             = [local.route_table_private_subnets_id, local.route_table_public_id]
  lambda_subnet_cidr               = "10.0.16.0/24"
  is_staging                       = local.is_staging
  is_production                    = local.is_production
  aws_endpoints_subnet_cidr        = module.networking.endpoints_subnet_cidr
  endpoints_route_table_id         = local.route_table_private_subnets_id
  hpc_slurm_secrets_arn            = local.hpc_slurm_secrets_arn
  data_bucket                      = var.hpc_resource_provisioner_data_bucket
  containers_bucket                = var.hpc_resource_provisioner_containers_bucket
  scratch_bucket                   = var.hpc_resource_provisioner_scratch_bucket
  scratch_bucket_arn               = var.hpc_resource_provisioner_scratch_bucket_arn
  infrastructureassets_bucket_name = var.infrastructureassets_bucket
  pcluster_ami_id                  = var.pcluster_ami_id

  resource_provisioner_container_hash = var.resource_provisioner_container_hash
  resource_provisioner_container_uri  = var.resource_provisioner_container_uri
}

module "static-server" {
  source = "./static-server"

  aws_region                 = local.aws_region
  account_id                 = local.account_id
  vpc_id                     = local.vpc_id
  public_subnet_ids          = [data.terraform_remote_state.common.outputs.public_a_subnet_id, data.terraform_remote_state.common.outputs.public_b_subnet_id]
  domain_name                = local.cell_a_primary_domain
  static_content_bucket_name = local.public_primary_domain_in_azure
  alb_listener_arn           = local.private_alb_https_listener_arn
  alb_listener_rule_priority = 600

  cell_static_content_bucket_name = local.cell_a_primary_domain
  is_production                   = local.is_production
}

module "core_webapp_preview" {
  source = "./core_webapp_preview"

  count = local.is_staging ? 1 : 0

  app_name                 = "core-webapp-preview"
  github_access_token      = jsondecode(data.aws_secretsmanager_secret_version.core_webapp_secrets[0].secret_string)["GITHUB_REPO_PREVIEW_DEPLOYMENT_PAT"]
  repository_url           = "https://github.com/openbraininstitute/core-web-app"
  default_branch           = "main"
  domain_name              = data.terraform_remote_state.common.outputs.preview_domain
  route53_zone_id          = data.terraform_remote_state.common.outputs.preview_domain_zone_id
  secrets_arn              = local.core_webapp_secrets_arn
  github_oidc_provider_arn = module.github_oidc_provider.oidc_provider_arn

  api_origin             = "https://${local.cell_a_primary_domain}"
  deployment_env         = "preview"
  keycloak_issuer        = var.keycloak_sbo_realm_url
  keycloak_client_id     = var.keycloak_client_id
  sanity_dataset         = "staging"
  stripe_publishable_key = var.core_web_app_stripe_publishable_key
}

module "doi_redirect" {
  source = "./redirect_link"

  listener_rule_priority         = 50
  private_alb_https_listener_arn = local.private_alb_https_listener_arn
}

module "accounting_svc" {
  source = "./accounting_svc"

  aws_region               = local.aws_region
  vpc_id                   = local.vpc_id
  private_alb_listener_arn = local.private_alb_https_listener_arn
  internet_access_route_id = local.route_table_private_subnets_id

  allowed_source_ip_cidr_blocks = concat(
    module.small_scale_simulator.subnet_cidr_blocks,
    module.obi_one_v2.subnet_cidr_blocks,
    module.ml_typescript.subnet_cidr_blocks,
    module.notebook_service.subnet_cidr_blocks,
    module.virtual_lab_manager.subnet_cidr_blocks,
    module.launch_system.api_subnet_cidr_blocks,
    flatten(module.research_agent[*].subnet_cidr_blocks),
    ["${module.bastion_host.bastion_instance_private_ip}/32"],
    [var.core_web_app_in_azure_cidr_block],
  )

  docker_image_url               = var.accounting_svc_docker_image_url
  accounting_service_secrets_arn = local.accounting_service_secrets_arn

  root_path = var.accounting_svc_base_path

  accounting_db_ro_secret_arn = local.accounting_db_ro_secret_arn
  aws_deployment_env          = var.deployment_env

  # DEPLOYMENT_ENV accepts only "local", "staging" or "production" in the service config.
  deployment_env = local.is_production ? "production" : "staging"
}

module "entitycore_svc" {
  source = "./entitycore_svc"

  aws_region                    = local.aws_region
  vpc_id                        = local.vpc_id
  private_alb_listener_arn      = local.private_alb_https_listener_arn
  internet_access_route_id      = local.route_table_private_subnets_id
  allowed_source_ip_cidr_blocks = ["0.0.0.0/0"]

  enable_ecs_exec = local.is_staging

  cors_origins      = local.core_web_app_origins
  cors_origin_regex = local.core_web_app_cors_origin_regex

  entitycore_service_secrets_arn = local.entitycore_service_secrets_arn

  # DEPLOYMENT_ENV accepts only "local", "staging" or "production" in the service config.
  deployment_env      = local.is_production ? "production" : "staging"
  tracemalloc_enabled = "false"

  root_path = "/api/entitycore"

  # use staging keycloak url in sandboxes
  keycloak_url        = "${var.keycloak_sbo_realm_url}/"
  virtual_lab_api_url = "https://${local.cell_a_primary_domain}/api/virtual-lab-manager"

  s3_bucket_allowed_origins = var.entitycore_svc_s3_bucket_allowed_origins
  aws_s3_internal_bucket    = var.entitycore_svc_aws_s3_internal_bucket
  aws_s3_internal_region    = var.entitycore_svc_aws_s3_internal_region
  aws_s3_open_bucket        = var.entitycore_svc_aws_s3_open_bucket
  aws_s3_open_region        = var.entitycore_svc_aws_s3_open_region


  image_url = var.entitycore_svc_image_url
  task_size = var.entitycore_svc_task_size

  db_name     = "entitycore"
  db_username = "entitycore"

  pagination_default_page_size = 30
  pagination_max_page_size     = 1000

  db_migration_statement_timeout_ms = 120000
  db_migration_lock_timeout_ms      = 10000
  db_instance_class                 = var.entitycore_db_instance_class

  obi_backup_plan = "obi_plan"

  api_asset_post_max_size = "524288000" # 500 * 1024**2

  source_datasync_role = var.source_datasync_role
}

module "logbook_svc" {
  source = "./logbook_svc"

  # Off until the common secret logbook_service_secrets_arn exists.
  count = var.logbook_enabled ? 1 : 0

  providers = {
    aws = aws.logbook
  }

  aws_region               = local.aws_region
  vpc_id                   = local.vpc_id
  internet_access_route_id = local.route_table_private_subnets_id

  private_alb_listener_arn      = local.private_alb_https_listener_arn
  private_alb_security_group_id = data.terraform_remote_state.common.outputs.generic_private_alb_security_group_id
  alb_listener_rule_priority    = 702 # free on the listener (700 cells_svc, 701 obi_one_v2)
  # Must be below 702, because the ALB tries the lowest number first.
  router_listener_rule_priority = 699
  bastion_cidr_block            = "${module.bastion_host.bastion_instance_private_ip}/32"

  # Must match the page router image's prefix.
  base_path = "/api/logbook" # the image's SERVER_BASE_PATH default

  # Exact origins: the server takes no host wildcard, so preview deployments can't open the live
  # socket. In staging also localhost and 127.0.0.1 on any port (`:*`, as
  # core_web_app_cors_origin_regex allows the other services), so a local web app reaches it.
  allowed_origins = concat(
    [for origin in local.core_web_app_origins : origin if !strcontains(origin, "*")],
    local.is_staging ? ["http://localhost:*", "http://127.0.0.1:*"] : []
  )

  # The private ALB and the Azure Application Gateway; the module adds the router's subnets.
  trusted_proxy_cidr_blocks = concat(
    [
      data.terraform_remote_state.common.outputs.private_alb_cidr_a,
      data.terraform_remote_state.common.outputs.private_alb_cidr_b,
    ],
    var.azure_appgw_cidr_blocks,
  )

  keycloak_issuer = var.keycloak_sbo_realm_url
  entitycore_url  = "https://${local.cell_a_primary_domain}/api/entitycore"

  image_url             = var.logbook_svc_image_url
  task_size             = var.logbook_svc_task_size
  desired_count         = var.logbook_svc_desired_count
  max_count             = var.logbook_svc_max_count
  scale_out_busy_pct    = var.logbook_svc_scale_out_busy_pct
  scale_in_busy_pct     = var.logbook_svc_scale_in_busy_pct
  hand_off_busy_pct     = var.logbook_svc_hand_off_busy_pct
  shed_loop_delay_ms    = var.logbook_svc_shed_loop_delay_ms
  server_timing_enabled = !local.is_production

  # Two routers in production, one per AZ, so a router deploy never stops page traffic.
  router_image_url     = var.logbook_router_image_url
  router_desired_count = 1
  router_max_count     = local.is_production ? 2 : 1 # one 1 vCPU router carries about 200 busy pages

  logbook_service_secrets_arn = data.terraform_remote_state.common.outputs.logbook_service_secrets_arn

  db_name           = "logbook"
  db_username       = "logbook"
  db_instance_class = var.logbook_db_instance_class
  db_multi_az       = local.is_production
  redis_node_type   = var.logbook_redis_node_type

  obi_backup_plan = "obi_plan"
}

module "auth_manager" {
  source = "./auth-manager"

  aws_region               = local.aws_region
  vpc_id                   = local.vpc_id
  private_alb_listener_arn = local.private_alb_https_listener_arn
  route_table_id           = local.route_table_private_subnets_id

  cors_origins      = local.core_web_app_origins
  cors_origin_regex = local.core_web_app_cors_origin_regex

  auth_manager_secrets_arn = local.auth_manager_secrets_arn

  root_path = "/api/auth-manager"

  # Used for the keycloak consent redirect URL => pointing to cell-a as keycloak is in AWS.
  primary_domain = local.cell_a_primary_domain

  client_redirect_domain = local.public_primary_domain_in_azure

  image_url = var.auth_manager_svc_image_url

  keycloak_server_url  = var.keycloak_url_with_auth
  keycloak_client_uuid = var.keycloak_client_uuid
  keycloak_client_id   = var.keycloak_client_id

  deployment_env = local.is_production ? "production" : "staging"

  db_name     = "auth_manager"
  db_username = "auth_manager"

  obi_backup_plan = "obi_plan"
}

module "obi_one_v2" {
  source = "./obi_one_v2"

  aws_region = local.aws_region

  vpc_id         = local.vpc_id
  vpc_cidr_block = local.vpc_cidr_block

  private_alb_https_listener_arn = local.private_alb_https_listener_arn
  route_table_private_subnets_id = local.route_table_private_subnets_id

  aws_coreservices_ssh_key_id = module.coreservices_key.key_pair_id

  ec2_instance_type    = var.obi_one_v2_ec2_instance_type
  ec2_root_volume_size = var.obi_one_v2_ec2_root_volume_size
  ecs_task_size        = var.obi_one_v2_ecs_task_size

  root_path      = "/api/obi-one"
  container_port = 8000
  host_port      = 8000

  api_url             = "https://${local.cell_a_primary_domain}/api/obi-one"
  keycloak_url        = "${var.keycloak_sbo_realm_url}/"
  entitycore_url      = "https://${local.cell_a_primary_domain}/api/entitycore"
  accounting_base_url = "https://${local.cell_a_primary_domain}${var.accounting_svc_base_path}"
  launch_system_url   = "https://${local.cell_a_primary_domain}/api/launch-system"
  virtual_lab_api_url = "https://${local.cell_a_primary_domain}/api/virtual-lab-manager"

  cors_origins      = local.core_web_app_origins
  cors_origin_regex = local.core_web_app_cors_origin_regex

  allowed_source_ip_cidr_blocks = ["0.0.0.0/0"]

  amazon_linux_ecs_ami_id = data.aws_ami.amazon_linux_2_ecs_arm64.id

  docker_image_url = local.obi_one_v2_docker_image_url

  mount_base_dir = "/data" # used to prefix both volume_host_path and volume_container_path
  mount_buckets = [
    {
      bucket_name           = var.entitycore_svc_aws_s3_internal_bucket
      bucket_region         = var.entitycore_svc_aws_s3_internal_region
      bucket_prefix         = "public/" # must end with / if not empty
      volume_name           = "public-data"
      volume_host_path      = "/aws_s3_internal/public/"
      volume_container_path = "/aws_s3_internal/public/"
      mount_extra_options   = ""
    },
    {
      bucket_name           = var.entitycore_svc_aws_s3_open_bucket
      bucket_region         = var.entitycore_svc_aws_s3_open_region
      bucket_prefix         = "" # must end with / if not empty
      volume_name           = "open-data"
      volume_host_path      = "/aws_s3_open/"
      volume_container_path = "/aws_s3_open/"
      mount_extra_options   = "--no-sign-request"
    },
  ]
  secrets_arn = local.obi_one_secrets_arn

  deployment_env = local.is_production ? "production" : "staging"
}

module "thumbnail_generation_api" {
  source = "./thumbnail-generation-api"

  count = (local.is_staging || local.is_production) ? 1 : 0

  providers = {
    aws = aws.thumbnail-generation-api
  }

  private_alb_https_listener_arn = local.private_alb_https_listener_arn
  route_table_id                 = local.route_table_private_subnets_id
  vpc_cidr_block                 = local.vpc_cidr_block
  vpc_id                         = local.vpc_id

  aws_region                    = local.aws_region
  allowed_source_ip_cidr_blocks = ["0.0.0.0/0"]
  docker_image_url              = var.thumbnail_generation_api_docker_image_url
  base_path                     = "/api/thumbnail-generation"
  log_group_name                = "thumbnail_generation_api"
  cors_origins                  = local.core_web_app_origins
  cors_origin_regex             = local.core_web_app_cors_origin_regex
  entitycore_url                = "https://${local.cell_a_primary_domain}/api/entitycore"
  environment                   = local.is_production ? "production" : "staging"
}

module "virtual_lab_manager" {
  source = "./virtual-lab-manager"

  vpc_id                         = local.vpc_id
  aws_region                     = local.aws_region
  account_id                     = local.account_id
  vpc_cidr_block                 = local.vpc_cidr_block
  allowed_source_ip_cidr_blocks  = [local.vpc_cidr_block]
  private_lb_listener_https_arn  = local.private_alb_https_listener_arn
  route_table_private_subnets_id = local.route_table_private_subnets_id

  # The invite link points to the public corewebapp which is currently in Azure.
  invite_link = "https://${local.public_primary_domain_in_azure}/app"
  mail_from   = "support@${local.email_domain_name}"

  db_multi_az = local.is_production

  virtual_lab_manager_postgres_db   = "vlm"
  virtual_lab_manager_postgres_user = "vlm_user"

  log_group_name = var.virtual_lab_manager_log_group_name

  virtual_lab_manager_docker_image_url = var.virtual_lab_manager_docker_image_url

  keycloak_server_url = var.keycloak_url_with_auth

  virtual_lab_manager_secrets_arn = local.virtual_lab_manager_secrets_arn

  task_size                = var.virtual_lab_manager_task_size
  ecs_number_of_containers = var.virtual_lab_manager_ecs_number_of_containers

  virtual_lab_manager_depoloyment_env = local.is_production ? "production" : "staging"

  virtual_lab_manager_invite_expiration = "7"

  virtual_lab_manager_mail_server = "email-smtp.${local.aws_region}.amazonaws.com"
  virtual_lab_manager_base_path   = var.virtual_lab_manager_base_path

  virtual_lab_manager_mail_port = "587"

  virtual_lab_manager_mail_starttls   = "True"
  virtual_lab_manager_use_credentials = "True"
  cors_origins                        = local.core_web_app_origins
  cors_origin_regex                   = local.core_web_app_cors_origin_regex

  virtual_lab_manager_admin_base_path = "{}/app/virtual-lab/lab/{}/admin?panel=billing"
  # The deployment namespace has to point to the public URL of corewebapp. It's used for
  # links in emails and in the Stripe API. The public corewebapp is currently in Azure.
  virtual_lab_manager_deployment_namespace = "https://${local.public_primary_domain_in_azure}"

  accounting_base_url = "https://${local.cell_a_primary_domain}${var.accounting_svc_base_path}"

  virtual_lab_manager_db_ro_secret_arn = local.virtual_lab_manager_db_ro_secret_arn
  aws_deployment_env                   = var.deployment_env
  multiple_vlabs_allowed_user_id       = var.multiple_vlabs_allowed_user_id
}

module "public_data_efs_storage" {
  source = "./public_data_efs_storage"

  vpc_id         = local.vpc_id
  vpc_cidr_block = local.vpc_cidr_block

  access_point_subnet_ids = module.launch_system.executor_network_ids

  internal_public_data_mountpath = "/data/aws_s3_internal/public"
  opendata_mountpath             = "/data/aws_s3_open"
}

module "public_data_sync_opendata" {
  source = "./public_data_sync_opendata"

  count = (local.is_staging || local.is_production) ? 1 : 0

  access_point_subnet_ids = module.launch_system.executor_network_ids
  account_id              = local.account_id
  aws_region              = local.aws_region

  public_launch_data_efs_arn = module.public_data_efs_storage.public_launch_data_efs_arn
  entitycore_internal_bucket = var.entitycore_svc_aws_s3_internal_bucket
  entitycore_internal_region = var.entitycore_svc_aws_s3_internal_region
  opendata_bucket            = var.entitycore_svc_aws_s3_open_bucket
  opendata_region            = var.entitycore_svc_aws_s3_open_region

  public_launch_efs_securitygroup_arn = module.public_data_efs_storage.public_launch_efs_securitygroup_arn

  internal_public_data_mountpath = module.public_data_efs_storage.internal_public_data_mountpath
  opendata_mountpath             = module.public_data_efs_storage.opendata_mountpath
  opendata_paths_list            = var.opendata_paths_list

  azure_blobstore_opendata_container_url             = var.azure_blobstore_opendata_container_url
  azure_blobstore_internal_public_data_container_url = var.azure_blobstore_internal_public_data_container_url
  azure_blobstore_opendata_sas_token                 = var.azure_blobstore_opendata_sas_token
  azure_blobstore_internal_public_data_sas_token     = var.azure_blobstore_internal_public_data_sas_token

  azure_datasync_agent_activation_key_uswest2 = var.azure_datasync_agent_activation_key_uswest2
  azure_datasync_agent_activation_key_useast1 = var.azure_datasync_agent_activation_key_useast1
  azure_nfs_server_hostname                   = var.azure_nfs_server_hostname
  azure_nfs_opendata_path                     = var.azure_nfs_opendata_path
  azure_nfs_internal_public_data_path         = var.azure_nfs_internal_public_data_path
  azure_sync_enabled                          = var.azure_launch_system_enabled

  datasync_target_account                = var.datasync_target_account
  destination_entitycore_internal_bucket = var.destination_entitycore_internal_bucket


  providers = {
    aws           = aws
    aws.uswest2   = aws.uswest2
    awscc.uswest2 = awscc.uswest2
  }
}

module "launch_system" {
  source = "./launch_system"

  providers = {
    aws = aws.launch-system
  }

  aws_region               = local.aws_region
  vpc_id                   = local.vpc_id
  account_id               = local.account_id
  private_alb_listener_arn = local.private_alb_https_listener_arn
  internet_access_route_id = local.route_table_private_subnets_id
  vpc_cidr_block           = local.vpc_cidr_block

  allowed_source_ip_cidr_blocks = concat(
    module.obi_one_v2.subnet_cidr_blocks,
    module.launch_system.executor_subnet_cidr_blocks,
    module.launch_system.orchestrator_subnet_cidr_blocks,
    [module.launch_system.pcs_subnet_cidr_block],
    ["${module.bastion_host.bastion_instance_private_ip}/32"],
    var.azure_launch_system_enabled ? [
      var.launch_system_aca_in_azure_cidr_block,
      var.launch_system_batch_in_azure_cidr_block,
    ] : [],
    [var.core_web_app_in_azure_cidr_block],
  )

  azure_compute_cell_enabled = var.azure_launch_system_enabled

  secrets_arn  = local.launch_system_secrets_arn
  cors_origins = local.core_web_app_origins

  launch_system_capability_secrets_arn = local.launch_system_capability_secrets_arn

  deployment_env = local.is_production ? "production" : "staging"

  ec_node_type = "cache.t4g.micro" # for redis

  db_instance_class    = "db.t4g.micro"
  db_allocated_storage = 50

  db_name         = "launch"
  db_username     = "launch"
  obi_backup_plan = "obi_plan"

  api_image_url                                              = local.launch_system_api_image_url
  orchestrator_image_url                                     = local.launch_system_orchestrator_image_url
  default_executor_image_url                                 = local.launch_system_default_executor_image_url
  python_3_12_openmpi5_neuron9_neurodamus_executor_image_url = local.launch_system_neurodamus_image_url
  python_3_12_compiler_cuda_12_8_image_url                   = local.launch_system_cuda_image_url

  api_task_size          = var.launch_system_api_task_size
  executor_task_size     = var.launch_system_executor_task_size
  orchestrator_task_size = var.launch_system_orchestrator_task_size

  orchestrator_num_workers = var.launch_system_orchestrator_num_workers
  queues                   = ["high", "medium", "low"]

  root_path    = "/api/launch-system"
  keycloak_url = "${var.keycloak_sbo_realm_url}/"

  cluster_task_maximum_runtime = 86400

  entitycore_url   = "https://${local.cell_a_primary_domain}/api/entitycore"
  auth_manager_url = "https://${local.cell_a_primary_domain}/api/auth-manager"
  launch_system_api_url = (
    (local.is_staging || local.is_production) ?
    "https://${local.cell_a_primary_domain}/api/launch-system" :
    "https://${var.deployment_env}.cell-a.openbraininstitute.org/api/launch-system"
  )

  local_store_prefix                 = "/data"
  simulation_launch_command          = "/data/scratch/run-simulation-venv/bin/python3 /data/scratch/run_simulation.py"
  emodel_optimisation_launch_command = "source /data/scratch/run-emodel-optimisation-venv/bin/activate && python3 /data/scratch/run_emodel_optimisation.py"

  pcs_ami                            = var.pcs_ami
  pcs_slurm_version                  = var.pcs_slurm_version
  pcs_nat_gateway_id                 = data.terraform_remote_state.common.outputs.nat_gateway_id
  pcs_cidr_block                     = "10.0.36.0/24"
  pcs_fsx_scratch_s3_bucket_name     = "obi-pcs-scratch-fsx-${local.suffix}"
  pcs_large_nodes_max_instance_count = var.pcs_large_nodes_max_instance_count
  pcs_large_instance_type            = var.pcs_large_instance_type
  pcs_large_enable_efa               = var.pcs_large_enable_efa
  pcs_large_alternate_node_types     = [] # no alternates since we are using `hpc7a.96xlarge`

  codeartifact_config = {
    domain       = "openbraininstitute"
    domain_owner = "985539765147"
    repository   = "pypi-prod"
    region       = "us-east-1"
  }

  amazon_linux_ecs_ami_id = data.aws_ami.amazon_linux_2_ecs.id

  public_launch_data_efs_id            = module.public_data_efs_storage.public_launch_data_efs_id
  internal_public_data_access_point_id = module.public_data_efs_storage.internal_public_data_access_point_id
  open_public_data_access_point_id     = module.public_data_efs_storage.open_public_data_access_point_id
  internal_public_data_efs_path        = module.public_data_efs_storage.internal_public_data_mountpath
  open_public_data_efs_path            = module.public_data_efs_storage.opendata_mountpath

  private_data_s3_bucket_name = coalesce(
    var.launch_system_private_data_s3_bucket_name,
    var.entitycore_svc_aws_s3_internal_bucket,
  )
  private_data_s3_prefix = "private/"
}

module "grading_service" {
  source = "./grading_service"

  aws_region               = local.aws_region
  vpc_id                   = local.vpc_id
  vpc_cidr_block           = local.vpc_cidr_block
  private_alb_listener_arn = local.private_alb_https_listener_arn
  internet_access_route_id = local.route_table_private_subnets_id

  private_alb_cidr_a        = data.terraform_remote_state.common.outputs.private_alb_cidr_a
  private_alb_cidr_b        = data.terraform_remote_state.common.outputs.private_alb_cidr_b
  aws_endpoints_subnet_cidr = module.networking.endpoints_subnet_cidr

  docker_image_url = var.grading_service_docker_image_url

  deployment_env = local.is_production ? "production" : "staging"

  base_path   = "/api/grading-service"
  secrets_arn = local.grading_service_secrets_arn

  web_launch_url  = "https://${local.public_primary_domain_in_azure}/app/grading/launch"
  public_base_url = "https://${local.cell_a_primary_domain}"
}

module "dashboards" {
  source = "./dashboards"

  aws_region = local.aws_region

  private_load_balancer_id = local.private_alb_https_listener_arn
  private_load_balancer_target_suffixes = merge(
    {
      "AccountingService"   = module.accounting_svc.private_lb_rule_suffix
      "EntityCoreService"   = module.entitycore_svc.private_lb_rule_suffix
      "KeyCloak"            = module.cs.private_keycloak_lb_rule_suffix
      "SmallScaleSimulator" = module.small_scale_simulator.private_lb_rule_suffix
      "SonataCellService"   = module.cells_svc.private_lb_rule_suffix
      "VLabManager"         = module.virtual_lab_manager.private_arn_suffix
      "ObiOneV2"            = module.obi_one_v2.private_lb_rule_suffix
      "LaunchSystem"        = module.launch_system.private_lb_rule_suffix
      "GradingService"      = module.grading_service.private_lb_rule_suffix
    },
    # Only where the service is deployed (staging and production).
    { for service in module.thumbnail_generation_api : "ThumbnailGenerator" => service.private_lb_rule_suffix },
  )
}


module "ses_user_virtuallab" {
  source = "./ses_user"

  user_name   = "ses-smtp-user.obp.virtuallabs"
  secret_arn  = local.virtual_lab_manager_secrets_arn
  aws_region  = local.aws_region
  ecs_cluster = "virtual_lab_manager_ecs_cluster"
  ecs_service = "virtual_lab_manager_ecs_service"
}

module "temporary_nexus_user" {
  source = "./temporary_user"

  count = local.is_production ? 1 : 0

  user_name = "nexus_reader"
  allow_resource_actions = [
    {
      resources = [
        "arn:aws:s3:::nexus-openscience-production",
        "arn:aws:s3:::nexus-openscience-production/*"
      ],
      allow_actions = [
        "s3:ListBucket",
        "s3:ListBucketVersions",
        "s3:GetObject",
        "s3:GetObjectVersion"
      ]
    }
  ]
}


module "nas_backup_user" {
  source = "./temporary_user"

  count = var.create_nas_backup_user ? 1 : 0

  user_name = "nas_backup"

  allow_resource_actions = [
    {
      resources = [
        for backup_bucket in var.backup_s3_buckets :
        "arn:aws:s3:::${backup_bucket}"
      ]
      allow_actions = [
        "s3:GetBucketLocation",
        "s3:ListBucket"
      ]
    },
    {
      resources = [
        for backup_bucket in var.backup_s3_buckets :
        "arn:aws:s3:::${backup_bucket}/*"
      ]
      allow_actions = [
        "s3:GetObject",
        "s3:GetObjectVersion"
      ]
    },
    {
      resources = ["arn:aws:s3:::*"]
      allow_actions = [
        "s3:ListAllMyBuckets"
      ]
    },
    {
      resources = var.nas_backup_secret_arns
      allow_actions = [
        "secretsmanager:GetSecretValue"
      ]
    },
    {
      resources = var.databases_to_backup_arns
      allow_actions = [
        "rds:DescribeDBInstances"
      ]
    }
  ]

  extra_policies = [var.ssm_readonly_access_policy_arn]
}

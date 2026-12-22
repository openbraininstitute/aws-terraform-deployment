deployment_env                            = "production"
terraform_remote_state_bucket_name        = "obi-tfstate-production"
cell_svc_bucket_name                      = "sbo-cell-svc-perf-test"
nexus_obp_bucket_name                     = "nexus-obp-production"
nexus_ship_bucket_name                    = "nexus-ship-production"
nexus_openscience_bucket_name             = "nexus-openscience-production"
virtual_lab_manager_docker_image_url      = "public.ecr.aws/openbraininstitute/virtual-lab-api:2026.11.04.1"
thumbnail_generation_api_docker_image_url = "public.ecr.aws/openbraininstitute/thumbnail-generation-api:2026.12.03.1"
cell_svc_docker_image_url                 = "public.ecr.aws/openbraininstitute/sonata-cell-position:2026.9.2"
accounting_svc_docker_image_url           = "public.ecr.aws/openbraininstitute/accounting-service:2026.12.1"
jupyterhub_ec2_type                       = "c7i.2xlarge"
teams_delivery_failure_alert_email        = "obi.administrator@openbraininstitute.org"
notebook_service_docker_image_url         = "985539765147.dkr.ecr.us-east-1.amazonaws.com/notebook-service:2026.12.01-2"
notebook_service_bucket_name              = "obi-notebook-service-statistics-prod"
notebook_service_aws_k8s_thread_enabled   = true
notebook_service_azure_k8s_thread_enabled = false
notebook_service_aws_accounting_enabled   = true
notebook_service_azure_accounting_enabled = true
notebook_service_azure_storage_account    = "obijupstorageprod"

keycloak_sbo_realm_url = "https://cell-a.openbraininstitute.org/auth/realms/SBO"
keycloak_url_with_auth = "https://cell-a.openbraininstitute.org/auth/"

neuroagent_typescript_docker_image_url = "985539765147.dkr.ecr.us-east-1.amazonaws.com/neuroagent:neuroagent-ts-v0.5.1"
ml_neuroagent_typescript_bucket_name   = "ml-neuroagent-typescript-production"
ml_typescript_subnet_a_cidr            = "10.0.9.0/24"
ml_typescript_subnet_b_cidr            = "10.0.7.0/24"
grading_service_docker_image_url       = "985539765147.dkr.ecr.us-east-1.amazonaws.com/grading-service:prod"

small_scale_simulator_api_docker_image_url    = "public.ecr.aws/openbraininstitute/single-cell-simulator:api-2026.11.20.1"
small_scale_simulator_worker_docker_image_url = "public.ecr.aws/openbraininstitute/single-cell-simulator:worker-2026.11.20.1"
small_scale_simulator_api_task_size = {
  cpu    = 1024
  memory = 2048
}
small_scale_simulator_daemon_workers = {
  small = {
    task_size = {
      cpu    = 4096
      memory = 8192
    }
    num_workers_per_task = 4
    queues               = ["high", "medium"]
    num_worker_tasks     = 1
    autoscaler = {
      enabled              = true
      max_num_worker_tasks = 10
    }
    capacity_provider_strategy = [
      { capacity_provider = "FARGATE", weight = 100 }
    ]
  }
  large = {
    task_size = {
      cpu    = 16384
      memory = 32768
    }
    num_workers_per_task = 12
    queues               = ["medium", "low"]
    num_worker_tasks     = 1
    capacity_provider_strategy = [
      { capacity_provider = "FARGATE", weight = 100 },
    ]
  }
}

small_scale_simulator_batch_workers = {
  circuit_sim = {
    task_size = {
      cpu    = 8192
      memory = 16384
    }
    num_workers_per_task = 4
    queues               = ["low"]
    max_worker_tasks     = 4
    capacity_provider    = "FARGATE_SPOT"
  }
  "4cpu-16gb" = {
    task_size = {
      cpu    = 4096
      memory = 16384
    }
    num_workers_per_task = 1
    queues               = ["4cpu-16gb"]
    max_worker_tasks     = 2
    capacity_provider    = "FARGATE"
    ephemeral_storage    = 100
    max_idle_time        = 120
  }
}

core_web_app_stripe_publishable_key = "pk_live_51QjjHBKGUR5u3ofL3U1YQwXofi5vIEpo6mOfWOVqBiV6aWy0Gz7y6h1lMos5uzTseL2UExqBMuYq5uwUUWZss5SH00dP35riR3"

virtual_lab_manager_task_size = {
  cpu    = 1024
  memory = 2048
}

multiple_vlabs_allowed_user_id = "a713cff1-d67d-4f3f-9c28-a92fae3ddf30"

keycloak_db_instance_class = "db.t4g.small"

keycloak_container_image_url = "quay.io/keycloak/keycloak:26.7.5"

keycloak_task_size = {
  cpu    = 2048
  memory = 4096
}

coreservices_public_key = "ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAABAQDO8QAh2WZ/WcZnNeojPNhadeodMO2l3PssaUFJWfvEFNzkuo5ci7nxb39M2FH6RyFAfqykV/v89KfDIg9K2ebJQZS+x6Enrqm7+ROmZjCdpYkFm7l2NCoKLus92DaPX6k1Tv5hcI76BqWN4nOKQxzb7ziJxFl5wzLgTwnXZvY33dA3Pu6aimksv071KnQ3hJKk6Omx/l7Hv/D7c0tU8vRCUefzHT3TkRpRgTTq+Wd8S0pGSmMB4drk5PiUzEVczxuIfmYGCWV2va6aT34yuMOw/6y2Cr9guCkyR2FkFm7q0MPw0aKGFBwTT05eiEWBWKQQbqi1qMtSwd6tp4qv6crN SSH key for AWS SBO POC"

hpc_resource_provisioner_data_bucket        = "s3://obi-hpc-data"
infrastructureassets_bucket                 = "s3://sboinfrastructureassets"
hpc_resource_provisioner_containers_bucket  = "s3://sboinfrastructureassets/containers"
hpc_resource_provisioner_scratch_bucket     = "s3://obi-hpc-scratch"
hpc_resource_provisioner_scratch_bucket_arn = "arn:aws:s3:::obi-hpc-scratch"
pcluster_ami_id                             = ""
hpc_av_zone_suffixes                        = ["a"]

entitycore_svc_aws_s3_internal_bucket    = "entitycore-data-production"
entitycore_db_instance_class             = "db.m7g.2xlarge"
entitycore_svc_aws_s3_internal_region    = "us-east-1"
entitycore_svc_aws_s3_open_bucket        = "openbluebrain"
entitycore_svc_aws_s3_open_region        = "us-west-2"
entitycore_svc_s3_bucket_allowed_origins = ["*"]
entitycore_svc_image_url                 = "public.ecr.aws/openbraininstitute/entitycore:2026.12.3"
entitycore_svc_task_size = {
  cpu    = 1024
  memory = 4096
}

obi_one_v2_base_image_url       = "985539765147.dkr.ecr.us-east-1.amazonaws.com/obi-one"
obi_one_v2_tag                  = "2026.12.6"
obi_one_v2_ec2_instance_type    = "t4g.large" # vCPUs: 2, Memory: 8 GiB
obi_one_v2_ec2_root_volume_size = 100         # GiB; holds images, the S3 mount cache and staged circuits
obi_one_v2_ecs_task_size = {
  cpu    = 2048
  memory = 7680
  tmpfs  = 512
}

# CoreWebApp s3 and CloudFront configuration
auth_manager_svc_image_url = "985539765147.dkr.ecr.us-east-1.amazonaws.com/auth-manager:2026.08.05.1"
keycloak_client_uuid       = "5c060da0-5f9f-4a35-b9fd-32c5fafb1aca"
keycloak_client_id         = "core-webapp-cell-b-azure"

# launch-system configuration
launch_system_base_image_url = "985539765147.dkr.ecr.us-east-1.amazonaws.com/launch-system"
launch_system_tag            = "2026.10.10"
launch_system_api_task_size = {
  cpu    = 512
  memory = 1024
}
launch_system_orchestrator_task_size = {
  cpu    = 512
  memory = 1024
}
launch_system_executor_task_size = {
  cpu    = 512
  memory = 1024
}
launch_system_orchestrator_num_workers = 2

opendata_paths_list = "production_opendata_paths.txt"

core_web_app_in_azure_cidr_block = "10.103.1.0/27" # staging azure core web app aca range

# Azure launch-system + Batch: flip to false in a separate PR once approved for prod (INFRA #646)
azure_launch_system_enabled = true

# From https://github.com/openbraininstitute/azure-terraform-deployment/blob/562f3fc/production.tfvars#L25
launch_system_aca_in_azure_cidr_block = "10.121.0.0/16"
# From https://github.com/openbraininstitute/azure-terraform-deployment/blob/0d9b29e/production.tfvars#L30
launch_system_batch_in_azure_cidr_block = "10.123.0.0/16"

azure_blobstore_opendata_container_url             = "https://obibatchstorageprod.blob.core.windows.net/opendata"
azure_blobstore_internal_public_data_container_url = "https://obibatchstorageprod.blob.core.windows.net/publicdata"

azure_nfs_server_hostname           = "obibatchnfsprod.file.core.windows.net"
azure_nfs_opendata_path             = "/obibatchnfsprod/opendata"
azure_nfs_internal_public_data_path = "/obibatchnfsprod/publicdata"

resource_provisioner_container_hash = "1837363b2413d5e7cfd8c7a859ba4b3cd35c685acd4240f70101364aaaeee0b8"
resource_provisioner_container_uri  = "985539765147.dkr.ecr.us-east-1.amazonaws.com/hpc-resource-provisioner:0.5.13.dev8"

pcs_ami                 = "ami-059c93e66810912b5" # neurodamus 4.4.1, libsonata 0.3.0, Slurm 25.05 + 26.05, PCS agent 1.6.0
pcs_large_instance_type = "hpc7a.96xlarge"
pcs_large_enable_efa    = true
pcs_slurm_version       = "26.05"

# HPC On-Demand vCPU quota (L-F7808C92) is 16384 (85 x hpc7a.96xlarge); capped by PCS SMALL cluster (32 nodes) minus small node group (12)
pcs_large_nodes_max_instance_count = 20

datasync_target_account                = "992382665735"
destination_entitycore_internal_bucket = "entitycore-data-staging"

create_nas_backup_user         = true
backup_s3_buckets              = ["entitycore-data-production"]
ssm_readonly_access_policy_arn = "arn:aws:iam::671250183987:policy/obi_SSMBastionUserAccess"
nas_backup_secret_arns         = ["arn:aws:secretsmanager:us-east-1:671250183987:secret:accounting_database_readonly_secret-SaD437"]
databases_to_backup_arns       = ["arn:aws:rds:us-east-1:671250183987:db:accounting", "arn:aws:rds:us-east-1:671250183987:db:auth-manager", "arn:aws:rds:us-east-1:671250183987:db:entitycore", "arn:aws:rds:us-east-1:671250183987:db:keycloak", "arn:aws:rds:us-east-1:671250183987:db:launch-system", "arn:aws:rds:us-east-1:671250183987:db:ml-ts-rds-postgres", "arn:aws:rds:us-east-1:671250183987:db:virtual-lab-manager-db-id"]

# No Bedrock model access/Marketplace subscription in production yet
# (prod-ai#142) - gates both the research_agent module's infra
# (Runtime, IAM, Memory, subnets) and neuroagent-ts's own MCP
# tools/endpoints for it.
research_agent_enabled = false

# --- logbook server: PRODUCTION values ---
# Off until the common secret exists and this account can pull the image.
logbook_enabled           = false
logbook_svc_image_url     = "" # set before enabling
logbook_router_image_url  = "" # set before enabling: the router image of the same version
logbook_svc_desired_count = 1  # one task carries the first months (about 100 pages); raise it once people use it
logbook_svc_max_count     = 4  # a deploy at 4 needs about 116 DB connections, under db.t4g.small's ~190
# Limit: about 190 connections, so deploys work up to 6 tasks. Upgrade: db.m7g.large before running 7+.
logbook_db_instance_class             = "db.t4g.small"
logbook_db_connections_high_threshold = 150               # about 80 % of the 190 connections
logbook_redis_node_type               = "cache.t4g.micro" # 0.5 GB: transient relay messages and small cache keys only
# Must match the PRODUCTION Azure Application Gateway subnets.
azure_appgw_cidr_blocks = ["10.103.1.64/27", "10.103.1.96/27"]

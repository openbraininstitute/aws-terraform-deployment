locals {
  opendata_paths = trim(replace(file("${path.module}/${var.opendata_paths_list}"), "\n", "|"), "|")
}

resource "aws_datasync_location_s3" "internal_source" {
  s3_bucket_arn = "arn:aws:s3:::${var.entitycore_internal_bucket}"
  subdirectory  = "/public"

  s3_config {
    bucket_access_role_arn = aws_iam_role.datasync_s3_role.arn
  }
}

resource "aws_datasync_location_s3" "opendata_source" {
  s3_bucket_arn = "arn:aws:s3:::${var.opendata_bucket}"
  subdirectory  = "/"
  provider      = aws.uswest2

  s3_config {
    bucket_access_role_arn = aws_iam_role.datasync_s3_role.arn
  }
}

resource "aws_datasync_location_s3" "cross_account_internal_destination" {
  count         = var.datasync_target_account == "" ? 0 : 1
  s3_bucket_arn = "arn:aws:s3:::${var.destination_entitycore_internal_bucket}"
  subdirectory  = "/public"

  s3_config {
    bucket_access_role_arn = aws_iam_role.cross_account_datasync_s3_role[0].arn
  }
}

resource "aws_datasync_location_efs" "internal_destination" {
  efs_file_system_arn = var.public_launch_data_efs_arn

  # When recreating, remove subdirectory and uncomment the next two lines
  # See https://github.com/openbraininstitute/prod-platform-architecture/issues/163
  subdirectory = var.internal_public_data_mountpath
  # in_transit_encryption = "TLS1_2"
  # access_point_arn      = aws_efs_access_point.internal_public_data_readonly.arn
  # #############

  ec2_config {
    security_group_arns = [var.public_launch_efs_securitygroup_arn]
    subnet_arn          = "arn:aws:ec2:${var.aws_region}:${var.account_id}:subnet/${var.access_point_subnet_ids[0]}"
  }
}

resource "aws_datasync_task" "internal_s3_to_efs" {
  destination_location_arn = aws_datasync_location_efs.internal_destination.arn
  source_location_arn      = aws_datasync_location_s3.internal_source.arn
  name                     = "s3-to-efs-sync"

  # When recreating, set atime, mtime, uid, gid to NONE
  # See https://github.com/openbraininstitute/prod-platform-architecture/issues/163
  options {
    verify_mode            = "ONLY_FILES_TRANSFERRED"
    preserve_deleted_files = "REMOVE"
    atime                  = "BEST_EFFORT"
    mtime                  = "PRESERVE"
    uid                    = "INT_VALUE"
    gid                    = "INT_VALUE"
    # atime             = "NONE"
    # mtime             = "NONE"
    # uid               = "NONE"
    # gid               = "NONE"
    posix_permissions = "PRESERVE"
    preserve_devices  = "NONE"
    bytes_per_second  = -1 # unlimited
  }

  schedule {
    # apparently you can't have `*` in both day-of-month and day-of-week - one needs to be a ? instead
    # minute | hour | day of month | month | day of week | year
    schedule_expression = "cron(0 0 ? * * *)"
  }
}

resource "aws_datasync_task" "cross_account_internal_to_s3" {
  count                    = var.datasync_target_account == "" ? 0 : 1
  destination_location_arn = aws_datasync_location_s3.cross_account_internal_destination[0].arn
  source_location_arn      = aws_datasync_location_s3.internal_source.arn
  name                     = "cross-account-s3-to-s3-sync"
  task_mode                = "ENHANCED"
  options {
    gid               = "NONE"
    posix_permissions = "NONE"
    uid               = "NONE"
    verify_mode       = "ONLY_FILES_TRANSFERRED"
  }

}

resource "aws_datasync_location_efs" "opendata_destination" {
  efs_file_system_arn = var.public_launch_data_efs_arn

  # When recreating, remove subdirectory and uncomment the next two lines
  # See https://github.com/openbraininstitute/prod-platform-architecture/issues/163
  subdirectory = var.opendata_mountpath
  # in_transit_encryption = "TLS1_2"
  # access_point_arn      = aws_efs_access_point.open_public_data_readonly.arn
  # ###

  ec2_config {
    security_group_arns = [var.public_launch_efs_securitygroup_arn]
    subnet_arn          = "arn:aws:ec2:${var.aws_region}:${var.account_id}:subnet/${var.access_point_subnet_ids[0]}"
  }
}

resource "aws_datasync_task" "opendata_s3_to_efs" {
  destination_location_arn = aws_datasync_location_efs.opendata_destination.arn
  source_location_arn      = aws_datasync_location_s3.opendata_source.arn
  includes {
    filter_type = "SIMPLE_PATTERN"
    value       = local.opendata_paths
  }

  provider = aws.uswest2

  name = "opendata-s3-to-efs-sync"

  # When recreating, set atime, mtime, uid, gid to NONE
  # See https://github.com/openbraininstitute/prod-platform-architecture/issues/163
  options {
    verify_mode            = "ONLY_FILES_TRANSFERRED"
    preserve_deleted_files = "REMOVE"
    atime                  = "BEST_EFFORT"
    mtime                  = "PRESERVE"
    uid                    = "INT_VALUE"
    gid                    = "INT_VALUE"
    # atime             = "NONE"
    # mtime             = "NONE"
    # uid               = "NONE"
    # gid               = "NONE"
    posix_permissions = "PRESERVE"
    preserve_devices  = "NONE"
    bytes_per_second  = -1 # unlimited
  }

  schedule {
    # apparently you can't have `*` in both day-of-month and day-of-week - one needs to be a ? instead
    # minute | hour | day of month | month | day of week | year
    schedule_expression = "cron(0 0 ? * * *)"
  }
}

resource "aws_datasync_task" "opendata_s3_to_azure" {
  count = var.azure_sync_enabled ? 1 : 0

  destination_location_arn = awscc_datasync_location_azure_blob.azure_blobstore_opendata[0].location_arn
  source_location_arn      = aws_datasync_location_s3.opendata_source.arn
  includes {
    filter_type = "SIMPLE_PATTERN"
    value       = local.opendata_paths
  }

  provider = aws.uswest2

  name = "opendata-s3-to-azure-sync"

  options {
    verify_mode            = "ONLY_FILES_TRANSFERRED"
    preserve_deleted_files = "REMOVE"
    atime                  = "BEST_EFFORT"
    mtime                  = "PRESERVE"
    uid                    = "NONE"
    gid                    = "NONE"
    posix_permissions      = "NONE"
    preserve_devices       = "NONE"
    bytes_per_second       = -1 # unlimited
    object_tags            = "NONE"
  }

  task_mode = "ENHANCED"
}

resource "aws_datasync_task" "internal_s3_to_azure" {
  count = var.azure_sync_enabled ? 1 : 0

  destination_location_arn = awscc_datasync_location_azure_blob.azure_blobstore_internal_public_data[0].location_arn
  source_location_arn      = aws_datasync_location_s3.internal_source.arn

  provider = aws.uswest2

  name = "internal-public-data-s3-to-azure-sync"

  options {
    verify_mode            = "ONLY_FILES_TRANSFERRED"
    preserve_deleted_files = "REMOVE"
    atime                  = "BEST_EFFORT"
    mtime                  = "PRESERVE"
    uid                    = "NONE"
    gid                    = "NONE"
    posix_permissions      = "NONE"
    preserve_devices       = "NONE"
    bytes_per_second       = -1 # unlimited
    object_tags            = "NONE"
  }

  task_mode = "ENHANCED"
}

resource "awscc_datasync_location_azure_blob" "azure_blobstore_opendata" {
  count = var.azure_sync_enabled ? 1 : 0


  provider = awscc.uswest2

  azure_access_tier        = "HOT"
  azure_blob_container_url = var.azure_blobstore_opendata_container_url
  azure_blob_sas_configuration = {
    # When updating the token, delete the Task(s) that use(s) this Location as well as the Location - the property cannot be edited and terraform doesn't try to delete first
    azure_blob_sas_token = var.azure_blobstore_opendata_sas_token
  }
  azure_blob_type = "BLOCK"
}

resource "awscc_datasync_location_azure_blob" "azure_blobstore_internal_public_data" {
  count = var.azure_sync_enabled ? 1 : 0


  provider = awscc.uswest2

  azure_access_tier        = "HOT"
  azure_blob_container_url = var.azure_blobstore_internal_public_data_container_url
  azure_blob_sas_configuration = {
    # When updating the token, delete the Task(s) that use(s) this Location as well as the Location - the property cannot be edited and terraform doesn't try to delete first
    azure_blob_sas_token = var.azure_blobstore_internal_public_data_sas_token
  }
  azure_blob_type = "BLOCK"
}

resource "aws_datasync_agent" "azure_agent_uswest2" {
  count = var.azure_sync_enabled ? 1 : 0

  name           = "azure-agent"
  activation_key = var.azure_datasync_agent_activation_key_uswest2
  provider       = aws.uswest2
}

resource "aws_datasync_agent" "azure_agent_useast1" {
  count = var.azure_sync_enabled ? 1 : 0

  name           = "azure-agent"
  activation_key = var.azure_datasync_agent_activation_key_useast1
}

resource "aws_datasync_location_nfs" "azure_opendata" {
  count = var.azure_sync_enabled ? 1 : 0

  server_hostname = var.azure_nfs_server_hostname
  subdirectory    = var.azure_nfs_opendata_path

  provider = aws.uswest2

  on_prem_config {
    agent_arns = [aws_datasync_agent.azure_agent_uswest2[0].arn]
  }
}

resource "aws_datasync_location_nfs" "azure_internal_publicdata" {
  count = var.azure_sync_enabled ? 1 : 0

  server_hostname = var.azure_nfs_server_hostname
  subdirectory    = var.azure_nfs_internal_public_data_path

  on_prem_config {
    agent_arns = [aws_datasync_agent.azure_agent_useast1[0].arn]
  }
}

resource "aws_datasync_task" "opendata_s3_to_azure_nfs" {
  count = var.azure_sync_enabled ? 1 : 0

  destination_location_arn = aws_datasync_location_nfs.azure_opendata[0].arn
  source_location_arn      = aws_datasync_location_s3.opendata_source.arn

  provider = aws.uswest2

  includes {
    filter_type = "SIMPLE_PATTERN"
    value       = local.opendata_paths
  }


  name = "opendata-s3-to-azure-nfs-sync"

  options {
    verify_mode            = "ONLY_FILES_TRANSFERRED"
    preserve_deleted_files = "REMOVE"
    atime                  = "BEST_EFFORT"
    mtime                  = "PRESERVE"
    uid                    = "NONE"
    gid                    = "NONE"
    posix_permissions      = "NONE"
    preserve_devices       = "NONE"
    bytes_per_second       = -1 # unlimited
    object_tags            = "NONE"
  }

  task_mode = "BASIC"
}

resource "aws_datasync_task" "internal_s3_to_azure_nfs" {
  count = var.azure_sync_enabled ? 1 : 0

  destination_location_arn = aws_datasync_location_nfs.azure_internal_publicdata[0].arn
  source_location_arn      = aws_datasync_location_s3.internal_source.arn

  name = "internal-public-data-s3-to-azure-nfs-sync"

  options {
    verify_mode            = "ONLY_FILES_TRANSFERRED"
    preserve_deleted_files = "REMOVE"
    atime                  = "BEST_EFFORT"
    mtime                  = "PRESERVE"
    uid                    = "NONE"
    gid                    = "NONE"
    posix_permissions      = "NONE"
    preserve_devices       = "NONE"
    bytes_per_second       = -1 # unlimited
    object_tags            = "NONE"
  }

  task_mode = "BASIC"
}

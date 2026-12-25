# All compute cell definitions in one place

# Hardware of every instance type behind the cell_a executors and PCS partitions, read from AWS
# so the specs launch-system reports to clients (GET /compute-cells) cannot drift.
data "aws_ec2_instance_type" "compute_cell" {
  for_each = toset(concat(
    [local.pcs_small_instance_type, var.pcs_large_instance_type],
    var.pcs_large_alternate_node_types,
    local.executor_cpu_ec2_instance_types,
    local.executor_gpu_instance_types,
  ))

  instance_type = each.value
}

locals {
  slurmrestd_endpoint = [for e in awscc_pcs_cluster.cluster.endpoints : e if e.type == "SLURMRESTD"][0]

  # Optional, informational keys of the compute cell definitions (instance_specs,
  # storage, partition_specs, timelimit): launch-system reports them to clients
  # and older releases ignore them.
  compute_cell_instance_specs = {
    for name, t in data.aws_ec2_instance_type.compute_cell : name => {
      instance_type = name
      vcpus         = t.default_vcpus
      cores         = t.default_cores
      memory        = t.memory_size / 1024 # GiB
      efa           = t.efa_supported
      gpus = [
        for g in t.gpus : {
          manufacturer = g.manufacturer
          name         = g.name
          count        = g.count
          memory       = g.memory_size / 1024 # GiB per GPU
        }
      ]
    }
  }

  # GiB a Slurm job can use on a node: instance memory minus MemSpecLimit, rounded down.
  compute_cell_usable_memory = {
    for name, t in data.aws_ec2_instance_type.compute_cell :
    name => floor((t.memory_size - local.pcs_mem_spec_limit_mib) / 1024 * 100) / 100
  }

  pcs_partition_specs = merge(
    {
      (awscc_pcs_queue.pcs_queue_small.name) = merge(
        local.compute_cell_instance_specs[local.pcs_small_instance_type],
        {
          usable_memory = local.compute_cell_usable_memory[local.pcs_small_instance_type]
          max_instances = local.pcs_small_max_instance_count
        },
      )
      (awscc_pcs_queue.pcs_queue_large.name) = merge(
        local.compute_cell_instance_specs[var.pcs_large_instance_type],
        {
          usable_memory = local.compute_cell_usable_memory[var.pcs_large_instance_type]
          max_instances = var.pcs_large_nodes_max_instance_count
        },
      )
    },
    {
      for k, q in awscc_pcs_queue.pcs_queue_large_fallback : q.name => merge(
        local.compute_cell_instance_specs[local.large_fallback_map[k]],
        {
          usable_memory = local.compute_cell_usable_memory[local.large_fallback_map[k]]
          max_instances = local.pcs_large_fallback_max_instance_count
        },
      )
    },
  )

  executor_cpu_ec2_instance_specs = [
    for t in local.executor_cpu_ec2_instance_types : local.compute_cell_instance_specs[t]
  ]
  executor_gpu_instance_specs = [
    for t in local.executor_gpu_instance_types : local.compute_cell_instance_specs[t]
  ]

  # Seconds. The defaults are the values the orchestrator falls back to today
  # (DEFAULT_ECS_TASK_TIMEOUT and ORCHESTRATOR_CLUSTER_TASK_MAXIMUM_RUNTIME), so declaring them
  # changes no behavior. No max is set: requests stay uncapped.
  machine_executor_timelimit = { default = 600, max = null }
  cluster_timelimit          = { default = var.cluster_task_maximum_runtime, max = null }

  # GiB of host storage shared by the tasks of a CPU host (ECS-on-EC2 and Managed Instances).
  # Not set for Fargate, whose limits launch-system fixes, nor for GPU Managed Instances, whose
  # capacity provider leaves the volume size to AWS.
  executor_cpu_host_storage = {
    default = var.executor_cpu_volume_size_gib
    max     = var.executor_cpu_volume_size_gib
  }

  executor_untrusted_subnet_ids = [
    aws_subnet.untrusted_a.id,
    aws_subnet.untrusted_b.id,
    aws_subnet.untrusted_c.id,
    aws_subnet.untrusted_d.id,
  ]

  all_compute_cell_definitions = {
    cell_a = {
      vendor     = "aws"
      region     = var.aws_region
      account_id = var.account_id

      executors = {
        machine = [
          {
            vcpu_min   = 1
            vcpu_max   = 32
            memory_min = 2
            memory_max = 244
            type       = "machine"
            image_type = "python_3_12_compiler"
            placement = {
              type = "fargate"
            }
            cluster_name    = aws_ecs_cluster.executor.name
            subnets         = local.executor_untrusted_subnet_ids
            security_groups = [aws_security_group.executor.id]
            task_family     = aws_ecs_task_definition.default_executor.family

            timelimit = local.machine_executor_timelimit
          },
          {
            vcpu_min   = 1
            vcpu_max   = 32
            memory_min = 2
            memory_max = 244
            type       = "machine"
            image_type = "python_3_12_inait"
            placement = {
              type = "fargate"
            }
            cluster_name    = aws_ecs_cluster.executor.name
            subnets         = local.executor_untrusted_subnet_ids
            security_groups = [aws_security_group.executor.id]
            task_family     = aws_ecs_task_definition.inait_executor.family

            timelimit = local.machine_executor_timelimit
          },
          {
            vcpu_min   = 1
            vcpu_max   = 32
            memory_min = 2
            memory_max = 244
            type       = "machine"
            image_type = "python_3_12_openmpi5_neuron9_neurodamus"
            placement = {
              type = "fargate"
            }
            cluster_name    = aws_ecs_cluster.executor.name
            subnets         = local.executor_untrusted_subnet_ids
            security_groups = [aws_security_group.executor.id]
            task_family     = aws_ecs_task_definition.python_3_12_openmpi5_neuron9_neurodamus_executor.family

            timelimit = local.machine_executor_timelimit
          },
          # CPU Managed Instances (original path: local-cache hostPath only).
          {
            vcpu_min   = 1
            vcpu_max   = 16
            memory_min = 2
            memory_max = 120
            type       = "machine"
            image_type = "python_3_12_compiler"
            placement = {
              type              = "ecs_managed_instances"
              capacity_provider = aws_ecs_capacity_provider.executor_cpu.name
              network_mode      = "host"
            }
            cluster_name    = aws_ecs_cluster.executor.name
            subnets         = local.executor_untrusted_subnet_ids
            security_groups = [aws_security_group.executor.id]
            task_family     = aws_ecs_task_definition.default_executor_managed.family

            timelimit = local.machine_executor_timelimit
            storage   = local.executor_cpu_host_storage
          },
          {
            vcpu_min   = 1
            vcpu_max   = 16
            memory_min = 2
            memory_max = 120
            type       = "machine"
            image_type = "python_3_12_inait"
            placement = {
              type              = "ecs_managed_instances"
              capacity_provider = aws_ecs_capacity_provider.executor_cpu.name
              network_mode      = "host"
            }
            cluster_name    = aws_ecs_cluster.executor.name
            subnets         = local.executor_untrusted_subnet_ids
            security_groups = [aws_security_group.executor.id]
            task_family     = aws_ecs_task_definition.inait_executor_managed.family

            timelimit = local.machine_executor_timelimit
            storage   = local.executor_cpu_host_storage
          },
          {
            vcpu_min   = 1
            vcpu_max   = 16
            memory_min = 2
            memory_max = 120
            type       = "machine"
            image_type = "python_3_12_openmpi5_neuron9_neurodamus"
            placement = {
              type              = "ecs_managed_instances"
              capacity_provider = aws_ecs_capacity_provider.executor_cpu.name
              network_mode      = "host"
            }
            cluster_name    = aws_ecs_cluster.executor.name
            subnets         = local.executor_untrusted_subnet_ids
            security_groups = [aws_security_group.executor.id]
            task_family     = aws_ecs_task_definition.python_3_12_openmpi5_neuron9_neurodamus_executor_managed.family

            timelimit = local.machine_executor_timelimit
            storage   = local.executor_cpu_host_storage
          },
          # CPU ECS-on-EC2 ASG (additional: premounted EFS + shared/local caches, binpack).
          # Unpinned requests still prefer Fargate when multiple placements exist.
          # memory_max must fit the ASG hosts (m8a/m7a/m6a.4xlarge = 64 GiB minus ~2 GiB
          # agent/OS headroom): managed scaling will not launch a larger type for an oversized
          # task (unlike MI); those jobs stay PROVISIONING. Prefer MI/Fargate for bigger memory.
          # subnets/security_groups are schema-required but unused in host mode (instance SG applies).
          {
            vcpu_min   = 1
            vcpu_max   = 16
            memory_min = 2
            memory_max = 62
            type       = "machine"
            image_type = "python_3_12_compiler"
            placement = {
              type              = "ecs_ec2"
              capacity_provider = aws_ecs_capacity_provider.executor_cpu_ec2.name
              network_mode      = "host"
            }
            cluster_name    = aws_ecs_cluster.executor.name
            subnets         = local.executor_untrusted_subnet_ids
            security_groups = [aws_security_group.executor.id]
            task_family     = aws_ecs_task_definition.default_executor_ec2.family

            timelimit      = local.machine_executor_timelimit
            storage        = local.executor_cpu_host_storage
            instance_specs = local.executor_cpu_ec2_instance_specs
          },
          {
            vcpu_min   = 1
            vcpu_max   = 16
            memory_min = 2
            memory_max = 62
            type       = "machine"
            image_type = "python_3_12_inait"
            placement = {
              type              = "ecs_ec2"
              capacity_provider = aws_ecs_capacity_provider.executor_cpu_ec2.name
              network_mode      = "host"
            }
            cluster_name    = aws_ecs_cluster.executor.name
            subnets         = local.executor_untrusted_subnet_ids
            security_groups = [aws_security_group.executor.id]
            task_family     = aws_ecs_task_definition.inait_executor_ec2.family

            timelimit      = local.machine_executor_timelimit
            storage        = local.executor_cpu_host_storage
            instance_specs = local.executor_cpu_ec2_instance_specs
          },
          {
            vcpu_min   = 1
            vcpu_max   = 16
            memory_min = 2
            memory_max = 62
            type       = "machine"
            image_type = "python_3_12_openmpi5_neuron9_neurodamus"
            placement = {
              type              = "ecs_ec2"
              capacity_provider = aws_ecs_capacity_provider.executor_cpu_ec2.name
              network_mode      = "host"
            }
            cluster_name    = aws_ecs_cluster.executor.name
            subnets         = local.executor_untrusted_subnet_ids
            security_groups = [aws_security_group.executor.id]
            task_family     = aws_ecs_task_definition.python_3_12_openmpi5_neuron9_neurodamus_executor_ec2.family

            timelimit      = local.machine_executor_timelimit
            storage        = local.executor_cpu_host_storage
            instance_specs = local.executor_cpu_ec2_instance_specs
          },
          # GPU Managed Instances.
          {
            vcpu_min   = 16
            vcpu_max   = 16
            memory_min = 64
            memory_max = 64
            type       = "machine"
            image_type = "python_3_12_compiler_cuda_12_8"
            placement = {
              type              = "ecs_managed_instances"
              capacity_provider = aws_ecs_capacity_provider.executor_gpu.name
            }
            cluster_name    = aws_ecs_cluster.executor.name
            subnets         = local.executor_untrusted_subnet_ids
            security_groups = [aws_security_group.executor.id]
            task_family     = aws_ecs_task_definition.python_3_12_compiler_cuda_12_8_executor.family

            timelimit      = local.machine_executor_timelimit
            instance_specs = local.executor_gpu_instance_specs
          },
        ]

        cluster = {
          type                 = "cluster"
          username             = "obiuser"
          uid                  = 4000
          gid                  = 4000
          homedir              = "/data/scratch/obiuser"
          slurm_url            = "http://${local.slurmrestd_endpoint.private_ip_address}:6820/slurm/v0.0.43"
          slurm_accounting_url = "http://${local.slurmrestd_endpoint.private_ip_address}:6820/slurmdb/v0.0.43"
          slurm_secret         = "$${SECRET:SLURM_SECRET}"
          instance_types = {
            small = [awscc_pcs_queue.pcs_queue_small.name]
            large = [awscc_pcs_queue.pcs_queue_large.name]
            #large = concat([awscc_pcs_queue.pcs_queue_large.name],
            #[for k, q in awscc_pcs_queue.pcs_queue_large_fallback : q.name])
          }
          partition_specs = local.pcs_partition_specs
          timelimit       = local.cluster_timelimit
        }
      }
    }

    cell_b = {
      region          = "southcentralus"
      vendor          = "azure"
      subscription_id = "$${SECRET:AZ_SUBSCRIPTION_ID}"
      tenant_id       = "$${SECRET:AZ_TENANT_ID}"
      client_id       = "$${SECRET:AZ_CLIENT_ID}"
      client_secret   = "$${SECRET:AZ_CLIENT_SECRET}"

      executors = {
        machine = [
          {
            vcpu_min       = 1
            vcpu_max       = 4
            memory_min     = 2
            memory_max     = 8
            type           = "machine"
            job_name       = "default-executor"
            resource_group = "launch-system-scus-rg"
            image_type     = "python_3_12_compiler"
          },
          {
            vcpu_min       = 16
            vcpu_max       = 16
            memory_min     = 64
            memory_max     = 64
            type           = "machine"
            job_name       = "ultra-executor"
            resource_group = "launch-system-scus-rg"
            image_type     = "python_3_12_compiler"
          }
        ]

        cluster = {
          type                = "cluster"
          batch_account_url   = "$${SECRET:AZ_BATCH_ACCOUNT_URL}"
          username            = "obiuser"
          upload_blob_sas_url = "$${SECRET:AZ_UPLOAD_BLOB_SAS_URL}"
          instance_types = {
            large = ["large"]
            small = ["small"]
          }
        }
      }
    }
  }

  compute_cell_definitions = {
    for name, cell in local.all_compute_cell_definitions : name => cell
    if name != "cell_b" || var.azure_compute_cell_enabled
  }

  compute_cell_definitions_tmpl = jsonencode(local.compute_cell_definitions)
}

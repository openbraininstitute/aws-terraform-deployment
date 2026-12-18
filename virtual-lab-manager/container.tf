locals {
  container_count = var.ecs_number_of_containers > 0 ? 1 : 0
}

resource "aws_cloudwatch_log_group" "virtual_lab_manager" {
  # TODO check if the logs can be encrypted
  name              = var.log_group_name
  skip_destroy      = false
  retention_in_days = 14

  kms_key_id = null #tfsec:ignore:aws-cloudwatch-log-group-customer-key

  tags = {
    Application = "virtual_lab_manager"
    SBO_Billing = "virtual_lab_manager"
  }
}

resource "aws_ecs_cluster" "virtual_lab_manager" {
  name = "virtual_lab_manager_ecs_cluster"

  tags = {
    Application = "virtual_lab_manager"
    SBO_Billing = "virtual_lab_manager"
  }

  setting {
    name  = "containerInsights"
    value = "disabled" #tfsec:ignore:aws-ecs-enable-container-insight
  }
}

# TODO make more strict
resource "aws_security_group" "virtual_lab_manager_ecs_task" {
  name        = "virtual_lab_manager_ecs_task"
  vpc_id      = var.vpc_id
  description = "Sec group for SBO core webapp"

  tags = {
    Name        = "virtual_lab_manager_secgroup"
    SBO_Billing = "virtual_lab_manager"
  }
}

resource "aws_vpc_security_group_ingress_rule" "virtual_lab_manager_allow_port_8000" {
  security_group_id = aws_security_group.virtual_lab_manager_ecs_task.id

  ip_protocol = "tcp"
  from_port   = 8000
  to_port     = 8000
  cidr_ipv4   = var.vpc_cidr_block
  description = "Allow port 8000 http"

  tags = var.virtual_lab_manager_tags
}

resource "aws_vpc_security_group_egress_rule" "virtual_lab_manager_allow_outgoing_tcp" {
  security_group_id = aws_security_group.virtual_lab_manager_ecs_task.id
  # TODO limit to what is needed
  ip_protocol = "tcp"
  from_port   = 0
  to_port     = 65535
  cidr_ipv4   = "0.0.0.0/0"
  description = "Allow all TCP"

  tags = var.virtual_lab_manager_tags
}

resource "aws_vpc_security_group_egress_rule" "virtual_lab_manager_allow_outgoing_udp" {
  security_group_id = aws_security_group.virtual_lab_manager_ecs_task.id
  # TODO limit to what is needed
  ip_protocol = "udp"
  from_port   = 0
  to_port     = 65535
  cidr_ipv4   = "0.0.0.0/0"
  description = "Allow all UDP"

  tags = var.virtual_lab_manager_tags
}

resource "aws_ecs_task_definition" "virtual_lab_manager_ecs_definition" {
  count = local.container_count

  family       = "virtual_lab_manager_task_family"
  network_mode = "awsvpc"

  volume {
    name = "tmp"
  }

  container_definitions = jsonencode([
    {
      cpu                    = var.task_size.cpu
      memory                 = var.task_size.memory
      networkMode            = "awsvpc"
      essential              = true
      image                  = var.virtual_lab_manager_docker_image_url
      name                   = "virtual_lab_manager"
      readonlyRootFilesystem = true
      mountPoints = [
        {
          sourceVolume  = "tmp"
          containerPath = "/tmp"
        }
      ]

      portMappings = [
        {
          hostPort      = 8000
          containerPort = 8000
          protocol      = "tcp"
        }
      ]
      healthcheck = {
        command     = ["CMD-SHELL", "exit 0"] // TODO: add a proper health check.
        interval    = 60
        timeout     = 5
        startPeriod = 30
        retries     = 3
      }
      environment = concat([
        {
          name  = "DEBUG"
          value = "true"
        },
        {
          name  = "BASE_PATH"
          value = var.virtual_lab_manager_base_path
        },
        {
          name  = "KC_SERVER_URI"
          value = var.keycloak_server_url
        },
        {
          name  = "KC_REALM_NAME"
          value = "SBO"
        },
        {
          name  = "KC_USER_NAME"
          value = "master"
        },
        {
          name  = "POSTGRES_HOST"
          value = aws_db_instance.virtual_lab_manager.address
        },
        {
          name  = "POSTGRES_PORT"
          value = "5432"
        },
        {
          name  = "POSTGRES_USER"
          value = var.virtual_lab_manager_postgres_user
        },
        {
          name  = "POSTGRES_DB"
          value = var.virtual_lab_manager_postgres_db
        },
        {
          name  = "DEPLOYMENT_ENV"
          value = var.virtual_lab_manager_depoloyment_env
        },
        {
          name  = "INVITE_EXPIRES_IN_DAYS"
          value = var.virtual_lab_manager_invite_expiration
        },
        {
          name  = "INVITE_LINK_BASE"
          value = var.invite_link
        },
        {
          name  = "MAIL_FROM"
          value = var.mail_from
        },
        {
          name  = "MAIL_SERVER"
          value = var.virtual_lab_manager_mail_server
        },
        {
          name  = "MAIL_PORT"
          value = var.virtual_lab_manager_mail_port
        },
        {
          name  = "MAIL_STARTTLS"
          value = var.virtual_lab_manager_mail_starttls
        },
        {
          name  = "USE_CREDENTIALS"
          value = var.virtual_lab_manager_use_credentials
        },
        {
          name  = "CORS_ORIGINS"
          value = jsonencode(var.cors_origins)
        },
        {
          name  = "VLAB_ADMIN_PATH"
          value = var.virtual_lab_manager_admin_base_path
        },
        {
          name  = "DEPLOYMENT_NAMESPACE"
          value = var.virtual_lab_manager_deployment_namespace
        },
        {
          name  = "ACCOUNTING_BASE_URL"
          value = var.accounting_base_url
        },
        {
          name  = "REDIS_HOST"
          value = aws_elasticache_cluster.vlm_redis_cluster.cache_nodes[0].address
        },
        {
          name  = "REDIS_PORT"
          value = tostring(aws_elasticache_cluster.vlm_redis_cluster.port)
        },
        {
          name  = "STRIPE_DEVICE_NAME"
          value = "Open Brain Institute"
        },
        {
          name  = "ENABLE_DISCOUNT"
          value = "true"
        },
        {
          name  = "DISCOUNT_MONTHLY_ID"
          value = "monthly_promotion_2027"
        },
        {
          name  = "DISCOUNT_YEARLY_ID"
          value = "yearly_promotion_2027"
        },
        {
          name  = "DISCOUNT_END_AT"
          value = "2027-12-31T23:59:59Z"
        },
        {
          name  = "ENABLE_WELCOME_BONUS"
          value = "true"
        },
        {
          name  = "WELCOME_BONUS_CREDITS"
          value = "100"
        },
        {
          name  = "MAX_PROJECTS_PER_VIRTUAL_LAB"
          value = "100"
        },
        {
          name  = "MULTIPLE_VLABS_ALLOWED_USER_ID"
          value = var.multiple_vlabs_allowed_user_id
        },
      ], var.cors_origin_regex != null ? [{ name = "CORS_ORIGIN_REGEX", value = var.cors_origin_regex }] : [])
      secrets = [
        {
          name      = "KC_CLIENT_ID"
          valueFrom = "${var.virtual_lab_manager_secrets_arn}:keycloak_client_id::"
        },
        {
          name      = "KC_CLIENT_SECRET"
          valueFrom = "${var.virtual_lab_manager_secrets_arn}:keycloak_client_secret::"
        },
        {
          name      = "POSTGRES_PASSWORD"
          valueFrom = "${var.virtual_lab_manager_secrets_arn}:database_password::"
        },
        {
          name      = "INVITE_JWT_SECRET"
          valueFrom = "${var.virtual_lab_manager_secrets_arn}:invite_jwt_secret::"
        },
        {
          name      = "INVITE_WEBHOOK_SECRET"
          valueFrom = "${var.virtual_lab_manager_secrets_arn}:invite_webhook_secret::"
        },
        {
          name      = "STRIPE_SECRET_KEY"
          valueFrom = "${var.virtual_lab_manager_secrets_arn}:STRIPE_SECRET_KEY::"
        },
        {
          name      = "TEST_STRIPE_SECRET_KEY"
          valueFrom = "${var.virtual_lab_manager_secrets_arn}:TEST_STRIPE_SECRET_KEY::"
        },
        {
          name      = "STRIPE_WEBHOOK_SECRET"
          valueFrom = "${var.virtual_lab_manager_secrets_arn}:STRIPE_WEBHOOK_SECRET::"
        },
        {
          name      = "MAIL_USERNAME"
          valueFrom = "${var.virtual_lab_manager_secrets_arn}:mail_username::"
        },
        {
          name      = "MAIL_PASSWORD"
          valueFrom = "${var.virtual_lab_manager_secrets_arn}:mail_password::"
        },
        {
          name      = "SENTRY_DSN"
          valueFrom = "${var.virtual_lab_manager_secrets_arn}:SENTRY_DSN::"
        }
      ]
      logConfiguration = {
        logDriver = "awslogs"
        options = {
          awslogs-group         = var.log_group_name
          awslogs-region        = var.aws_region
          awslogs-create-group  = "true"
          awslogs-stream-prefix = "virtual_lab_manager"
        }
      }

      linuxParameters = {
        initProcessEnabled = true
      }
    }
  ])

  cpu                      = var.task_size.cpu
  memory                   = var.task_size.memory
  requires_compatibilities = ["FARGATE"]

  runtime_platform {
    operating_system_family = "LINUX"
    cpu_architecture        = "ARM64"
  }

  execution_role_arn = aws_iam_role.ecs_virtual_lab_manager_task_execution_role[0].arn
  task_role_arn      = aws_iam_role.ecs_virtual_lab_manager_task_role[0].arn

  tags = {
    SBO_Billing = "virtual_lab_manager"
  }
}

resource "aws_ecs_service" "virtual_lab_manager_ecs_service" {
  count = local.container_count

  name            = "virtual_lab_manager_ecs_service"
  cluster         = aws_ecs_cluster.virtual_lab_manager.id
  launch_type     = "FARGATE"
  task_definition = aws_ecs_task_definition.virtual_lab_manager_ecs_definition[0].arn
  desired_count   = var.ecs_number_of_containers

  load_balancer {
    target_group_arn = aws_lb_target_group.virtual_lab_manager_private.arn
    container_name   = "virtual_lab_manager"
    container_port   = 8000
  }

  network_configuration {
    security_groups  = [aws_security_group.virtual_lab_manager_ecs_task.id]
    subnets          = [aws_subnet.virtual_lab_manager_a.id, aws_subnet.virtual_lab_manager_b.id]
    assign_public_ip = false
  }
  depends_on = [
    aws_cloudwatch_log_group.virtual_lab_manager,
    aws_iam_role.ecs_virtual_lab_manager_task_execution_role,
  ]

  force_new_deployment = true

  lifecycle {
    ignore_changes = [desired_count]
  }

  tags = {
    SBO_Billing = "virtual_lab_manager"
  }
  propagate_tags = "SERVICE"
}

resource "aws_iam_role" "ecs_virtual_lab_manager_task_execution_role" {
  count = local.container_count
  name  = "virtual_lab_manager-ecsTaskExecutionRole"

  assume_role_policy = <<-EOT
  {
    "Version": "2012-10-17",
    "Statement": [
      {
        "Action": "sts:AssumeRole",
        "Principal": {
          "Service": "ecs-tasks.amazonaws.com"
        },
        "Effect": "Allow",
        "Sid": ""
      }
    ]
  }
  EOT

  tags = {
    SBO_Billing = "virtual_lab_manager"
  }
}

resource "aws_iam_role_policy_attachment" "ecs_virtual_lab_manager_task_execution_role_policy_attachment" {
  role       = aws_iam_role.ecs_virtual_lab_manager_task_execution_role[0].name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"

  count = local.container_count
}

resource "aws_iam_role" "ecs_virtual_lab_manager_task_role" {
  count = local.container_count
  name  = "virtual_lab_manager-ecsTaskRole"

  assume_role_policy = <<-EOT
  {
    "Version": "2012-10-17",
    "Statement": [
      {
        "Action": "sts:AssumeRole",
        "Principal": {
          "Service": "ecs-tasks.amazonaws.com"
        },
        "Effect": "Allow",
        "Sid": ""
      }
    ]
  }
  EOT

  tags = {
    SBO_Billing = "virtual_lab_manager"
  }
}

resource "aws_iam_policy" "ecsTaskLogs_virtuallab" {
  name        = "ecsTaskLogs-VirtualLab"
  description = "Allows ECS tasks to create log streams and log groups in CloudWatch Logs"

  policy = jsonencode({
    Version = "2012-10-17" #tfsec:ignore:aws-iam-no-policy-wildcards
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "logs:CreateLogStream",
          "logs:CreateLogGroup"
        ]
        Resource = "arn:aws:logs:${var.aws_region}:${var.account_id}:log-group:*"
      }
    ]
  })
}


resource "aws_iam_role_policy_attachment" "ecs_virtual_lab_manager_secrets_access_policy_attachment" {
  role       = aws_iam_role.ecs_virtual_lab_manager_task_execution_role[0].name
  policy_arn = aws_iam_policy.virtual_lab_manager_secrets_access.arn

  count = local.container_count
}

resource "aws_iam_role_policy_attachment" "ecs_virtual_lab_manager_attachment_logs" {
  role       = aws_iam_role.ecs_virtual_lab_manager_task_execution_role[0].name
  policy_arn = aws_iam_policy.ecsTaskLogs_virtuallab.arn

  count = local.container_count
}

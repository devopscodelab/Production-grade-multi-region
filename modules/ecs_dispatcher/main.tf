data "aws_caller_identity" "current" {}

# =============================================================================
# Security Group - ECS tasks (egress only, no inbound)
# =============================================================================
resource "aws_security_group" "ecs" {
  name_prefix = "${var.project_name}-ecs-${var.region}-"
  description = "ECS Fargate tasks - egress only for SNS publishing"
  vpc_id      = var.vpc_id

  egress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
    description = "HTTPS outbound for AWS API calls"
  }

  tags = { Name = "${var.project_name}-ecs-sg-${var.region}" }
}

# =============================================================================
# ECS Cluster
# =============================================================================
resource "aws_ecs_cluster" "main" {
  name = "${var.project_name}-cluster-${var.region}"

  setting {
    name  = "containerInsights"
    value = "disabled"
  }

  tags = { Name = "${var.project_name}-cluster-${var.region}" }
}

# =============================================================================
# IAM – ECS Execution Role (pull image + push logs)
# =============================================================================
resource "aws_iam_role" "ecs_execution" {
  name = "${var.project_name}-ecs-exec-${var.region}"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = "sts:AssumeRole"
      Principal = { Service = "ecs-tasks.amazonaws.com" }
    }]
  })

  tags = { Name = "${var.project_name}-ecs-exec-${var.region}" }
}

resource "aws_iam_role_policy_attachment" "ecs_execution" {
  role       = aws_iam_role.ecs_execution.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

resource "aws_iam_role_policy" "ecs_execution_logs" {
  name = "${var.project_name}-ecs-exec-logs-${var.region}"
  role = aws_iam_role.ecs_execution.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Action = [
        "logs:CreateLogStream",
        "logs:PutLogEvents"
      ]
      Resource = "${aws_cloudwatch_log_group.ecs.arn}:*"
    }]
  })
}

# =============================================================================
# IAM – ECS Task Role (SNS Publish only)
# =============================================================================
resource "aws_iam_role" "ecs_task" {
  name = "${var.project_name}-ecs-task-${var.region}"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = "sts:AssumeRole"
      Principal = { Service = "ecs-tasks.amazonaws.com" }
    }]
  })

  tags = { Name = "${var.project_name}-ecs-task-${var.region}" }
}

resource "aws_iam_role_policy" "ecs_task_sns" {
  name = "${var.project_name}-ecs-task-sns-${var.region}"
  role = aws_iam_role.ecs_task.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid      = "SNSPublishOnly"
      Effect   = "Allow"
      Action   = ["sns:Publish"]
      Resource = var.sns_topic_arn
    }]
  })
}

# =============================================================================
# CloudWatch Log Group
# =============================================================================
resource "aws_cloudwatch_log_group" "ecs" {
  name              = "/ecs/${var.project_name}-${var.region}"
  retention_in_days = 7
}

# =============================================================================
# ECS Task Definition
# =============================================================================
resource "aws_ecs_task_definition" "sns_publisher" {
  family                   = "${var.project_name}-sns-publisher-${var.region}"
  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc"
  cpu                      = "256"
  memory                   = "512"
  execution_role_arn       = aws_iam_role.ecs_execution.arn
  task_role_arn            = aws_iam_role.ecs_task.arn

  container_definitions = jsonencode([{
    name      = "sns-publisher"
    image     = "amazon/aws-cli:latest"
    essential = true

    command = [
      "sns", "publish",
      "--topic-arn", var.sns_topic_arn,
      "--region", "us-east-1",
      "--message", jsonencode({
        email  = var.email
        source = "ECS"
        region = var.region
        repo   = var.repo_url
      })
    ]

    environment = [
      { name = "EMAIL", value = var.email },
      { name = "REGION", value = var.region },
      { name = "REPO_URL", value = var.repo_url },
      { name = "TOPIC_ARN", value = var.sns_topic_arn }
    ]

    logConfiguration = {
      logDriver = "awslogs"
      options = {
        "awslogs-group"         = aws_cloudwatch_log_group.ecs.name
        "awslogs-region"        = var.region
        "awslogs-stream-prefix" = "sns-publisher"
      }
    }
  }])

  tags = { Name = "${var.project_name}-sns-publisher-${var.region}" }
}

# =============================================================================
# Dispatcher Lambda (triggers ECS RunTask)
# =============================================================================
resource "aws_iam_role" "dispatcher_lambda" {
  name = "${var.project_name}-dispatcher-role-${var.region}"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = "sts:AssumeRole"
      Principal = { Service = "lambda.amazonaws.com" }
    }]
  })

  tags = { Name = "${var.project_name}-dispatcher-role-${var.region}" }
}

resource "aws_iam_role_policy" "dispatcher_lambda" {
  name = "${var.project_name}-dispatcher-policy-${var.region}"
  role = aws_iam_role.dispatcher_lambda.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "CloudWatchLogs"
        Effect = "Allow"
        Action = [
          "logs:CreateLogGroup",
          "logs:CreateLogStream",
          "logs:PutLogEvents"
        ]
        Resource = "arn:aws:logs:${var.region}:${data.aws_caller_identity.current.account_id}:log-group:/aws/lambda/${var.project_name}-dispatcher-${var.region}:*"
      },
      {
        Sid      = "ECSRunTask"
        Effect   = "Allow"
        Action   = ["ecs:RunTask"]
        Resource = aws_ecs_task_definition.sns_publisher.arn
      },
      {
        Sid    = "PassRole"
        Effect = "Allow"
        Action = ["iam:PassRole"]
        Resource = [
          aws_iam_role.ecs_execution.arn,
          aws_iam_role.ecs_task.arn
        ]
      }
    ]
  })
}

resource "aws_cloudwatch_log_group" "dispatcher" {
  name              = "/aws/lambda/${var.project_name}-dispatcher-${var.region}"
  retention_in_days = 7
}

data "archive_file" "dispatcher" {
  type        = "zip"
  source_dir  = "${path.module}/src"
  output_path = "${path.module}/dispatcher_${var.region}.zip"
}

resource "aws_lambda_function" "dispatcher" {
  function_name    = "${var.project_name}-dispatcher-${var.region}"
  runtime          = "python3.12"
  handler          = "index.handler"
  role             = aws_iam_role.dispatcher_lambda.arn
  filename         = data.archive_file.dispatcher.output_path
  source_code_hash = data.archive_file.dispatcher.output_base64sha256
  timeout          = 30
  memory_size      = 128

  environment {
    variables = {
      CLUSTER_ARN       = aws_ecs_cluster.main.arn
      TASK_DEF_ARN      = aws_ecs_task_definition.sns_publisher.arn
      SUBNET_IDS        = join(",", var.subnet_ids)
      SECURITY_GROUP_ID = aws_security_group.ecs.id
      REGION            = var.region
    }
  }

  depends_on = [aws_cloudwatch_log_group.dispatcher]

  tags = { Name = "${var.project_name}-dispatcher-${var.region}" }
}

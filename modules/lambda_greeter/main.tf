data "aws_caller_identity" "current" {}

data "archive_file" "greeter" {
  type        = "zip"
  source_dir  = "${path.module}/src"
  output_path = "${path.module}/greeter_${var.region}.zip"
}

resource "aws_iam_role" "greeter" {
  name = "${var.project_name}-greeter-role-${var.region}"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = "sts:AssumeRole"
      Principal = { Service = "lambda.amazonaws.com" }
    }]
  })

  tags = { Name = "${var.project_name}-greeter-role-${var.region}" }
}

resource "aws_iam_role_policy" "greeter" {
  name = "${var.project_name}-greeter-policy-${var.region}"
  role = aws_iam_role.greeter.id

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
        Resource = "arn:aws:logs:${var.region}:${data.aws_caller_identity.current.account_id}:log-group:/aws/lambda/${var.project_name}-greeter-${var.region}:*"
      },
      {
        Sid      = "DynamoDBPutItem"
        Effect   = "Allow"
        Action   = ["dynamodb:PutItem"]
        Resource = var.dynamodb_table_arn
      },
      {
        Sid      = "SNSPublish"
        Effect   = "Allow"
        Action   = ["sns:Publish"]
        Resource = var.sns_topic_arn
      }
    ]
  })
}

resource "aws_cloudwatch_log_group" "greeter" {
  name              = "/aws/lambda/${var.project_name}-greeter-${var.region}"
  retention_in_days = 7
}

resource "aws_lambda_function" "greeter" {
  function_name    = "${var.project_name}-greeter-${var.region}"
  runtime          = "python3.12"
  handler          = "index.handler"
  role             = aws_iam_role.greeter.arn
  filename         = data.archive_file.greeter.output_path
  source_code_hash = data.archive_file.greeter.output_base64sha256
  timeout          = 15
  memory_size      = 128

  environment {
    variables = {
      TABLE_NAME    = var.dynamodb_table_name
      SNS_TOPIC_ARN = var.sns_topic_arn
      REGION        = var.region
      EMAIL         = var.email
      REPO_URL      = var.repo_url
    }
  }

  depends_on = [aws_cloudwatch_log_group.greeter]

  tags = { Name = "${var.project_name}-greeter-${var.region}" }
}

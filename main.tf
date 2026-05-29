terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    archive = {
      source  = "hashicorp/archive"
      version = "~> 2.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

# ─────────────────────────────────────────────
# SQS Queues
# ─────────────────────────────────────────────

resource "aws_sqs_queue" "dlq" {
  name                       = "moath-assign17-failed-messages"
  message_retention_seconds  = 1209600 # 14 days
  visibility_timeout_seconds = 30

  tags = {
    Assignment = "17"
    Owner      = "moath"
    Purpose    = "DLQ"
  }
}

resource "aws_sqs_queue" "main" {
  name                       = "moath-assign17-main-queue"
  visibility_timeout_seconds = 30
  message_retention_seconds  = 86400 # 1 day

  redrive_policy = jsonencode({
    deadLetterTargetArn = aws_sqs_queue.dlq.arn
    maxReceiveCount     = 3
  })

  tags = {
    Assignment = "17"
    Owner      = "moath"
    Purpose    = "Main"
  }
}

# ─────────────────────────────────────────────
# FIFO Queue Version (Bonus – Deduplication)
# ─────────────────────────────────────────────

resource "aws_sqs_queue" "dlq_fifo" {
  name                        = "moath-assign17-failed-messages.fifo"
  fifo_queue                  = true
  content_based_deduplication = true
  message_retention_seconds   = 1209600
  visibility_timeout_seconds  = 30

  tags = {
    Assignment = "17"
    Owner      = "moath"
    Purpose    = "DLQ-FIFO"
  }
}

resource "aws_sqs_queue" "main_fifo" {
  name                        = "moath-assign17-main-queue.fifo"
  fifo_queue                  = true
  content_based_deduplication = true
  visibility_timeout_seconds  = 30
  message_retention_seconds   = 86400

  redrive_policy = jsonencode({
    deadLetterTargetArn = aws_sqs_queue.dlq_fifo.arn
    maxReceiveCount     = 3
  })

  tags = {
    Assignment = "17"
    Owner      = "moath"
    Purpose    = "Main-FIFO"
  }
}

# ─────────────────────────────────────────────
# SNS Topic for DLQ Alerts
# ─────────────────────────────────────────────

resource "aws_sns_topic" "dlq_alerts" {
  name = "moath-assign17-dlq-failure-alerts"
}

resource "aws_sns_topic_subscription" "email_alert" {
  topic_arn = aws_sns_topic.dlq_alerts.arn
  protocol  = "email"
  endpoint  = var.alert_email
}

# ─────────────────────────────────────────────
# CloudWatch Log Groups
# ─────────────────────────────────────────────

resource "aws_cloudwatch_log_group" "processor_logs" {
  name              = "/aws/lambda/moath-assign17-message-processor"
  retention_in_days = 7
}

resource "aws_cloudwatch_log_group" "dlq_monitor_logs" {
  name              = "/aws/lambda/moath-assign17-dlq-monitor"
  retention_in_days = 7
}

# ─────────────────────────────────────────────
# IAM Role – Message Processor Lambda
# ─────────────────────────────────────────────

resource "aws_iam_role" "processor_role" {
  name = "moath-assign17-message-processor-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action    = "sts:AssumeRole"
      Effect    = "Allow"
      Principal = { Service = "lambda.amazonaws.com" }
    }]
  })
}

resource "aws_iam_role_policy" "processor_policy" {
  name = "moath-assign17-message-processor-policy"
  role = aws_iam_role.processor_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "sqs:ReceiveMessage",
          "sqs:DeleteMessage",
          "sqs:GetQueueAttributes",
          "sqs:ChangeMessageVisibility"
        ]
        Resource = aws_sqs_queue.main.arn
      },
      {
        Effect = "Allow"
        Action = [
          "logs:CreateLogGroup",
          "logs:CreateLogStream",
          "logs:PutLogEvents"
        ]
        Resource = "arn:aws:logs:*:*:*"
      }
    ]
  })
}

# ─────────────────────────────────────────────
# IAM Role – DLQ Monitor Lambda
# ─────────────────────────────────────────────

resource "aws_iam_role" "dlq_monitor_role" {
  name = "moath-assign17-dlq-monitor-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action    = "sts:AssumeRole"
      Effect    = "Allow"
      Principal = { Service = "lambda.amazonaws.com" }
    }]
  })
}

resource "aws_iam_role_policy" "dlq_monitor_policy" {
  name = "moath-assign17-dlq-monitor-policy"
  role = aws_iam_role.dlq_monitor_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "sqs:ReceiveMessage",
          "sqs:DeleteMessage",
          "sqs:GetQueueAttributes",
          "sqs:ChangeMessageVisibility"
        ]
        Resource = aws_sqs_queue.dlq.arn
      },
      {
        Effect   = "Allow"
        Action   = "sns:Publish"
        Resource = aws_sns_topic.dlq_alerts.arn
      },
      {
        Effect = "Allow"
        Action = [
          "logs:CreateLogGroup",
          "logs:CreateLogStream",
          "logs:PutLogEvents"
        ]
        Resource = "arn:aws:logs:*:*:*"
      }
    ]
  })
}

# ─────────────────────────────────────────────
# Lambda ZIP Packages
# ─────────────────────────────────────────────

data "archive_file" "processor_zip" {
  type        = "zip"
  source_file = "${path.module}/lambda/processor/handler.py"
  output_path = "${path.module}/lambda/processor.zip"
}

data "archive_file" "dlq_monitor_zip" {
  type        = "zip"
  source_file = "${path.module}/lambda/dlq_monitor/handler.py"
  output_path = "${path.module}/lambda/dlq_monitor.zip"
}

# ─────────────────────────────────────────────
# Lambda Functions
# ─────────────────────────────────────────────

resource "aws_lambda_function" "message_processor" {
  function_name    = "moath-assign17-message-processor"
  role             = aws_iam_role.processor_role.arn
  handler          = "handler.handler"
  runtime          = "python3.12"
  filename         = data.archive_file.processor_zip.output_path
  source_code_hash = data.archive_file.processor_zip.output_base64sha256
  timeout          = 30
  memory_size      = 128

  depends_on = [aws_cloudwatch_log_group.processor_logs]

  tags = {
    Assignment = "17"
    Owner      = "moath"
  }
}

resource "aws_lambda_function" "dlq_monitor" {
  function_name    = "moath-assign17-dlq-monitor"
  role             = aws_iam_role.dlq_monitor_role.arn
  handler          = "handler.handler"
  runtime          = "python3.12"
  filename         = data.archive_file.dlq_monitor_zip.output_path
  source_code_hash = data.archive_file.dlq_monitor_zip.output_base64sha256
  timeout          = 30
  memory_size      = 128

  environment {
    variables = {
      SNS_TOPIC_ARN = aws_sns_topic.dlq_alerts.arn
    }
  }

  depends_on = [aws_cloudwatch_log_group.dlq_monitor_logs]

  tags = {
    Assignment = "17"
    Owner      = "moath"
  }
}

# ─────────────────────────────────────────────
# SQS → Lambda Event Source Mappings
# ─────────────────────────────────────────────

resource "aws_lambda_event_source_mapping" "main_to_processor" {
  event_source_arn = aws_sqs_queue.main.arn
  function_name    = aws_lambda_function.message_processor.arn
  batch_size       = 10
  enabled          = true
}

resource "aws_lambda_event_source_mapping" "dlq_to_monitor" {
  event_source_arn = aws_sqs_queue.dlq.arn
  function_name    = aws_lambda_function.dlq_monitor.arn
  batch_size       = 10
  enabled          = true
}

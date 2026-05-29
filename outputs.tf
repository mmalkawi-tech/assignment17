output "main_queue_url" {
  description = "URL of the main SQS queue"
  value       = aws_sqs_queue.main.url
}

output "dlq_url" {
  description = "URL of the Dead Letter Queue"
  value       = aws_sqs_queue.dlq.url
}

output "main_fifo_queue_url" {
  description = "URL of the main FIFO SQS queue"
  value       = aws_sqs_queue.main_fifo.url
}

output "dlq_fifo_url" {
  description = "URL of the FIFO Dead Letter Queue"
  value       = aws_sqs_queue.dlq_fifo.url
}

output "sns_topic_arn" {
  description = "ARN of the SNS alert topic"
  value       = aws_sns_topic.dlq_alerts.arn
}

output "processor_lambda_name" {
  description = "Name of the message processor Lambda"
  value       = aws_lambda_function.message_processor.function_name
}

output "dlq_monitor_lambda_name" {
  description = "Name of the DLQ monitor Lambda"
  value       = aws_lambda_function.dlq_monitor.function_name
}

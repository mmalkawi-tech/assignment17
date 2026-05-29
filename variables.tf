variable "aws_region" {
  description = "AWS region to deploy resources"
  type        = string
  default     = "us-east-1"
}

variable "alert_email" {
  description = "Email address to receive DLQ failure alerts via SNS"
  type        = string
  default     = "moath.malkawi@techconsulting.tech"
}

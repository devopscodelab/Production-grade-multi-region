variable "email" {
  description = "Email address for Cognito test user and SNS payloads"
  type        = string
  default     = "your_email@example.com"
}

variable "repo_url" {
  description = "GitHub repository URL for SNS payloads"
  type        = string
  default     = "https://github.com/{user}/aws-assessment"
}

variable "project_name" {
  description = "Project name used for resource naming and tagging"
  type        = string
  default     = "aws-devops-skill-assessment-feb26"
}

variable "regions" {
  description = "AWS regions to deploy compute stacks"
  type        = list(string)
  default     = ["us-east-1", "eu-west-1"]
}

variable "sns_topic_arn" {
  description = "Unleash live SNS Verification Topic ARN"
  type        = string
  default     = "arn:aws:sns:us-east-1:637226132752:Candidate-Verification-Topic"
}

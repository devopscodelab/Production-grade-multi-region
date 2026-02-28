variable "project_name" {
  type = string
}

variable "region" {
  type = string
}

variable "email" {
  type = string
}

variable "repo_url" {
  type = string
}

variable "sns_topic_arn" {
  type = string
}

variable "vpc_id" {
  type = string
}

variable "subnet_ids" {
  type = list(string)
}

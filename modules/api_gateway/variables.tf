variable "project_name" {
  type = string
}

variable "region" {
  type = string
}

variable "cognito_user_pool_arn" {
  type = string
}

variable "cognito_user_pool_id" {
  type = string
}

variable "cognito_client_id" {
  type = string
}

variable "greeter_lambda_arn" {
  type = string
}

variable "greeter_lambda_name" {
  type = string
}

variable "dispatcher_lambda_arn" {
  type = string
}

variable "dispatcher_lambda_name" {
  type = string
}

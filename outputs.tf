output "api_base_url_us_east_1" {
  description = "API Gateway base URL in us-east-1"
  value       = module.api_gateway_us_east_1.api_base_url
}

output "api_base_url_eu_west_1" {
  description = "API Gateway base URL in eu-west-1"
  value       = module.api_gateway_eu_west_1.api_base_url
}

output "cognito_user_pool_id" {
  description = "Cognito User Pool ID"
  value       = module.cognito.user_pool_id
}

output "cognito_app_client_id" {
  description = "Cognito App Client ID"
  value       = module.cognito.client_id
}

output "test_user_email" {
  description = "Test user email address"
  value       = var.email
}

output "test_user_password" {
  description = "Test user password (auto-generated)"
  value       = random_password.test_user.result
  sensitive   = true
}

output "dynamodb_table_names" {
  description = "DynamoDB table names per region"
  value = {
    "us-east-1" = module.dynamodb_us_east_1.table_name
    "eu-west-1" = module.dynamodb_eu_west_1.table_name
  }
}

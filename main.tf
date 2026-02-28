provider "aws" {
  region = "us-east-1"
  alias  = "us_east_1"

  default_tags {
    tags = {
      Project   = var.project_name
      ManagedBy = "terraform"
    }
  }
}

provider "aws" {
  region = "eu-west-1"
  alias  = "eu_west_1"

  default_tags {
    tags = {
      Project   = var.project_name
      ManagedBy = "terraform"
    }
  }
}

# =============================================================================
# Random password for Cognito test user (local testing only)
# =============================================================================
resource "random_password" "test_user" {
  length           = 16
  special          = true
  override_special = "!@#$%"
  min_upper        = 1
  min_lower        = 1
  min_numeric      = 1
  min_special      = 1
}

# =============================================================================
# Cognito – us-east-1 only
# =============================================================================
module "cognito" {
  source = "./modules/cognito"
  providers = {
    aws = aws.us_east_1
  }

  project_name = var.project_name
  email        = var.email
  password     = random_password.test_user.result
}

# =============================================================================
# us-east-1 Stack
# =============================================================================
module "network_us_east_1" {
  source = "./modules/network"
  providers = {
    aws = aws.us_east_1
  }

  project_name = var.project_name
  region       = "us-east-1"
}

module "dynamodb_us_east_1" {
  source = "./modules/dynamodb"
  providers = {
    aws = aws.us_east_1
  }

  project_name = var.project_name
  region       = "us-east-1"
}

module "lambda_greeter_us_east_1" {
  source = "./modules/lambda_greeter"
  providers = {
    aws = aws.us_east_1
  }

  project_name       = var.project_name
  region             = "us-east-1"
  email              = var.email
  repo_url           = var.repo_url
  sns_topic_arn      = var.sns_topic_arn
  dynamodb_table_name = module.dynamodb_us_east_1.table_name
  dynamodb_table_arn  = module.dynamodb_us_east_1.table_arn
}

module "ecs_dispatcher_us_east_1" {
  source = "./modules/ecs_dispatcher"
  providers = {
    aws = aws.us_east_1
  }

  project_name  = var.project_name
  region        = "us-east-1"
  email         = var.email
  repo_url      = var.repo_url
  sns_topic_arn = var.sns_topic_arn
  vpc_id        = module.network_us_east_1.vpc_id
  subnet_ids    = module.network_us_east_1.public_subnet_ids
}

module "api_gateway_us_east_1" {
  source = "./modules/api_gateway"
  providers = {
    aws = aws.us_east_1
  }

  project_name             = var.project_name
  region                   = "us-east-1"
  cognito_user_pool_arn    = module.cognito.user_pool_arn
  cognito_user_pool_id     = module.cognito.user_pool_id
  cognito_client_id        = module.cognito.client_id
  greeter_lambda_arn       = module.lambda_greeter_us_east_1.function_arn
  greeter_lambda_name      = module.lambda_greeter_us_east_1.function_name
  dispatcher_lambda_arn    = module.ecs_dispatcher_us_east_1.dispatcher_lambda_arn
  dispatcher_lambda_name   = module.ecs_dispatcher_us_east_1.dispatcher_lambda_name
}

# =============================================================================
# eu-west-1 Stack
# =============================================================================
module "network_eu_west_1" {
  source = "./modules/network"
  providers = {
    aws = aws.eu_west_1
  }

  project_name = var.project_name
  region       = "eu-west-1"
}

module "dynamodb_eu_west_1" {
  source = "./modules/dynamodb"
  providers = {
    aws = aws.eu_west_1
  }

  project_name = var.project_name
  region       = "eu-west-1"
}

module "lambda_greeter_eu_west_1" {
  source = "./modules/lambda_greeter"
  providers = {
    aws = aws.eu_west_1
  }

  project_name       = var.project_name
  region             = "eu-west-1"
  email              = var.email
  repo_url           = var.repo_url
  sns_topic_arn      = var.sns_topic_arn
  dynamodb_table_name = module.dynamodb_eu_west_1.table_name
  dynamodb_table_arn  = module.dynamodb_eu_west_1.table_arn
}

module "ecs_dispatcher_eu_west_1" {
  source = "./modules/ecs_dispatcher"
  providers = {
    aws = aws.eu_west_1
  }

  project_name  = var.project_name
  region        = "eu-west-1"
  email         = var.email
  repo_url      = var.repo_url
  sns_topic_arn = var.sns_topic_arn
  vpc_id        = module.network_eu_west_1.vpc_id
  subnet_ids    = module.network_eu_west_1.public_subnet_ids
}

module "api_gateway_eu_west_1" {
  source = "./modules/api_gateway"
  providers = {
    aws = aws.eu_west_1
  }

  project_name             = var.project_name
  region                   = "eu-west-1"
  cognito_user_pool_arn    = module.cognito.user_pool_arn
  cognito_user_pool_id     = module.cognito.user_pool_id
  cognito_client_id        = module.cognito.client_id
  greeter_lambda_arn       = module.lambda_greeter_eu_west_1.function_arn
  greeter_lambda_name      = module.lambda_greeter_eu_west_1.function_name
  dispatcher_lambda_arn    = module.ecs_dispatcher_eu_west_1.dispatcher_lambda_arn
  dispatcher_lambda_name   = module.ecs_dispatcher_eu_west_1.dispatcher_lambda_name
}

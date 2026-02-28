output "cluster_arn" {
  value = aws_ecs_cluster.main.arn
}

output "task_definition_arn" {
  value = aws_ecs_task_definition.sns_publisher.arn
}

output "dispatcher_lambda_arn" {
  value = aws_lambda_function.dispatcher.arn
}

output "dispatcher_lambda_name" {
  value = aws_lambda_function.dispatcher.function_name
}

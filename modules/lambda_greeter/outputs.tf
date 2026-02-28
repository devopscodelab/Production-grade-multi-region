output "function_arn" {
  value = aws_lambda_function.greeter.arn
}

output "function_name" {
  value = aws_lambda_function.greeter.function_name
}

output "invoke_arn" {
  value = aws_lambda_function.greeter.invoke_arn
}

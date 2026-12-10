output "endpoint_name" {
  description = "Name of the serverless SageMaker endpoint"
  value       = module.sagemaker-endpoint.sagemaker_endpoint_name
}

output "endpoint_arn" {
  description = "ARN of the serverless SageMaker endpoint"
  value       = module.sagemaker-endpoint.sagemaker_endpoint_arn
}

output "execution_role_arn" {
  description = "ARN of the least-privilege execution role created by the module"
  value       = module.sagemaker-endpoint.sagemaker_role_arn
}

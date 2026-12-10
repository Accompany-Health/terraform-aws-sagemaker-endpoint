#####################################################################################
# Terraform module examples are meant to show an _example_ on how to use a module
# per use-case. The code below should not be copied directly but referenced in order
# to build your own root module that invokes this module
#####################################################################################
variable "region" {
  type        = string
  description = "AWS region to deploy the resources"
  default     = "us-east-1"
}

variable "model_package_arn" {
  type        = string
  description = "ARN of an Approved model package version (arn:aws:sagemaker:<region>:<account>:model-package/<group>/<version>) to deploy."
}

variable "model_artifact_bucket_name" {
  type        = string
  description = "S3 bucket holding the model package's model.tar.gz, read by the endpoint's execution role."
}

variable "image_repository_arn" {
  type        = string
  description = "ARN of the ECR repository holding the model package's inference image."
}

provider "aws" {
  region = var.region
}

data "aws_caller_identity" "current" {}

locals {
  endpoint_name = "serverless-model-package"
}

module "sagemaker-endpoint" {
  source        = "../.."
  name_prefix   = local.endpoint_name
  endpoint_name = local.endpoint_name

  # Deploy a registered model package version, with extra environment variables
  # for the inference container.
  containers = [{
    model_package_name = var.model_package_arn
    environment = {
      "LOG_LEVEL" = "INFO"
    }
  }]

  # Serverless: no instance_type / initial_instance_count / autoscaling_config.
  production_variant = {
    serverless_config = {
      memory_size_in_mb = 2048
      max_concurrency   = 5
    }
  }

  # A new model package version regenerates the model and endpoint configuration
  # names, so the endpoint is updated in place to serve it.
  name_suffix_keepers = {
    model_package = var.model_package_arn
  }

  # Serverless endpoints do not support network isolation.
  #checkov:skip=CKV_AWS_370:Serverless endpoints do not support network isolation
  enable_network_isolation = false

  # Least-privilege execution role instead of AmazonSageMakerFullAccess.
  attach_sagemaker_full_access_policy = false
  execution_role_policy_statements = [
    {
      sid       = "EcrAuth"
      actions   = ["ecr:GetAuthorizationToken"]
      resources = ["*"]
    },
    {
      sid = "EcrPullInferenceImage"
      actions = [
        "ecr:BatchCheckLayerAvailability",
        "ecr:BatchGetImage",
        "ecr:GetDownloadUrlForLayer",
      ]
      resources = [var.image_repository_arn]
    },
    {
      sid       = "ReadModelArtifacts"
      actions   = ["s3:GetObject"]
      resources = ["arn:aws:s3:::${var.model_artifact_bucket_name}/*"]
    },
    {
      sid = "EndpointLogs"
      actions = [
        "logs:CreateLogGroup",
        "logs:CreateLogStream",
        "logs:DescribeLogStreams",
        "logs:PutLogEvents",
      ]
      resources = [
        "arn:aws:logs:${var.region}:${data.aws_caller_identity.current.account_id}:log-group:/aws/sagemaker/Endpoints/${local.endpoint_name}",
        "arn:aws:logs:${var.region}:${data.aws_caller_identity.current.account_id}:log-group:/aws/sagemaker/Endpoints/${local.endpoint_name}:*",
      ]
    },
  ]
}

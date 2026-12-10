# – VARIABLES –

variable "name_prefix" {
  description = "This value is appended at the beginning of resource names."
  type        = string
  default     = "SGTFendpoint"
}

variable "sg_role_arn" {
  description = "The ARN of the IAM role with permission to access model artifacts and docker images for deployment."
  type        = string
  default     = null
}

variable "endpoint_name" {
  description = "The name of the Amazon SageMaker Endpoint."
  type        = string
  default     = "SGendpoint"
}

variable "tags" {
  description = "Tag the Amazon SageMaker Endpoint resource."
  type        = map(string)
  default     = null
}

variable "enable_network_isolation" {
  description = "Isolates the model container. No inbound or outbound network calls can be made to or from the model container."
  type        = bool
  default     = false
}

variable "containers" {
  description = "Specifies the container definitions for this SageMaker model, consisting of either a single primary container or an inference pipeline of multiple containers."
  type = list(object({
    image_uri          = optional(string)
    model_package_name = optional(string)
    model_data_url     = optional(string)
    mode               = optional(string, "SingleModel")
    environment        = optional(map(string))
    container_hostname = optional(string)
    image_config = optional(object({
      repository_access_mode = string
      repository_auth_config = optional(object({
        repository_credentials_provider_arn = string
      }))
    }))
    inference_specification_name = optional(string)
    model_data_source = optional(object({
      s3_data_type  = string
      s3_uri        = string
      is_compressed = optional(bool)
      accept_eula   = optional(bool)
    }))
    multi_model_config = optional(object({
      model_cache_setting = optional(string)
    }))
  }))
  default = []

  validation {
    condition = alltrue([
      for container in var.containers :
      container.mode == null || contains(["SingleModel", "MultiModel"], container.mode)
    ])
    error_message = "The mode parameter must be either 'SingleModel' or 'MultiModel'."
  }

  validation {
    condition     = length(var.containers) <= 15
    error_message = "The number of containers must not exceed 15."
  }
}

variable "production_variant" {
  description = "Configuration for the production variant of the SageMaker endpoint."
  type = object({
    accelerator_type                                  = optional(string)
    container_startup_health_check_timeout_in_seconds = optional(number)
    core_dump_config = optional(object({
      destination_s3_uri = string
      kms_key_id         = optional(string)
    }))
    enable_ssm_access                      = optional(bool)
    inference_ami_version                  = optional(string)
    initial_instance_count                 = optional(number)
    instance_type                          = optional(string)
    model_data_download_timeout_in_seconds = optional(number)
    variant_name                           = optional(string, "AllTraffic")
    volume_size_in_gb                      = optional(number)
    serverless_config = optional(object({
      memory_size_in_mb       = number
      max_concurrency         = number
      provisioned_concurrency = optional(number)
    }))
  })
  default = ({
    initial_instance_count                 = 1
    instance_type                          = "ml.t2.medium"
    model_data_download_timeout_in_seconds = 900
    variant_name                           = "AllTraffic"
    volume_size_in_gb                      = 30
  })

  validation {
    condition     = (var.production_variant.serverless_config == null) != (var.production_variant.instance_type == null)
    error_message = "Set exactly one of production_variant.instance_type (real-time, instance-backed) or production_variant.serverless_config (serverless)."
  }

  validation {
    condition = var.production_variant.serverless_config == null ? true : alltrue([
      var.production_variant.initial_instance_count == null,
      var.production_variant.accelerator_type == null,
      var.production_variant.volume_size_in_gb == null,
      var.production_variant.inference_ami_version == null,
      var.production_variant.enable_ssm_access == null,
      var.production_variant.core_dump_config == null,
    ])
    error_message = "production_variant.serverless_config cannot be combined with the instance-only settings initial_instance_count, accelerator_type, volume_size_in_gb, inference_ami_version, enable_ssm_access or core_dump_config."
  }

  validation {
    condition = var.production_variant.serverless_config == null ? true : (
      contains([1024, 2048, 3072, 4096, 5120, 6144], var.production_variant.serverless_config.memory_size_in_mb)
    )
    error_message = "production_variant.serverless_config.memory_size_in_mb must be one of 1024, 2048, 3072, 4096, 5120 or 6144."
  }

  validation {
    condition = var.production_variant.serverless_config == null ? true : (
      var.production_variant.serverless_config.max_concurrency >= 1 &&
      var.production_variant.serverless_config.max_concurrency <= 200 &&
      floor(var.production_variant.serverless_config.max_concurrency) == var.production_variant.serverless_config.max_concurrency
    )
    error_message = "production_variant.serverless_config.max_concurrency must be a whole number from 1 to 200."
  }

  validation {
    condition = var.production_variant.serverless_config == null ? true : (
      var.production_variant.serverless_config.provisioned_concurrency == null ? true : (
        var.production_variant.serverless_config.provisioned_concurrency >= 1 &&
        var.production_variant.serverless_config.provisioned_concurrency <= var.production_variant.serverless_config.max_concurrency &&
        floor(var.production_variant.serverless_config.provisioned_concurrency) == var.production_variant.serverless_config.provisioned_concurrency
      )
    )
    error_message = "production_variant.serverless_config.provisioned_concurrency must be a whole number from 1 to max_concurrency."
  }
}

variable "kms_key_arn" {
  description = "Amazon Resource Name (ARN) of a AWS Key Management Service key that Amazon SageMaker uses to encrypt data on the storage volume attached to the ML compute instance that hosts the endpoint."
  type        = string
  default     = null
}

variable "autoscaling_config" {
  description = "Enable autoscaling for the SageMaker Endpoint production variant."
  type = object({
    min_capacity       = optional(number, 1)
    max_capacity       = number
    target_value       = number
    scale_in_cooldown  = optional(number)
    scale_out_cooldown = optional(number)
  })
  default = null
}

variable "attach_sagemaker_full_access_policy" {
  description = "When the module creates the execution role (sg_role_arn is null), attach the AWS managed AmazonSageMakerFullAccess policy to it. Set to false and pass execution_role_policy_statements for a least-privilege role."
  type        = bool
  default     = true
}

variable "execution_role_policy_statements" {
  description = "Additional IAM policy statements for the execution role the module creates (sg_role_arn must be null), added as one inline policy. Use for the AWS access the container itself needs at inference time (e.g. Athena, Glue, S3), and, with attach_sagemaker_full_access_policy = false, for the image pull, model artifact read and CloudWatch Logs access SageMaker needs."
  type = list(object({
    sid       = optional(string)
    effect    = optional(string, "Allow")
    actions   = list(string)
    resources = list(string)
    conditions = optional(list(object({
      test     = string
      variable = string
      values   = list(string)
    })), [])
  }))
  default = []

  validation {
    condition     = alltrue([for s in var.execution_role_policy_statements : contains(["Allow", "Deny"], s.effect)])
    error_message = "Each execution_role_policy_statements effect must be 'Allow' or 'Deny'."
  }
}

variable "name_suffix_keepers" {
  description = "Arbitrary map of values that, when changed, regenerate the random suffix in the model and endpoint configuration names. Set it to what identifies the deployed model (e.g. { model_package = <model package version ARN> }) so a new model version creates a new model and endpoint configuration and updates the endpoint in place. Without it, changing the model replaces the model and configuration under the same names and the endpoint is not updated. Leave null to keep the current suffix."
  type        = map(string)
  default     = null
}

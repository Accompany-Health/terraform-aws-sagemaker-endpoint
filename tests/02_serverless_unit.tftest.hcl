# Plan-only unit tests for serverless endpoints, model packages and the
# execution role inputs. They use mocked providers, so they need no AWS
# credentials and create nothing (Terraform >= 1.7):
#
#   terraform init -backend=false && terraform test -filter=tests/02_serverless_unit.tftest.hcl

mock_provider "aws" {
  mock_data "aws_partition" {
    defaults = {
      partition  = "aws"
      dns_suffix = "amazonaws.com"
    }
  }
  mock_data "aws_iam_policy_document" {
    defaults = {
      json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}"
    }
  }
}

mock_provider "random" {}

variables {
  name_prefix   = "unit"
  endpoint_name = "unit-serverless"
  containers = [{
    model_package_name = "arn:aws:sagemaker:us-east-1:111122223333:model-package/unit-group/1"
    environment = {
      "FOO" = "bar"
    }
  }]
  production_variant = {
    serverless_config = {
      memory_size_in_mb = 2048
      max_concurrency   = 5
    }
  }
}

run "serverless_from_model_package" {
  command = plan

  assert {
    condition     = aws_sagemaker_endpoint_configuration.sagemaker_endpoint_config.production_variants[0].serverless_config[0].memory_size_in_mb == 2048
    error_message = "serverless_config.memory_size_in_mb was not passed to the endpoint configuration."
  }

  assert {
    condition     = aws_sagemaker_endpoint_configuration.sagemaker_endpoint_config.production_variants[0].serverless_config[0].max_concurrency == 5
    error_message = "serverless_config.max_concurrency was not passed to the endpoint configuration."
  }

  assert {
    condition     = aws_sagemaker_endpoint_configuration.sagemaker_endpoint_config.production_variants[0].instance_type == null
    error_message = "A serverless variant must not set instance_type."
  }

  assert {
    condition     = aws_sagemaker_model.sagemaker_model.primary_container[0].model_package_name == "arn:aws:sagemaker:us-east-1:111122223333:model-package/unit-group/1"
    error_message = "The model was not created from the model package."
  }

  assert {
    condition     = aws_sagemaker_model.sagemaker_model.primary_container[0].environment["FOO"] == "bar"
    error_message = "Container environment variables were not passed with the model package."
  }

  assert {
    condition     = length(aws_appautoscaling_target.sagemaker_target) == 0
    error_message = "No autoscaling resources are expected for a serverless variant."
  }
}

run "serverless_provisioned_concurrency" {
  command = plan

  variables {
    production_variant = {
      serverless_config = {
        memory_size_in_mb       = 3072
        max_concurrency         = 10
        provisioned_concurrency = 2
      }
    }
  }

  assert {
    condition     = aws_sagemaker_endpoint_configuration.sagemaker_endpoint_config.production_variants[0].serverless_config[0].provisioned_concurrency == 2
    error_message = "serverless_config.provisioned_concurrency was not passed to the endpoint configuration."
  }
}

run "instance_variant_unchanged" {
  command = plan

  variables {
    production_variant = {
      instance_type          = "ml.m5.large"
      initial_instance_count = 1
    }
  }

  assert {
    condition     = length(aws_sagemaker_endpoint_configuration.sagemaker_endpoint_config.production_variants[0].serverless_config) == 0
    error_message = "An instance-backed variant must not get a serverless_config block."
  }

  assert {
    condition     = length(aws_iam_role_policy_attachment.sg_policy_attachment) == 1 && length(aws_iam_role_policy.sg_endpoint_inline) == 0
    error_message = "By default the created role gets AmazonSageMakerFullAccess and no inline policy."
  }
}

run "least_privilege_execution_role" {
  command = plan

  variables {
    attach_sagemaker_full_access_policy = false
    execution_role_policy_statements = [{
      sid       = "AthenaQueries"
      actions   = ["athena:StartQueryExecution"]
      resources = ["arn:aws:athena:us-east-1:111122223333:workgroup/primary"]
    }]
  }

  assert {
    condition     = length(aws_iam_role_policy_attachment.sg_policy_attachment) == 0
    error_message = "AmazonSageMakerFullAccess must not be attached when attach_sagemaker_full_access_policy = false."
  }

  assert {
    condition     = length(aws_iam_role_policy.sg_endpoint_inline) == 1
    error_message = "execution_role_policy_statements must create an inline policy on the created role."
  }
}

run "reject_serverless_with_instance_type" {
  command = plan

  variables {
    production_variant = {
      instance_type = "ml.m5.large"
      serverless_config = {
        memory_size_in_mb = 2048
        max_concurrency   = 5
      }
    }
  }

  expect_failures = [var.production_variant]
}

run "reject_serverless_with_instance_count" {
  command = plan

  variables {
    production_variant = {
      initial_instance_count = 1
      serverless_config = {
        memory_size_in_mb = 2048
        max_concurrency   = 5
      }
    }
  }

  expect_failures = [var.production_variant]
}

run "reject_variant_without_compute" {
  command = plan

  variables {
    production_variant = {
      variant_name = "AllTraffic"
    }
  }

  expect_failures = [var.production_variant]
}

run "reject_invalid_memory_size" {
  command = plan

  variables {
    production_variant = {
      serverless_config = {
        memory_size_in_mb = 1500
        max_concurrency   = 5
      }
    }
  }

  expect_failures = [var.production_variant]
}

run "reject_provisioned_above_max" {
  command = plan

  variables {
    production_variant = {
      serverless_config = {
        memory_size_in_mb       = 2048
        max_concurrency         = 2
        provisioned_concurrency = 3
      }
    }
  }

  expect_failures = [var.production_variant]
}

run "reject_serverless_with_autoscaling" {
  command = plan

  variables {
    autoscaling_config = {
      max_capacity = 2
      target_value = 10
    }
  }

  expect_failures = [aws_sagemaker_endpoint_configuration.sagemaker_endpoint_config]
}

run "reject_serverless_with_network_isolation" {
  command = plan

  variables {
    enable_network_isolation = true
  }

  expect_failures = [aws_sagemaker_endpoint_configuration.sagemaker_endpoint_config]
}

run "reject_inline_statements_with_external_role" {
  command = plan

  variables {
    sg_role_arn = "arn:aws:iam::111122223333:role/existing"
    execution_role_policy_statements = [{
      actions   = ["athena:StartQueryExecution"]
      resources = ["*"]
    }]
  }

  expect_failures = [aws_sagemaker_model.sagemaker_model]
}

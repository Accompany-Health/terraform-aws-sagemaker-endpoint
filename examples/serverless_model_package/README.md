<!-- BEGIN_TF_DOCS -->
# Serverless endpoint from a model package

<!-- markdownlint-disable MD024 -->
This sample deploys an Approved SageMaker Model Registry package version to a serverless endpoint.

It shows how to:

- create the model from a model package version ARN (`containers[0].model_package_name`) with extra container `environment` variables;
- use `production_variant.serverless_config` instead of `instance_type` / `initial_instance_count` (and without `autoscaling_config`, which serverless endpoints do not support);
- set `name_suffix_keepers` to the model package ARN, so deploying a new version creates a new model and endpoint configuration and updates the endpoint in place;
- replace the default `AmazonSageMakerFullAccess` attachment with a least-privilege execution role via `attach_sagemaker_full_access_policy = false` and `execution_role_policy_statements`.

Serverless endpoints do not support network isolation, VPC configuration, inference pipelines or multi-model containers; the module rejects those combinations at plan time.

## Prerequisites

- An Approved model package version in a model package group.
- Terraform v1.3 or greater.

## Usage

```bash
terraform init
terraform apply \
  -var model_package_arn=arn:aws:sagemaker:us-east-1:111122223333:model-package/my-group/1 \
  -var model_artifact_bucket_name=my-model-artifacts \
  -var image_repository_arn=arn:aws:ecr:us-east-1:683313688378:repository/sagemaker-scikit-learn
```

## Requirements

| Name | Version |
|------|---------|
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.0.7 |
| <a name="requirement_aws"></a> [aws](#requirement\_aws) | ~>6.0 |
| <a name="requirement_random"></a> [random](#requirement\_random) | >= 3.6.0 |

## Providers

| Name | Version |
|------|---------|
| <a name="provider_aws"></a> [aws](#provider\_aws) | ~>6.0 |

## Modules

| Name | Source | Version |
|------|--------|---------|
| <a name="module_sagemaker-endpoint"></a> [sagemaker-endpoint](#module\_sagemaker-endpoint) | ../.. | n/a |

## Resources

| Name | Type |
|------|------|
| [aws_caller_identity.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/caller_identity) | data source |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_image_repository_arn"></a> [image\_repository\_arn](#input\_image\_repository\_arn) | ARN of the ECR repository holding the model package's inference image. | `string` | n/a | yes |
| <a name="input_model_artifact_bucket_name"></a> [model\_artifact\_bucket\_name](#input\_model\_artifact\_bucket\_name) | S3 bucket holding the model package's model.tar.gz, read by the endpoint's execution role. | `string` | n/a | yes |
| <a name="input_model_package_arn"></a> [model\_package\_arn](#input\_model\_package\_arn) | ARN of an Approved model package version (arn:aws:sagemaker:<region>:<account>:model-package/<group>/<version>) to deploy. | `string` | n/a | yes |
| <a name="input_region"></a> [region](#input\_region) | AWS region to deploy the resources | `string` | `"us-east-1"` | no |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_endpoint_arn"></a> [endpoint\_arn](#output\_endpoint\_arn) | ARN of the serverless SageMaker endpoint |
| <a name="output_endpoint_name"></a> [endpoint\_name](#output\_endpoint\_name) | Name of the serverless SageMaker endpoint |
| <a name="output_execution_role_arn"></a> [execution\_role\_arn](#output\_execution\_role\_arn) | ARN of the least-privilege execution role created by the module |
<!-- END_TF_DOCS -->
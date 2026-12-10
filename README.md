# Terraform Amazon SageMaker Endpoint Module

## What this repo is

Terraform module that provisions a complete AWS SageMaker inference stack: model (from an image and artifacts or a Model Registry package), endpoint configuration (instance-backed or serverless), endpoint, and optional autoscaling. Used by Accompany Health to deploy ML models behind SageMaker endpoints.

## What this owns

SageMaker endpoint infrastructure-as-code: model registration, endpoint configuration, endpoint provisioning, IAM execution roles, and autoscaling policies.

## Related systems

- [Accompany-Health/environments](https://github.com/Accompany-Health/environments) — consumes this module for prod/dev deployments
- [AWS SageMaker](https://docs.aws.amazon.com/sagemaker/latest/dg/whatis.html) — the underlying managed service

## Stack

- Language: HCL (Terraform)
- Providers: AWS (~> 6.0), Random (>= 3.6.0)
- Terraform: >= 1.0.7

## Local Development

See [docs/local-development.md](docs/local-development.md) for setup and run instructions.

## Environment variables

| Variable | Purpose | Where to get it |
|----------|---------|----------------|
| `AWS_PROFILE` | AWS SSO profile for plan/apply | `~/.aws/config` |
| `AWS_REGION` | Target region | Defaults to profile region |

## Where key things live

- Infra resources: `main.tf`
- IAM: `iam.tf`
- Data sources: `data.tf`
- Variables: `variables.tf`
- Outputs: `outputs.tf`
- Tests: `tests/`
- Config: `.config/`

## Deployment

This is a library module — it is not deployed directly. Consumers reference it as a Terraform module source and deploy via their own pipelines.

## Troubleshooting

See [docs/troubleshooting.md](docs/troubleshooting.md) for common problems and solutions.

## Ownership

- Team: Ringmasters (DevOps)
- Slack: #devops
- CODEOWNERS: `@Accompany-Health/ringmasters`

---

<!-- BEGIN_TF_DOCS -->
<!-- markdownlint-disable MD012 -->
This module includes resources to deploy Amazon SageMaker endpoints. It takes care of creating a SageMaker model, SageMaker endpoint configuration, and the SageMaker endpoint.

With Amazon SageMaker, you can start getting predictions, or inferences, from your trained machine learning models. SageMaker provides a broad selection of ML infrastructure and model deployment options to help meet all your ML inference needs. With SageMaker Inference, you can scale your model deployment, manage models more effectively in production, and reduce operational burden.

This module supports the following ways to deploy a model, depending on your use case:

- For persistent, real-time endpoints that make one prediction at a time, use SageMaker real-time hosting services. Real-time inference is ideal for inference workloads where you have real-time, interactive, low latency requirements. You can deploy your model to SageMaker hosting services and get an endpoint that can be used for inference. These endpoints are fully managed and support autoscaling.
- For intermittent or unpredictable traffic that can tolerate cold starts, use SageMaker Serverless Inference. Serverless endpoints scale compute with traffic (down to zero) and you pay only for the time spent processing requests. See [Serverless inference endpoints](#serverless-inference-endpoints).
- For requests with large payload sizes up to 1GB, long processing times, and near real-time latency requirements, use Amazon SageMaker Asynchronous Inference. Amazon SageMaker Asynchronous Inference is a capability in SageMaker that queues incoming requests and processes them asynchronously. This option is ideal for requests with large payload sizes (up to 1GB), long processing times (up to one hour), and near real-time latency requirements. Asynchronous Inference enables you to save on costs by autoscaling the instance count to zero when there are no requests to process, so you only pay when your endpoint is processing requests.

## Model configuration

### Single container

In the event that a single container is sufficient for your inference use-case, you can define a single-container model.

### Inference pipeline

An inference pipeline is an Amazon SageMaker model that is composed of a linear sequence of multiple containers that process requests for inferences on data. See the [AWS documentation](https://docs.aws.amazon.com/sagemaker/latest/dg/inference-pipelines.html) to learn more about SageMaker inference pipelines. To define an inference pipeline, you can provide additional containers for your model.

### Network isolation

If you enable network isolation, the containers can't make any outbound network calls, even to other AWS services such as Amazon Simple Storage Service (S3). Additionally, no AWS credentials are made available to the container runtime environment.

To enable network isolation, set the ***enable\_network\_isolation*** property to true.

### Container images

#### ECR Image

Reference an image available within ECR

### DLC Image

Reference an [AWS Deep Learning Container](https://docs.aws.amazon.com/deep-learning-containers/latest/devguide/what-is-dlc.html) image.

### Model packages

To deploy a version registered in the SageMaker Model Registry, set ***model\_package\_name*** on the container to the model package version ARN (`arn:aws:sagemaker:<region>:<account>:model-package/<group>/<version>`) instead of an image and model artifacts. Container ***environment*** variables are still passed to the container. The version must be Approved.

To roll out a new version, change the ARN and also set ***name\_suffix\_keepers*** to it (e.g. `{ model_package = var.model_package_arn }`). The new suffix gives the replacement model and endpoint configuration new names, so the endpoint is updated in place to the new configuration. Without it, the replacements keep the same names and the endpoint is not updated.

### Model artifacts

If you choose to decouple your model artifacts from your inference code (as is natural given different rates of change between inference code and model artifacts), the artifacts can be specified via the model\_data\_source property of var.containers. The default is to have no model artifacts associated with a model. For instance: model\_data\_source=s3://{bucket\_name}/{key\_name}/model.tar.gz

## Model hosting

Amazon SageMaker provides model hosting services for model deployment. Amazon SageMaker provides an HTTPS endpoint where your machine learning model is available to provide inferences.

### Endpoint configuration

### Endpoint

When this module creates an endpoint, Amazon SageMaker launches the ML compute instances and deploys the model as specified in the configuration. To get inferences from the model, client applications send requests to the Amazon SageMaker Runtime HTTPS endpoint.

#### Real-time inference endpoints

Real-time inference is ideal for inference workloads where you have real-time, interactive, low latency requirements. You can deploy your model to SageMaker AI hosting services and get an endpoint that can be used for inference. These endpoints are fully managed and support autoscaling.

#### Serverless inference endpoints

To create a serverless endpoint, set ***production\_variant.serverless\_config*** (***memory\_size\_in\_mb***: 1024 to 6144 in 1024 MB steps; ***max\_concurrency***: 1 to 200; optional ***provisioned\_concurrency*** up to max\_concurrency to keep that many workers warm) and leave out ***instance\_type***, ***initial\_instance\_count*** and the other instance-only settings. The module validates that exactly one of instance\_type or serverless\_config is set.

Serverless endpoints do not support autoscaling\_config (concurrency is the scaling control), network isolation, VPC configuration, inference pipelines (more than one container), multi-model containers, GPUs or data capture. The module rejects those combinations at plan time. See the [AWS documentation](https://docs.aws.amazon.com/sagemaker/latest/dg/serverless-endpoints.html).

#### Asynchronous inference endpoints

Coming soon

### Execution role

By default the module creates an execution role with the AWS managed AmazonSageMakerFullAccess policy. Alternatively:

- pass an existing role in ***sg\_role\_arn***; or
- keep the created role and add an inline policy with ***execution\_role\_policy\_statements*** (e.g. for Athena, Glue or S3 access the container needs at inference time). Set ***attach\_sagemaker\_full\_access\_policy*** to false to drop AmazonSageMakerFullAccess and grant only these statements; then include the image pull (ECR), model artifact read (S3) and CloudWatch Logs access the endpoint needs.

### AutoScaling

To enable autoscaling on the production variant, use the autoscaling\_config variable. For load testing guidance on determining the maximum requests per second per instance, please see this [documentation](https://docs.aws.amazon.com/sagemaker/latest/dg/endpoint-scaling-loadtest.html).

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
| <a name="provider_random"></a> [random](#provider\_random) | >= 3.6.0 |

## Modules

No modules.

## Resources

| Name | Type |
|------|------|
| [aws_appautoscaling_policy.sagemaker_policy](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/appautoscaling_policy) | resource |
| [aws_appautoscaling_target.sagemaker_target](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/appautoscaling_target) | resource |
| [aws_iam_role.sg_endpoint_role](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role) | resource |
| [aws_iam_role_policy.sg_endpoint_inline](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy) | resource |
| [aws_iam_role_policy_attachment.sg_policy_attachment](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy_attachment) | resource |
| [aws_sagemaker_endpoint.sagemaker_endpoint](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/sagemaker_endpoint) | resource |
| [aws_sagemaker_endpoint_configuration.sagemaker_endpoint_config](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/sagemaker_endpoint_configuration) | resource |
| [aws_sagemaker_model.sagemaker_model](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/sagemaker_model) | resource |
| [random_string.solution_suffix](https://registry.terraform.io/providers/hashicorp/random/latest/docs/resources/string) | resource |
| [aws_iam_policy.sg_full_access](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy) | data source |
| [aws_iam_policy_document.sg_endpoint_inline](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy_document) | data source |
| [aws_iam_policy_document.sg_trust](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy_document) | data source |
| [aws_partition.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/partition) | data source |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_attach_sagemaker_full_access_policy"></a> [attach\_sagemaker\_full\_access\_policy](#input\_attach\_sagemaker\_full\_access\_policy) | When the module creates the execution role (sg\_role\_arn is null), attach the AWS managed AmazonSageMakerFullAccess policy to it. Set to false and pass execution\_role\_policy\_statements for a least-privilege role. | `bool` | `true` | no |
| <a name="input_autoscaling_config"></a> [autoscaling\_config](#input\_autoscaling\_config) | Enable autoscaling for the SageMaker Endpoint production variant. | <pre>object({<br>    min_capacity       = optional(number, 1)<br>    max_capacity       = number<br>    target_value       = number<br>    scale_in_cooldown  = optional(number)<br>    scale_out_cooldown = optional(number)<br>  })</pre> | `null` | no |
| <a name="input_containers"></a> [containers](#input\_containers) | Specifies the container definitions for this SageMaker model, consisting of either a single primary container or an inference pipeline of multiple containers. | <pre>list(object({<br>    image_uri          = optional(string)<br>    model_package_name = optional(string)<br>    model_data_url     = optional(string)<br>    mode               = optional(string, "SingleModel")<br>    environment        = optional(map(string))<br>    container_hostname = optional(string)<br>    image_config = optional(object({<br>      repository_access_mode = string<br>      repository_auth_config = optional(object({<br>        repository_credentials_provider_arn = string<br>      }))<br>    }))<br>    inference_specification_name = optional(string)<br>    model_data_source = optional(object({<br>      s3_data_type  = string<br>      s3_uri        = string<br>      is_compressed = optional(bool)<br>      accept_eula   = optional(bool)<br>    }))<br>    multi_model_config = optional(object({<br>      model_cache_setting = optional(string)<br>    }))<br>  }))</pre> | `[]` | no |
| <a name="input_enable_network_isolation"></a> [enable\_network\_isolation](#input\_enable\_network\_isolation) | Isolates the model container. No inbound or outbound network calls can be made to or from the model container. | `bool` | `false` | no |
| <a name="input_endpoint_name"></a> [endpoint\_name](#input\_endpoint\_name) | The name of the Amazon SageMaker Endpoint. | `string` | `"SGendpoint"` | no |
| <a name="input_execution_role_policy_statements"></a> [execution\_role\_policy\_statements](#input\_execution\_role\_policy\_statements) | Additional IAM policy statements for the execution role the module creates (sg\_role\_arn must be null), added as one inline policy. Use for the AWS access the container itself needs at inference time (e.g. Athena, Glue, S3), and, with attach\_sagemaker\_full\_access\_policy = false, for the image pull, model artifact read and CloudWatch Logs access SageMaker needs. | <pre>list(object({<br>    sid       = optional(string)<br>    effect    = optional(string, "Allow")<br>    actions   = list(string)<br>    resources = list(string)<br>    conditions = optional(list(object({<br>      test     = string<br>      variable = string<br>      values   = list(string)<br>    })), [])<br>  }))</pre> | `[]` | no |
| <a name="input_kms_key_arn"></a> [kms\_key\_arn](#input\_kms\_key\_arn) | Amazon Resource Name (ARN) of a AWS Key Management Service key that Amazon SageMaker uses to encrypt data on the storage volume attached to the ML compute instance that hosts the endpoint. | `string` | `null` | no |
| <a name="input_name_prefix"></a> [name\_prefix](#input\_name\_prefix) | This value is appended at the beginning of resource names. | `string` | `"SGTFendpoint"` | no |
| <a name="input_name_suffix_keepers"></a> [name\_suffix\_keepers](#input\_name\_suffix\_keepers) | Arbitrary map of values that, when changed, regenerate the random suffix in the model and endpoint configuration names. Set it to what identifies the deployed model (e.g. { model\_package = <model package version ARN> }) so a new model version creates a new model and endpoint configuration and updates the endpoint in place. Without it, changing the model replaces the model and configuration under the same names and the endpoint is not updated. Leave null to keep the current suffix. | `map(string)` | `null` | no |
| <a name="input_production_variant"></a> [production\_variant](#input\_production\_variant) | Configuration for the production variant of the SageMaker endpoint. | <pre>object({<br>    accelerator_type                                  = optional(string)<br>    container_startup_health_check_timeout_in_seconds = optional(number)<br>    core_dump_config = optional(object({<br>      destination_s3_uri = string<br>      kms_key_id         = optional(string)<br>    }))<br>    enable_ssm_access                      = optional(bool)<br>    inference_ami_version                  = optional(string)<br>    initial_instance_count                 = optional(number)<br>    instance_type                          = optional(string)<br>    model_data_download_timeout_in_seconds = optional(number)<br>    variant_name                           = optional(string, "AllTraffic")<br>    volume_size_in_gb                      = optional(number)<br>    serverless_config = optional(object({<br>      memory_size_in_mb       = number<br>      max_concurrency         = number<br>      provisioned_concurrency = optional(number)<br>    }))<br>  })</pre> | <pre>{<br>  "initial_instance_count": 1,<br>  "instance_type": "ml.t2.medium",<br>  "model_data_download_timeout_in_seconds": 900,<br>  "variant_name": "AllTraffic",<br>  "volume_size_in_gb": 30<br>}</pre> | no |
| <a name="input_sg_role_arn"></a> [sg\_role\_arn](#input\_sg\_role\_arn) | The ARN of the IAM role with permission to access model artifacts and docker images for deployment. | `string` | `null` | no |
| <a name="input_tags"></a> [tags](#input\_tags) | Tag the Amazon SageMaker Endpoint resource. | `map(string)` | `null` | no |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_sagemaker_endpoint_arn"></a> [sagemaker\_endpoint\_arn](#output\_sagemaker\_endpoint\_arn) | The ARN of the SageMaker endpoint |
| <a name="output_sagemaker_endpoint_config_name"></a> [sagemaker\_endpoint\_config\_name](#output\_sagemaker\_endpoint\_config\_name) | The name of the SageMaker endpoint configuration |
| <a name="output_sagemaker_endpoint_name"></a> [sagemaker\_endpoint\_name](#output\_sagemaker\_endpoint\_name) | The name of the SageMaker endpoint |
| <a name="output_sagemaker_model_name"></a> [sagemaker\_model\_name](#output\_sagemaker\_model\_name) | The name of the SageMaker model |
| <a name="output_sagemaker_role_arn"></a> [sagemaker\_role\_arn](#output\_sagemaker\_role\_arn) | The ARN of the IAM role for the SageMaker endpoint |
<!-- END_TF_DOCS -->
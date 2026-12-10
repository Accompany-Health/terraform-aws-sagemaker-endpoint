# Architecture

## Overview

This Terraform module provisions a complete AWS SageMaker inference stack: model (from an image and artifacts, or a Model Registry package version), endpoint configuration (instance-backed or serverless), endpoint, and optional autoscaling. It is designed to be consumed by other Terraform configurations that need to deploy ML models behind SageMaker endpoints.

## Resource Graph

```
var.containers
var.sg_role_arn (optional)
        │
        ▼
┌──────────────────────────┐
│  aws_iam_role (optional) │──── Only created if sg_role_arn is null
│  aws_iam_policy_attach   │──── AmazonSageMakerFullAccess (opt-out)
│  aws_iam_role_policy     │──── Inline execution_role_policy_statements
└──────────┬───────────────┘
           │
           ▼
┌──────────────────────────┐
│  aws_sagemaker_model     │──── Single container or inference pipeline (up to 15)
└──────────┬───────────────┘
           │
           ▼
┌──────────────────────────────────┐
│  aws_sagemaker_endpoint_config   │──── Production variant (instances or serverless_config), KMS encryption
└──────────┬───────────────────────┘
           │
           ▼
┌──────────────────────────┐
│  aws_sagemaker_endpoint  │──── The live inference endpoint
└──────────┬───────────────┘
           │
           ▼ (optional, when autoscaling_config is set)
┌──────────────────────────────────┐
│  aws_appautoscaling_target       │
│  aws_appautoscaling_policy       │──── Target-tracking on InvocationsPerInstance
└──────────────────────────────────┘
```

## Key Design Decisions

- **Conditional IAM role**: If consumers already have a SageMaker execution role, they pass `sg_role_arn` and no IAM resources are created. Otherwise the module creates a role with `AmazonSageMakerFullAccess`.
- **Single vs. pipeline models**: When `containers` has one element, it uses `primary_container`. When it has multiple, it uses the `container` block to create an inference pipeline.
- **Random suffix**: A 4-character random suffix is appended to model and config names to avoid naming collisions during blue/green deployments. `name_suffix_keepers` regenerates it when the deployed model changes (e.g. a new model package version), so the replacement model and config get new names and the endpoint is updated in place. It defaults to null so existing callers keep their suffix.
- **Serverless or instances**: `production_variant` takes either `instance_type` (with `initial_instance_count`, optional `autoscaling_config`) or `serverless_config`. Variable validations and resource preconditions reject mixing them and the serverless feature exclusions (autoscaling, network isolation, pipelines, multi-model).
- **Execution role permissions**: `execution_role_policy_statements` adds an inline policy to the created role; `attach_sagemaker_full_access_policy = false` drops the managed policy for a least-privilege role. Both default to the previous behaviour.
- **Autoscaling opt-in**: Autoscaling resources are only created when `autoscaling_config` is non-null, using target-tracking on `SageMakerVariantInvocationsPerInstance`.

## File Layout

| File | Responsibility |
|------|---------------|
| `main.tf` | Core resources: model, endpoint config, endpoint, autoscaling |
| `iam.tf` | Conditional IAM role, managed policy attachment and inline policy |
| `data.tf` | Data sources (partition, IAM policy document) and locals |
| `variables.tf` | All input variables |
| `outputs.tf` | Module outputs (endpoint name and ARN, config name, model name, role ARN) |
| `providers.tf` | Required providers and version constraints |
| `tests/` | Terraform test files |

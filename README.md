# terraform-aws-fis-experiment-template

Terraform module for creating AWS Fault Injection Simulator (FIS) experiment templates. Provides a reusable, opinionated interface with mandatory CloudWatch logging, configurable stop conditions, tag management, and safe experiment option defaults.

The module wraps the `aws_fis_experiment_template` resource and delegates input validation to the Terraform AWS provider. IAM role management is handled externally.

## Usage

```hcl
module "fis_experiment" {
  source = "path/to/terraform-aws-fis-experiment-template"

  name        = "my-experiment"
  description = "EC2 instance stop experiment"
  role_arn    = "arn:aws:iam::123456789012:role/fis-role"

  tags = {
    Environment = "development"
    Project     = "chaos-engineering"
  }

  targets = [
    {
      name           = "ec2-instances"
      resource_type  = "aws:ec2:instance"
      selection_mode = "ALL"
      resource_tags = [
        {
          key   = "ChaosTarget"
          value = "true"
        }
      ]
    }
  ]

  actions = [
    {
      name      = "stop-instances"
      action_id = "aws:ec2:stop-instances"
      targets = [
        {
          key   = "Instances"
          value = "ec2-instances"
        }
      ]
    }
  ]

  stop_conditions = [
    {
      source = "aws:cloudwatch:alarm"
      value  = "arn:aws:cloudwatch:us-east-1:123456789012:alarm:high-cpu"
    }
  ]

  cloudwatch_log_group_arn = "arn:aws:logs:us-east-1:123456789012:log-group:/aws/fis/my-experiment"
}
```

## Input Variables

| Name | Type | Required | Default | Description |
|------|------|----------|---------|-------------|
| `name` | `string` | yes | — | Name for the experiment template |
| `description` | `string` | yes | — | Description of the experiment template |
| `role_arn` | `string` | yes | — | IAM role ARN for FIS to assume during experiments |
| `tags` | `map(string)` | yes | — | Tags to apply to the experiment template |
| `targets` | `list(object)` | yes | — | List of target definitions for the experiment template |
| `actions` | `list(object)` | yes | — | List of action definitions for the experiment template |
| `stop_conditions` | `list(object)` | yes | — | List of stop condition definitions for the experiment template |
| `cloudwatch_log_group_arn` | `string` | yes | — | CloudWatch Log Group ARN for experiment logging |
| `log_schema_version` | `number` | no | `2` | Log schema version for experiment logging |
| `s3_log_configuration` | `object` | no | `null` | Optional S3 logging configuration for the experiment template |
| `experiment_options` | `object` | no | `null` | Override experiment options (defaults to single-account targeting and fail on empty targets) |

## Outputs

| Name | Description |
|------|-------------|
| `experiment_template_id` | The ID of the FIS experiment template |
| `experiment_template_arn` | The ARN of the FIS experiment template |
| `experiment_template_name` | The name of the experiment template |
| `experiment_template_description` | The description of the experiment template |
| `experiment_template_role_arn` | The IAM role ARN used by the experiment template |
| `experiment_template_tags` | The tags applied to the experiment template |
| `target_names` | List of target names configured in the experiment template |
| `action_names` | List of action names configured in the experiment template |
| `stop_condition_count` | The number of stop conditions configured |
| `cloudwatch_log_group_arn` | The CloudWatch Log Group ARN used for experiment logging |
| `module_version` | The version of this module |

## Examples

- [Basic EC2 Stop](examples/basic-ec2-stop/) — Basic EC2 instance stop experiment
- [Multi-Action Cascading](examples/multi-action-cascading/) — Multi-action cascading failure with `start_after` chaining
- [Network Latency SSM](examples/network-latency-ssm/) — Network latency injection via SSM
- [Lambda Fault Injection](examples/lambda-fault-injection/) — Lambda fault injection

## Import

To import an existing FIS experiment template into Terraform management:

```bash
terraform import module.fis_experiment_template.aws_fis_experiment_template.main <template-id>
```

## Requirements

| Name | Version |
|------|---------|
| Terraform | >= 1.5.0 |
| AWS Provider | >= 6.7.0 |

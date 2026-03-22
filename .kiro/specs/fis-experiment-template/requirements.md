# Requirements Document

## Introduction

This document defines the requirements for the `terraform-aws-fis-experiment-template` Terraform module. The module creates and manages AWS Fault Injection Simulator (FIS) experiment templates using the `aws_fis_experiment_template` Terraform resource. It enforces operational best practices such as mandatory CloudWatch logging, required stop conditions, and required tags, while delegating input validation to the Terraform AWS provider and IAM role management to external modules.

## Glossary

- **Module**: The `terraform-aws-fis-experiment-template` Terraform module that wraps the `aws_fis_experiment_template` resource.
- **Experiment_Template**: An AWS FIS experiment template resource (`aws_fis_experiment_template`) that defines targets, actions, stop conditions, and logging for chaos engineering experiments.
- **Action**: A fault injection operation (e.g., stopping EC2 instances, injecting API errors) defined within an experiment template.
- **Target**: An AWS resource or set of resources that an action operates on, identified by ARNs, tags, or filters.
- **Stop_Condition**: A condition (CloudWatch alarm or none) that, when triggered, halts a running experiment.
- **Selection_Mode**: The method used to select target resources: `ALL`, `COUNT(n)`, or `PERCENT(n)`.
- **Experiment_Options**: Configuration controlling experiment behavior, including `account_targeting` and `empty_target_resolution_mode`.
- **Log_Configuration**: Settings for experiment logging, including CloudWatch Logs and optional S3 destinations.
- **FIS_Action_ID**: An AWS-defined identifier for a fault injection action (e.g., `aws:ec2:stop-instances`, `aws:fis:wait`).

## Requirements

### Requirement 1: Experiment Template Creation

**User Story:** As a platform engineer, I want to create an AWS FIS experiment template with a name, description, and execution role, so that I can define chaos engineering experiments as infrastructure-as-code.

#### Acceptance Criteria

1. WHEN the Module is applied with valid `name`, `description`, and `role_arn` inputs, THE Module SHALL create an Experiment_Template resource with the specified name, description, and IAM role ARN.
2. THE Module SHALL pass the `role_arn` input directly to the Experiment_Template resource without creating or managing any IAM roles or policies.
3. THE Module SHALL use the `aws_fis_experiment_template` Terraform resource as the sole resource for creating the experiment template.
4. THE Module SHALL delegate all input validation to the Terraform AWS provider and SHALL NOT implement any custom validation blocks on input variables.

### Requirement 2: Target Configuration

**User Story:** As a platform engineer, I want to define one or more targets for my experiment, so that I can specify which AWS resources the fault injection actions operate on.

#### Acceptance Criteria

1. WHEN one or more targets are provided, THE Module SHALL create a `target` block in the Experiment_Template for each entry in the `targets` input list.
2. THE Module SHALL configure each target with the required `name`, `resource_type`, and `selection_mode` attributes.
3. WHEN `resource_arns` are provided for a target, THE Module SHALL include them in the corresponding target block.
4. WHEN `resource_tags` are provided for a target, THE Module SHALL include tag filters in the corresponding target block.
5. WHEN `filters` are provided for a target, THE Module SHALL include resource filters in the corresponding target block.
6. WHEN `parameters` are provided for a target, THE Module SHALL include them in the corresponding target block.

### Requirement 3: Action Configuration

**User Story:** As a platform engineer, I want to define one or more fault injection actions, so that I can specify what disruptions the experiment performs on targeted resources.

#### Acceptance Criteria

1. WHEN one or more actions are provided, THE Module SHALL create an `action` block in the Experiment_Template for each entry in the `actions` input list.
2. THE Module SHALL configure each action with the required `name` and `action_id` attributes.
3. WHEN a `description` is provided for an action, THE Module SHALL include the description in the corresponding action block.
4. WHEN `parameters` are provided for an action, THE Module SHALL include them in the corresponding action block.
5. WHEN `start_after` is provided for an action, THE Module SHALL include the dependency list in the corresponding action block to enable action chaining.
6. WHEN `targets` mappings are provided for an action, THE Module SHALL include the target key-value pairs in the corresponding action block.

### Requirement 4: Stop Condition Configuration

**User Story:** As a platform engineer, I want to define stop conditions for my experiment, so that experiments halt automatically when safety thresholds are breached.

#### Acceptance Criteria

1. WHEN one or more stop conditions are provided, THE Module SHALL create a `stop_condition` block in the Experiment_Template for each entry in the `stop_conditions` input list.
2. THE Module SHALL configure each stop condition with the `source` attribute.
3. WHEN the stop condition `source` is `aws:cloudwatch:alarm`, THE Module SHALL include the `value` attribute containing the CloudWatch alarm ARN.
4. WHEN the stop condition `source` is `none`, THE Module SHALL omit the `value` attribute from the stop condition block.

### Requirement 5: CloudWatch Logging (Mandatory)

**User Story:** As a platform engineer, I want all experiments to log to CloudWatch, so that I have an audit trail and can troubleshoot experiment outcomes.

#### Acceptance Criteria

1. THE Module SHALL configure a `log_configuration` block with a `cloudwatch_logs_configuration` sub-block on every Experiment_Template.
2. THE Module SHALL set the `cloudwatch_log_group_arn` in the log configuration to the value provided in the `cloudwatch_log_group_arn` input.
3. THE Module SHALL set the `log_schema_version` in the log configuration to the value provided in the `log_schema_version` input, defaulting to `2` when not specified.

### Requirement 6: Optional S3 Log Configuration

**User Story:** As a platform engineer, I want to optionally send experiment logs to an S3 bucket, so that I can retain logs long-term for compliance and analysis.

#### Acceptance Criteria

1. WHEN `s3_log_configuration` is provided, THE Module SHALL include an `s3_configuration` sub-block within the `log_configuration` block.
2. WHEN `s3_log_configuration` is provided, THE Module SHALL set the S3 bucket name and prefix from the provided configuration.
3. WHEN `s3_log_configuration` is not provided, THE Module SHALL omit the `s3_configuration` sub-block from the log configuration.

### Requirement 7: Experiment Options with Defaults

**User Story:** As a platform engineer, I want sensible default experiment options that enforce single-account targeting and fail on empty targets, so that experiments behave safely by default.

#### Acceptance Criteria

1. THE Module SHALL configure an `experiment_options` block on the Experiment_Template.
2. THE Module SHALL default `account_targeting` to `single-account` when the `experiment_options` input is not provided.
3. THE Module SHALL default `empty_target_resolution_mode` to `fail` when the `experiment_options` input is not provided.
4. WHEN `experiment_options` is provided, THE Module SHALL use the provided values for `account_targeting` and `empty_target_resolution_mode`.

### Requirement 8: Tag Management

**User Story:** As a platform engineer, I want to apply tags to the experiment template, so that I can manage and identify resources consistently.

#### Acceptance Criteria

1. THE Module SHALL apply all key-value pairs from the `tags` input to the Experiment_Template resource.
2. THE Module SHALL require the `tags` input (no default value) to ensure at least one tag is always provided for resource management.

### Requirement 9: Module Outputs

**User Story:** As a platform engineer, I want the module to expose key attributes of the created experiment template, so that I can reference them in other Terraform configurations.

#### Acceptance Criteria

1. THE Module SHALL output the `experiment_template_id` from the created Experiment_Template resource.
2. THE Module SHALL output the `experiment_template_arn` from the created Experiment_Template resource.
3. THE Module SHALL output the `experiment_template_name` containing the name input value.
4. THE Module SHALL output the `experiment_template_description` containing the description input value.
5. THE Module SHALL output the `experiment_template_role_arn` containing the role ARN input value.
6. THE Module SHALL output the `experiment_template_tags` containing the tags applied to the resource.
7. THE Module SHALL output `target_names` as a list of target names configured in the experiment template.
8. THE Module SHALL output `action_names` as a list of action names configured in the experiment template.
9. THE Module SHALL output `stop_condition_count` as the number of stop conditions configured.
10. THE Module SHALL output `cloudwatch_log_group_arn` containing the CloudWatch Log Group ARN used for logging.
11. THE Module SHALL output `module_version` containing the current version of the module.

### Requirement 10: Module Structure and Provider Configuration

**User Story:** As a platform engineer, I want a standard Terraform module structure with proper provider configuration, so that the module integrates cleanly into existing Terraform workflows.

#### Acceptance Criteria

1. THE Module SHALL consist of `main.tf`, `variables.tf`, `outputs.tf`, and `versions.tf` files at the module root.
2. THE Module SHALL accept a `region` input and configure the AWS provider alias accordingly.
3. THE Module SHALL declare required Terraform and AWS provider version constraints in `versions.tf`.
4. THE Module SHALL NOT include any custom input validation blocks in `variables.tf`.

### Requirement 11: Example Configurations

**User Story:** As a platform engineer, I want example configurations demonstrating common use cases, so that I can quickly adopt the module for typical chaos engineering scenarios.

#### Acceptance Criteria

1. THE Module SHALL include an example for a basic EC2 instance stop experiment in the `examples/` directory.
2. THE Module SHALL include an example for a multi-action experiment with `start_after` dependency chaining (cascading failure scenario) in the `examples/` directory.
3. THE Module SHALL include an example for network latency injection using the `aws:ssm:send-command` action in the `examples/` directory.
4. THE Module SHALL include an example for Lambda fault injection actions in the `examples/` directory.
5. Each example SHALL include a complete, runnable Terraform configuration with all required inputs.

### Requirement 12: Migration Support

**User Story:** As a platform engineer, I want to import existing FIS experiment templates into Terraform management, so that I can adopt the module without recreating resources.

#### Acceptance Criteria

1. THE Module SHALL support importing existing experiment templates via `terraform import module.fis_experiment_template.aws_fis_experiment_template.main <template-id>`.
2. THE Module SHALL document the import command in the module README or examples.

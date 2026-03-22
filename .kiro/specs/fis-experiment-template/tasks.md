# Implementation Plan: terraform-aws-fis-experiment-template

## Overview

Incrementally build the Terraform module starting with version constraints and variables, then the core resource with dynamic blocks, outputs, examples, documentation, and finally tests. Each task builds on the previous, ensuring no orphaned code.

## Tasks

- [x] 1. Create `versions.tf` with Terraform and provider constraints
  - Declare `required_version = ">= 1.5.0"` for Terraform
  - Declare `hashicorp/aws` provider with `version = ">= 6.7.0"`
  - Do not declare a provider block (module inherits from caller)
  - _Requirements: 10.1, 10.3_

- [x] 2. Create `variables.tf` with all input variable declarations
  - [x] 2.1 Declare simple required variables: `name` (string), `description` (string), `role_arn` (string), `tags` (map(string)), `cloudwatch_log_group_arn` (string)
    - All required with no defaults; `tags` must have no default value
    - No validation blocks on any variable
    - _Requirements: 1.1, 1.4, 5.2, 8.2, 10.4_
  - [x] 2.2 Declare complex collection variables: `targets`, `actions`, `stop_conditions`
    - Use the exact type definitions from the design document with `optional()` attributes
    - No validation blocks
    - _Requirements: 2.1, 2.2, 2.3, 2.4, 2.5, 2.6, 3.1, 3.2, 3.3, 3.4, 3.5, 3.6, 4.1, 4.2, 4.3, 4.4, 10.4_
  - [x] 2.3 Declare optional variables: `log_schema_version` (number, default 2), `s3_log_configuration` (object, default null), `experiment_options` (object, default null)
    - Use the exact type definitions from the design document
    - No validation blocks
    - _Requirements: 5.3, 6.1, 6.2, 6.3, 7.1, 7.2, 7.3, 7.4, 10.4_

- [x] 3. Checkpoint - Validate variable declarations
  - Run `terraform validate` on the module root to ensure all variable declarations are syntactically correct
  - Ensure all tests pass, ask the user if questions arise.

- [x] 4. Create `main.tf` with locals, data sources, and the experiment template resource
  - [x] 4.1 Add data sources and locals block
    - Declare `data "aws_caller_identity" "main"` and `data "aws_region" "main"`
    - Define `local.module_version`, `local.tags` (merge with ModuleVersion), `local.targets_map`, `local.actions_map`, `local.stop_conditions_map`, and `local.experiment_options` with safe defaults
    - _Requirements: 8.1, 8.2, 7.2, 7.3, 9.2_
  - [x] 4.2 Add the `aws_fis_experiment_template.main` resource with dynamic target blocks
    - Set `description` and `role_arn` top-level attributes
    - Implement `dynamic "target"` iterating `local.targets_map` with nested dynamic blocks for `resource_tag`, `filter`, and conditional `resource_arns` and `parameters`
    - _Requirements: 1.1, 1.2, 1.3, 2.1, 2.2, 2.3, 2.4, 2.5, 2.6_
  - [x] 4.3 Add dynamic action blocks to the resource
    - Implement `dynamic "action"` iterating `local.actions_map` with nested `dynamic "parameter"` and `dynamic "target"` blocks, plus `start_after` and `description`
    - _Requirements: 3.1, 3.2, 3.3, 3.4, 3.5, 3.6_
  - [x] 4.4 Add dynamic stop_condition blocks to the resource
    - Implement `dynamic "stop_condition"` iterating `local.stop_conditions_map`
    - Conditionally set `value` only when `source != "none"`
    - _Requirements: 4.1, 4.2, 4.3, 4.4_
  - [x] 4.5 Add log_configuration block with mandatory CloudWatch and optional S3
    - Always include `cloudwatch_logs_configuration` with `log_group_arn` and `log_schema_version`
    - Use `dynamic "s3_configuration"` to conditionally include S3 logging when `var.s3_log_configuration != null`
    - _Requirements: 5.1, 5.2, 5.3, 6.1, 6.2, 6.3_
  - [x] 4.6 Add dynamic experiment_options block and tags
    - Implement `dynamic "experiment_options"` using `local.experiment_options`
    - Set `tags = local.tags` on the resource
    - _Requirements: 7.1, 7.2, 7.3, 7.4, 8.1_

- [x] 5. Checkpoint - Validate core module
  - Run `terraform validate` on the module root to ensure the resource definition is syntactically correct
  - Ensure all tests pass, ask the user if questions arise.

- [x] 6. Create `outputs.tf` with all 11 output values
  - Declare all outputs: `experiment_template_id`, `experiment_template_arn` (constructed from data sources), `experiment_template_name`, `experiment_template_description`, `experiment_template_role_arn`, `experiment_template_tags`, `target_names`, `action_names`, `stop_condition_count`, `cloudwatch_log_group_arn`, `module_version`
  - Pass-through outputs reference input variables directly; derived outputs reference locals and computed values
  - _Requirements: 9.1, 9.2, 9.3, 9.4, 9.5, 9.6, 9.7, 9.8, 9.9, 9.10, 9.11_

- [x] 7. Create example configurations
  - [x] 7.1 Create `examples/basic-ec2-stop/main.tf`
    - Complete runnable config: provider block, module call with EC2 stop action, single target by tag, CloudWatch alarm stop condition, CloudWatch log group
    - _Requirements: 11.1, 11.5_
  - [x] 7.2 Create `examples/multi-action-cascading/main.tf`
    - Complete runnable config: multiple actions with `start_after` dependency chaining (e.g., stop instance → wait → start instance), multiple targets
    - _Requirements: 11.2, 11.5_
  - [x] 7.3 Create `examples/network-latency-ssm/main.tf`
    - Complete runnable config: `aws:ssm:send-command` action for network latency injection, SSM document parameters
    - _Requirements: 11.3, 11.5_
  - [x] 7.4 Create `examples/lambda-fault-injection/main.tf`
    - Complete runnable config: Lambda fault injection actions (e.g., `aws:lambda:invocation-add-delay`), Lambda function target
    - _Requirements: 11.4, 11.5_

- [x] 8. Checkpoint - Validate examples
  - Run `terraform validate` on each example directory to ensure all examples are syntactically correct
  - Ensure all tests pass, ask the user if questions arise.

- [x] 9. Create `README.md` with module documentation
  - Include module description, usage example, input variables table, outputs table, examples list, and `terraform import` command syntax
  - _Requirements: 12.1, 12.2_

- [x] 10. Implement tests
  - [x] 10.1 Set up test harness and directory structure
    - Create test directory with chosen test framework (e.g., `tests/` with Terraform test files or Terratest)
    - Configure test helpers for running `terraform plan` and parsing plan JSON output
    - _Requirements: 1.3, 10.1_
  - [ ]* 10.2 Write property test: Target configuration fidelity (Property 1)
    - **Property 1: Target configuration fidelity**
    - Generate random target lists with arbitrary combinations of `resource_arns`, `resource_tags`, `filters`, and `parameters`; verify plan contains one target block per input with matching attributes
    - **Validates: Requirements 2.1, 2.2, 2.3, 2.4, 2.5, 2.6**
  - [ ]* 10.3 Write property test: Action configuration fidelity (Property 2)
    - **Property 2: Action configuration fidelity**
    - Generate random action lists with arbitrary combinations of optional fields; verify plan contains one action block per input with matching attributes
    - **Validates: Requirements 3.1, 3.2, 3.3, 3.4, 3.5, 3.6**
  - [ ]* 10.4 Write property test: Stop condition mapping with conditional value (Property 3)
    - **Property 3: Stop condition mapping with conditional value**
    - Generate random stop conditions mixing `"none"` and `"aws:cloudwatch:alarm"` sources; verify conditional value logic
    - **Validates: Requirements 4.1, 4.2, 4.3, 4.4**
  - [ ]* 10.5 Write property test: Mandatory CloudWatch log configuration (Property 4)
    - **Property 4: Mandatory CloudWatch log configuration**
    - Generate random valid inputs; verify `log_configuration` always present with correct ARN and schema version
    - **Validates: Requirements 5.1, 5.2, 5.3**
  - [ ]* 10.6 Write property test: Conditional S3 log configuration (Property 5)
    - **Property 5: Conditional S3 log configuration**
    - Generate inputs with and without `s3_log_configuration`; verify conditional inclusion/omission of `s3_configuration` block
    - **Validates: Requirements 6.1, 6.2, 6.3**
  - [ ]* 10.7 Write property test: Experiment options override with safe defaults (Property 6)
    - **Property 6: Experiment options override with safe defaults**
    - Generate inputs with and without `experiment_options`; verify defaults and overrides
    - **Validates: Requirements 7.1, 7.2, 7.3, 7.4**
  - [ ]* 10.8 Write property test: Tag merge invariant (Property 7)
    - **Property 7: Tag merge invariant**
    - Generate random tag maps; verify merged tags include all input tags plus `ModuleVersion`
    - **Validates: Requirements 8.1, 8.2**
  - [ ]* 10.9 Write property test: Output pass-through correctness (Property 8)
    - **Property 8: Output pass-through correctness**
    - Generate random name/description/role_arn/log_group_arn; verify outputs match inputs
    - **Validates: Requirements 9.3, 9.4, 9.5, 9.10**
  - [ ]* 10.10 Write property test: Derived output correctness (Property 9)
    - **Property 9: Derived output correctness**
    - Generate random targets/actions/stop_conditions; verify `target_names`, `action_names`, `stop_condition_count`, and `experiment_template_tags` derived correctly
    - **Validates: Requirements 9.6, 9.7, 9.8, 9.9**
  - [ ]* 10.11 Write unit tests for structural checks and edge cases
    - Verify `variables.tf` contains no `validation` blocks
    - Verify `tags` variable has no default
    - Verify experiment_options defaults when input is null
    - Test edge cases: empty `resource_tags`, empty `filters`, single stop condition with `source = "none"`
    - _Requirements: 1.4, 7.2, 7.3, 8.2, 10.4_

- [x] 11. Final checkpoint - Ensure all tests pass
  - Ensure all tests pass, ask the user if questions arise.

## Notes

- Tasks marked with `*` are optional and can be skipped for faster MVP
- Each task references specific requirements for traceability
- Checkpoints ensure incremental validation via `terraform validate`
- Property tests validate universal correctness properties from the design document
- Unit tests validate specific examples, structural constraints, and edge cases
- The module uses HCL (Terraform) throughout; no general-purpose language selection needed for core implementation

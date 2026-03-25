# Requirements Document

## Introduction

This document defines the requirements for creating Terratest-based integration tests for the `terraform-aws-fis-experiment-template` Terraform module. The tests validate that the module correctly creates FIS experiment templates for whitelisted FIS actions across S3, Lambda, DynamoDB, and Network services (excluding transit gateway faults). Tests use fake data for resource references since FIS does not validate action parameters until experiment execution. The real AWS resources created during tests are a KMS key (required for CloudWatch log group encryption) and the CloudWatch log group created by the module itself. The module internally wires the created log group ARN into the experiment template's log configuration, so tests do not need to pass a separate `cloudwatch_log_group_arn` input.

## Glossary

- **Terratest**: A Go library for writing automated tests for infrastructure code, used to validate Terraform modules by running `terraform init`, `plan`, `apply`, and `destroy`.
- **Test_Suite**: The collection of Go test files in `test/terratest/` that exercise the FIS experiment template module.
- **Test_Example**: A Terraform configuration in `test/examples/` that invokes the FIS experiment template module with specific inputs for a test scenario.
- **KMS_Key**: An AWS KMS customer-managed key created as a test fixture, required by the module for CloudWatch log group encryption.
- **Whitelisted_Services**: The set of AWS services approved for FIS fault injection testing: S3, Lambda, DynamoDB, and Network (excluding transit gateway faults).
- **FIS_Action_ID**: An AWS-defined identifier for a fault injection action (e.g., `aws:s3:bucket-pause-replication`, `aws:lambda:invocation-add-delay`).
- **Module**: The `terraform-aws-fis-experiment-template` Terraform module under test.

## Requirements

### Requirement 1: Test Directory Structure

**User Story:** As a developer, I want a well-organized test directory structure, so that Terraform examples and Go test files are separated and easy to maintain.

#### Acceptance Criteria

1. THE Test_Suite SHALL store all Terraform test configurations under the `test/examples/` directory, with each test scenario in its own subdirectory.
2. THE Test_Suite SHALL store all Go test files under the `test/terratest/` directory.
3. THE Test_Suite SHALL follow Go testing conventions, including `_test.go` file suffixes and use of the `testing` package.
4. THE Test_Suite SHALL use the Terratest `terraform` Go package for Terraform operations and the `stretchr/testify` packages (`assert` and/or `require`) for test assertions.

### Requirement 2: KMS Key Test Fixture

**User Story:** As a developer, I want a shared KMS key created for tests, so that the module's mandatory CloudWatch log group encryption requirement is satisfied without creating unnecessary resources.

#### Acceptance Criteria

1. WHEN a test executes, THE Test_Example SHALL create a KMS key resource with a key policy that allows CloudWatch Logs service to use the key for encryption.
2. THE Test_Example SHALL pass the KMS key ARN to the Module via the `cmk_key_arn_log_group` variable.
3. THE Module internally creates the CloudWatch log group and wires its ARN into the experiment template's log configuration; THE Test_Example SHALL NOT pass a separate `cloudwatch_log_group_arn` variable.
4. WHEN a test completes, THE Test_Suite SHALL destroy all created resources including the KMS key using Terratest's deferred `terraform.Destroy`.

### Requirement 3: S3 FIS Action Tests

**User Story:** As a developer, I want to test FIS experiment templates for S3 fault injection actions, so that I can verify the module correctly handles S3-specific action configurations.

#### Acceptance Criteria

1. THE Test_Suite SHALL include a test that creates an experiment template with the `aws:s3:bucket-pause-replication` action.
2. WHEN the S3 action test applies, THE Test_Suite SHALL verify that the experiment template is created successfully by checking the template ID output is non-empty.
3. THE Test_Suite SHALL verify that the action name in the output matches the configured action name.

### Requirement 4: Lambda FIS Action Tests

**User Story:** As a developer, I want to test FIS experiment templates for Lambda fault injection actions, so that I can verify the module correctly handles Lambda-specific action configurations.

#### Acceptance Criteria

1. THE Test_Suite SHALL include a test that creates an experiment template with the `aws:lambda:invocation-add-delay` action.
2. THE Test_Suite SHALL include a test that creates an experiment template with the `aws:lambda:invocation-error` action.
3. THE Test_Suite SHALL include a test that creates an experiment template with the `aws:lambda:invocation-http-integration-response` action.
4. WHEN each Lambda action test applies, THE Test_Suite SHALL verify that the experiment template is created successfully by checking the template ID output is non-empty.
5. THE Test_Suite SHALL verify that the action names in the outputs match the configured action names for each Lambda test.

### Requirement 5: DynamoDB FIS Action Tests

**User Story:** As a developer, I want to test FIS experiment templates for DynamoDB fault injection actions, so that I can verify the module correctly handles DynamoDB-specific action configurations.

#### Acceptance Criteria

1. THE Test_Suite SHALL include a test that creates an experiment template with the `aws:dynamodb:global-table-pause-replication` action.
2. WHEN the DynamoDB action test applies, THE Test_Suite SHALL verify that the experiment template is created successfully by checking the template ID output is non-empty.
3. THE Test_Suite SHALL verify that the action name in the output matches the configured action name.

### Requirement 6: Network FIS Action Tests (Excluding Transit Gateway)

**User Story:** As a developer, I want to test FIS experiment templates for Network fault injection actions excluding transit gateway faults, so that I can verify the module correctly handles network-specific action configurations within the approved scope.

#### Acceptance Criteria

1. THE Test_Suite SHALL include a test that creates an experiment template with the `aws:network:disrupt-connectivity` action.
2. THE Test_Suite SHALL include a test that creates an experiment template with the `aws:network:route-table-disrupt-cross-region-connectivity` action.
3. THE Test_Suite SHALL NOT include a test for the `aws:network:transit-gateway-disrupt-cross-region-connectivity` action.
4. WHEN each Network action test applies, THE Test_Suite SHALL verify that the experiment template is created successfully by checking the template ID output is non-empty.
5. THE Test_Suite SHALL verify that the action names in the outputs match the configured action names for each Network test.

### Requirement 7: Multiple Actions and Targets Test

**User Story:** As a developer, I want to test an experiment template with multiple actions and multiple targets, so that I can verify the module correctly handles list inputs with more than one element.

#### Acceptance Criteria

1. THE Test_Suite SHALL include a test that creates an experiment template with at least three actions from different whitelisted services.
2. THE Test_Suite SHALL include at least two target definitions in the multi-action test, each targeting a different resource type.
3. THE Test_Suite SHALL verify that the `action_names` output contains all configured action names.
4. THE Test_Suite SHALL verify that the `target_names` output contains all configured target names.
5. THE Test_Suite SHALL verify that the `stop_condition_count` output matches the number of configured stop conditions.

### Requirement 8: Multiple Stop Conditions Test

**User Story:** As a developer, I want to test an experiment template with multiple stop conditions, so that I can verify the module correctly handles the stop_conditions list input with multiple entries.

#### Acceptance Criteria

1. THE Test_Suite SHALL include a test that creates an experiment template with at least two stop conditions: one with `source` set to `aws:cloudwatch:alarm` and one with `source` set to `none`.
2. WHEN the multiple stop conditions test applies, THE Test_Suite SHALL verify that the `stop_condition_count` output equals the number of configured stop conditions.
3. THE Test_Suite SHALL verify that the experiment template is created successfully by checking the template ID output is non-empty.

### Requirement 9: Nested List Fields Test

**User Story:** As a developer, I want to test an experiment template that exercises nested list fields within targets and actions, so that I can verify the module correctly handles `resource_tags`, `filters`, multi-value `resource_arns`, and `actions.targets` mappings.

#### Acceptance Criteria

1. THE Test_Suite SHALL include a test that creates an experiment template with a target containing multiple `resource_tags` entries.
2. THE test SHALL include a target with at least one `filters` entry containing multiple values.
3. THE test SHALL include a target with multiple `resource_arns` entries.
4. THE test SHALL include an action with `targets` mappings (key-value pairs linking action to target).
5. WHEN the nested list fields test applies, THE Test_Suite SHALL verify that the experiment template is created successfully by checking the template ID output is non-empty.
6. THE Test_Suite SHALL verify that the `target_names` and `action_names` outputs contain the expected names.

### Requirement 10: Action Chaining and Action-Target Mapping Test

**User Story:** As a developer, I want to test an experiment template where actions use `start_after` to chain execution order and `actions.targets` to map actions to targets, so that I can verify the module correctly handles action dependencies and target mappings together.

#### Acceptance Criteria

1. THE Test_Suite SHALL include a test that creates an experiment template with at least two actions where the second action uses `start_after` referencing the first action's name.
2. THE test SHALL include at least one action with `targets` mappings (key-value pairs).
3. WHEN the action chaining test applies, THE Test_Suite SHALL verify that the experiment template is created successfully by checking the template ID output is non-empty.
4. THE Test_Suite SHALL verify that the `action_names` output contains all configured action names.

### Requirement 11: Persisted Resource State Validation

**User Story:** As a developer, I want tests to validate the actual persisted AWS resource state (not just Terraform outputs derived from locals), so that I can detect wiring defects where outputs echo inputs but the real resource differs.

#### Acceptance Criteria

1. THE Test_Suite SHALL read the Terraform state after apply using `terraform.ShowE` or `terraform.Show` and inspect the `aws_fis_experiment_template.main` resource attributes for at least one test.
2. THE state-based validation SHALL verify that the persisted `action_id` for each action matches the configured FIS_Action_ID (e.g., `aws:s3:bucket-pause-replication`), since `action_id` is not exposed via module outputs.
3. THE state-based validation SHALL verify that the persisted target blocks contain the expected `resource_type` and `selection_mode` values.
4. FOR the nested list fields test (Requirement 9), THE state-based validation SHALL verify that persisted `resource_tag`, `filter`, and `resource_arns` attributes match the configured inputs.
5. THE state-based validation SHALL verify that the persisted `log_configuration` block contains a `cloudwatch_logs_configuration` with a non-empty `log_group_arn` that matches the module-created log group.

### Requirement 12: Fake Data Usage

**User Story:** As a developer, I want tests to use fake ARNs and resource identifiers, so that tests do not require real AWS resources beyond the KMS key and can run in any account.

#### Acceptance Criteria

1. THE Test_Example configurations SHALL use fake IAM role ARNs (e.g., `arn:aws:iam::123456789012:role/fake-fis-role`) for the `role_arn` variable.
2. THE Test_Example configurations SHALL use fake resource ARNs for target `resource_arns` fields.
3. THE Test_Example configurations SHALL use fake CloudWatch alarm ARNs for stop condition `value` fields.
4. THE Test_Example configurations SHALL NOT pass a `cloudwatch_log_group_arn` variable; the module creates and wires the log group internally.

### Requirement 13: AWS Integration Test Resiliency

**User Story:** As a developer, I want tests to be resilient against transient AWS API errors and to always clean up resources, so that test runs are reliable and do not leave orphaned infrastructure.

#### Acceptance Criteria

1. THE Test_Suite SHALL wrap `terraform.InitAndApply` calls with `terraform.WithDefaultRetryableErrors` to automatically retry on transient AWS API errors (throttling, eventual consistency, etc.).
2. THE Test_Suite SHALL register resource cleanup via `defer terraform.Destroy(t, terraformOptions)` or `t.Cleanup(func() { terraform.Destroy(t, terraformOptions) })` before any apply call, ensuring cleanup runs even on test panics or assertion failures.
3. THE Terratest `terraform.Options` SHALL set `RetryableTerraformErrors` to include common transient errors if the default set is insufficient for the test environment.

### Requirement 14: Go Test Best Practices

**User Story:** As a developer, I want the Go test code to follow industry-accepted patterns and best practices, so that the test suite is maintainable, readable, and reliable.

#### Acceptance Criteria

1. THE Test_Suite SHALL use Go subtests (`t.Run`) or table-driven patterns to organize related test cases where it improves readability, without prescribing a fixed number of top-level test functions.
2. THE Test_Suite SHALL use unique naming for experiment templates (e.g., using random suffixes) to avoid resource name collisions during parallel test execution.
3. THE Test_Suite SHALL use Terratest's `terraform.InitAndApply` for provisioning and `terraform.Output` or `terraform.OutputList` for retrieving outputs.
4. THE Test_Suite SHALL use the `stretchr/testify` packages (`assert` and/or `require`) for all test assertions.

### Requirement 15: Optional S3 Log Configuration Test

**User Story:** As a developer, I want to optionally test an experiment template with S3 log configuration enabled, so that I can verify the module correctly handles the s3_log_configuration optional input.

#### Acceptance Criteria

1. THE Test_Suite MAY include a test that creates an experiment template with `s3_log_configuration` set to a bucket name and prefix.
2. BECAUSE the AWS FIS API may validate S3 bucket existence at apply time, this test is marked as optional/best-effort. If the test environment does not have a real S3 bucket available, the test SHALL be skipped or the example SHALL create a temporary S3 bucket as a test fixture and destroy it on cleanup.
3. WHEN the S3 log configuration test applies successfully, THE Test_Suite SHALL verify that the experiment template is created successfully by checking the template ID output is non-empty.

### Requirement 16: Optional Experiment Options Override Test

**User Story:** As a developer, I want to test an experiment template with custom experiment options, so that I can verify the module correctly handles the experiment_options override input.

#### Acceptance Criteria

1. THE Test_Suite SHALL include a test that creates an experiment template with `experiment_options` explicitly set to non-default values.
2. WHEN the experiment options test applies, THE Test_Suite SHALL verify that the experiment template is created successfully by checking the template ID output is non-empty.

### Requirement 17: Test Inventory

**User Story:** As a developer, I want a clear inventory of recommended tests, so that I can track test coverage across whitelisted FIS actions and list-type module inputs.

#### Acceptance Criteria

1. THE Test_Suite SHALL include individual FIS action tests covering:
   - `aws:s3:bucket-pause-replication`
   - `aws:lambda:invocation-add-delay`
   - `aws:lambda:invocation-error`
   - `aws:lambda:invocation-http-integration-response`
   - `aws:dynamodb:global-table-pause-replication`
   - `aws:network:disrupt-connectivity`
   - `aws:network:route-table-disrupt-cross-region-connectivity`
2. THE Test_Suite SHALL include the following list-input and nested-field tests:
   - Multi-action + multi-target test (actions from different services with multiple targets)
   - Multi-stop-condition test (mixed `aws:cloudwatch:alarm` and `none` sources)
   - Nested list fields test (`resource_tags`, `filters`, multi `resource_arns`, `actions.targets`)
   - Action chaining + action-target mapping test (`start_after` and `actions.targets`)
3. THE Test_Suite SHALL optionally include:
   - S3 log configuration test (best-effort; may require real bucket or be skipped)
   - Experiment options override test
4. THE Test_Suite organization (number of top-level functions, use of subtests, table-driven patterns) SHALL be left to the implementer's discretion for maintainability.

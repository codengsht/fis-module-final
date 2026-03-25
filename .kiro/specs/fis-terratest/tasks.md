# Implementation Plan: FIS Terratest Integration Tests

## Overview

Create a Terratest-based integration test suite for the `terraform-aws-fis-experiment-template` module. The implementation proceeds incrementally: first the shared KMS key fixture and Go test scaffolding with helpers, then Terraform example configs for each scenario (starting with simple single-action tests, then multi-action/nested/chaining scenarios), and finally the Go subtests with output and state-based assertions. Each task wires into the previous one so there is no orphaned code.

## Tasks

- [x] 1. Create shared KMS key fixture and Go test scaffolding
  - [x] 1.1 Create `test/examples/shared-fixtures/main.tf` — provider block, `aws_kms_key` resource with a key policy allowing CloudWatch Logs encryption (`logs.<region>.amazonaws.com`), `aws_caller_identity` and `aws_region` data sources for the policy, and an `output "kms_key_arn"` exposing the key ARN. This fixture is applied once per test suite run and the ARN is passed to all scenario examples via a `kms_key_arn` variable.
    - _Requirements: 2.1, 2.2, 2.3_
  - [x] 1.2 Create `test/terratest/fis_experiment_template_test.go` containing package declaration, imports (`testing`, `fmt`, `strings`, `encoding/json`, `github.com/gruntwork-io/terratest/modules/terraform`, `github.com/gruntwork-io/terratest/modules/random`, `github.com/stretchr/testify/require`, `github.com/stretchr/testify/assert`), and the top-level `TestFisExperimentTemplate(t *testing.T)` function. The top-level function applies the shared-fixtures example, reads the `kms_key_arn` output, registers `defer terraform.Destroy` for the shared fixtures, then runs subtests passing the KMS ARN.
    - _Requirements: 1.2, 1.3, 1.4, 13.2, 14.1_
  - [x] 1.3 Create `test/terratest/go.mod` and `test/terratest/go.sum` by initializing the Go module (`go mod init`) and adding Terratest + testify dependencies
    - _Requirements: 1.2, 1.4_
  - [x] 1.4 Implement helper functions in the test file: `defaultTerraformOptions(t, exampleDir, kmsKeyArn)` returning `*terraform.Options` with `TerraformDir`, `Vars: map[string]interface{}{"kms_key_arn": kmsKeyArn}`, `NoColor: true`, and `RetryableTerraformErrors` set via `terraform.WithDefaultRetryableErrors`; `assertTemplateCreated(t, opts)` that reads `experiment_template_id` output and asserts non-empty; `getResourceFromState(t, opts, addr)` that runs `terraform show -json` via `terraform.RunTerraformCommand`, parses the JSON output into a typed struct (using `encoding/json` with `Values.RootModule.Resources` or `Values.RootModule.ChildModules[].Resources`), locates the resource by address, and returns its `AttributeValues` as `map[string]interface{}`. For nested blocks (`action`, `target`, `log_configuration`), the helper must handle order-independent matching by name/key rather than relying on array index.
    - _Requirements: 11.1, 13.1, 13.3, 14.3, 14.4_

- [x] 2. Create single-action Terraform example configurations
  - [x] 2.1 Create `test/examples/s3-action/main.tf` — provider block, `variable "kms_key_arn"` input, module call with `aws:s3:bucket-pause-replication` action, fake ARNs for `role_arn`/`resource_arns`/stop condition alarm, `cmk_key_arn_log_group = var.kms_key_arn`, one target, one stop condition, and proxy outputs (`experiment_template_id`, `action_names`, `target_names`, `stop_condition_count`, `cloudwatch_log_group_arn`)
    - _Requirements: 1.1, 2.3, 3.1, 12.1, 12.2, 12.3, 12.4_
  - [x] 2.2 Create `test/examples/lambda-delay-action/main.tf` — same pattern with `aws:lambda:invocation-add-delay` action and Lambda-specific fake ARNs
    - _Requirements: 1.1, 2.3, 4.1, 12.1, 12.2_
  - [x] 2.3 Create `test/examples/lambda-error-action/main.tf` — same pattern with `aws:lambda:invocation-error` action
    - _Requirements: 1.1, 2.3, 4.2, 12.1, 12.2_
  - [x] 2.4 Create `test/examples/lambda-http-action/main.tf` — same pattern with `aws:lambda:invocation-http-integration-response` action
    - _Requirements: 1.1, 2.3, 4.3, 12.1, 12.2_
  - [x] 2.5 Create `test/examples/dynamodb-action/main.tf` — same pattern with `aws:dynamodb:global-table-pause-replication` action and DynamoDB-specific fake ARNs
    - _Requirements: 1.1, 2.3, 5.1, 12.1, 12.2_
  - [x] 2.6 Create `test/examples/network-disrupt-action/main.tf` — same pattern with `aws:network:disrupt-connectivity` action and network-specific fake ARNs
    - _Requirements: 1.1, 2.3, 6.1, 12.1, 12.2_
  - [x] 2.7 Create `test/examples/network-route-action/main.tf` — same pattern with `aws:network:route-table-disrupt-cross-region-connectivity` action
    - _Requirements: 1.1, 2.3, 6.2, 12.1, 12.2_

- [x] 3. Implement single-action Go subtests
  - [x] 3.1 Add subtests in `TestFisExperimentTemplate` for each single-action scenario (`S3Action`, `LambdaDelayAction`, `LambdaErrorAction`, `LambdaHTTPAction`, `DynamoDBAction`, `NetworkDisruptAction`, `NetworkRouteAction`). Each subtest: constructs options via `defaultTerraformOptions(t, exampleDir, kmsKeyArn)`, registers `defer terraform.Destroy`, calls `terraform.InitAndApply` (with retryable errors already configured in options), asserts template created (Property 1), asserts `action_names` output matches configured name (Property 2), asserts `target_names` output (Property 3), asserts `stop_condition_count` (Property 4). Use `random.UniqueId()` suffix in template names.
    - _Requirements: 3.2, 3.3, 4.4, 4.5, 5.2, 5.3, 6.4, 6.5, 13.1, 13.2, 14.1, 14.2, 14.3, 14.4, 17.1_
  - [ ]* 3.2 Write property tests for single-action subtests
    - **Property 1: Successful template creation** — assert `experiment_template_id` is non-empty for each scenario
    - **Property 2: Action names output matches configured action names** — assert `action_names` contains exactly the configured names
    - **Property 3: Target names output matches configured target names** — assert `target_names` contains exactly the configured names
    - **Property 4: Stop condition count matches configured count** — assert `stop_condition_count` equals input length
    - **Validates: Requirements 3.2, 3.3, 4.4, 4.5, 5.2, 5.3, 6.4, 6.5**

- [x] 4. Checkpoint — Ensure single-action tests compile and pass
  - Run tests from the `test/terratest` directory: `go test -v -timeout 30m -run TestFisExperimentTemplate .` (executed with `cwd: test/terratest`). Ask the user if questions arise.

- [x] 5. Create multi-action, multi-stop-conditions, and action-chaining example configurations
  - [x] 5.1 Create `test/examples/multi-action/main.tf` — provider block, `variable "kms_key_arn"` input, module call with at least 3 actions from different services (e.g., S3 + Lambda + DynamoDB), at least 2 targets with different `resource_type`, stop condition, `cmk_key_arn_log_group = var.kms_key_arn`, and proxy outputs
    - _Requirements: 1.1, 2.3, 7.1, 7.2, 12.1, 12.2, 12.3_
  - [x] 5.2 Create `test/examples/multi-stop-conditions/main.tf` — same pattern with at least 2 stop conditions: one `aws:cloudwatch:alarm` with fake alarm ARN and one `none`
    - _Requirements: 1.1, 2.3, 8.1, 12.1, 12.3_
  - [x] 5.3 Create `test/examples/action-chaining/main.tf` — same pattern with at least 2 actions where the second uses `start_after` referencing the first, and at least one action with `targets` mappings
    - _Requirements: 1.1, 2.3, 10.1, 10.2, 12.1, 12.2_

- [x] 6. Implement multi-action, multi-stop-conditions, and action-chaining Go subtests
  - [x] 6.1 Add `MultiAction` subtest: apply, assert template created (P1), assert `action_names` contains all 3+ names (P2), assert `target_names` contains all 2+ names (P3), assert `stop_condition_count` (P4). Also perform state validation: call `getResourceFromState` and verify `action_id` for each action using order-independent name-based lookup (P5), verify `resource_type`/`selection_mode` for each target (P6), verify `log_configuration` has non-empty `log_group_arn` — compare persisted value (which includes `:*` suffix) to `cloudwatch_log_group_arn` output + `":*"` for normalized equivalence (P8).
    - _Requirements: 7.3, 7.4, 7.5, 11.1, 11.2, 11.3, 11.5, 13.1, 13.2_
  - [x] 6.2 Add `MultiStopConditions` subtest: apply, assert template created (P1), assert `stop_condition_count` equals configured count (P4), assert `action_names` (P2), assert `target_names` (P3).
    - _Requirements: 8.2, 8.3, 13.1, 13.2_
  - [x] 6.3 Add `ActionChaining` subtest: apply, assert template created (P1), assert `action_names` (P2), assert `target_names` (P3), assert `stop_condition_count` (P4). Perform state validation: verify `action_id` for each action (P5), verify `start_after` attribute is set on the chained action.
    - _Requirements: 10.3, 10.4, 11.1, 11.2, 13.1, 13.2_
  - [ ]* 6.4 Write property tests for multi-action and action-chaining subtests
    - **Property 5: Persisted action_id matches configured FIS action ID** — verify state `action_id` for each action via name-based lookup
    - **Property 8: Persisted log configuration contains valid CloudWatch log group ARN** — verify state `log_configuration` block; compare persisted `log_group_arn` (with `:*` suffix) to output + `":*"`
    - **Validates: Requirements 11.2, 11.5**

- [x] 7. Create nested-fields and experiment-options example configurations
  - [x] 7.1 Create `test/examples/nested-fields/main.tf` — provider block, `variable "kms_key_arn"` input, module call with a target containing multiple `resource_tags`, at least one `filters` entry with multiple values, multiple `resource_arns`, and an action with `targets` mappings, `cmk_key_arn_log_group = var.kms_key_arn`
    - _Requirements: 1.1, 2.3, 9.1, 9.2, 9.3, 9.4, 12.1, 12.2_
  - [x] 7.2 Create `test/examples/experiment-options/main.tf` — same pattern with `experiment_options` explicitly set to non-default values (e.g., `empty_target_resolution_mode = "skip"`)
    - _Requirements: 1.1, 2.3, 16.1, 12.1, 12.2_

- [x] 8. Implement nested-fields and experiment-options Go subtests
  - [x] 8.1 Add `NestedFields` subtest: apply, assert template created (P1), assert `action_names` (P2), assert `target_names` (P3), assert `stop_condition_count` (P4). Perform state validation: verify `action_id` via name-based lookup (P5), verify `resource_type`/`selection_mode` (P6), verify `resource_tag`/`filter`/`resource_arns` match configured inputs using order-independent matching for nested blocks (P7), verify `log_configuration` with ARN normalization — persisted value == output + `":*"` (P8).
    - _Requirements: 9.5, 9.6, 11.1, 11.2, 11.3, 11.4, 11.5, 13.1, 13.2_
  - [x] 8.2 Add `ExperimentOptions` subtest: apply, assert template created (P1), assert `action_names` (P2), assert `target_names` (P3), assert `stop_condition_count` (P4).
    - _Requirements: 16.2, 13.1, 13.2_
  - [ ]* 8.3 Write property tests for nested-fields subtest
    - **Property 6: Persisted target attributes match configured values** — verify `resource_type` and `selection_mode` in state
    - **Property 7: Persisted nested target fields match configured inputs** — verify `resource_tag`, `filter`, `resource_arns` in state using order-independent matching
    - **Validates: Requirements 11.3, 11.4**

- [x] 9. Checkpoint — Ensure all tests compile and pass
  - Run tests from the `test/terratest` directory: `go test -v -timeout 30m .` (executed with `cwd: test/terratest`). Ask the user if questions arise.

- [x] 10. Final wiring and cleanup
  - [x] 10.1 Review all subtests to ensure every assertion is annotated with a property comment (e.g., `// Feature: fis-terratest, Property 1: Successful template creation`), all `defer terraform.Destroy` calls are in place, unique random suffixes are used for all template names, and ARN normalization is consistent across all P8 assertions
    - _Requirements: 13.2, 14.2_
  - [ ]* 10.2 Write integration tests verifying end-to-end test suite execution
    - Run full suite and verify all subtests pass
    - _Requirements: 17.1, 17.2_

- [x] 11. Final checkpoint — Ensure all tests pass
  - Run tests from the `test/terratest` directory: `go test -v -timeout 30m .` (executed with `cwd: test/terratest`). Ask the user if questions arise.

## Notes

- Tasks marked with `*` are optional and can be skipped for faster MVP
- Each task references specific requirements for traceability
- Checkpoints ensure incremental validation
- Property tests are embedded within the Go subtests as annotated assertions (not separate test functions), per the design's testing strategy
- The S3 log configuration test (Requirement 15) is intentionally omitted from the main task list since it is optional/best-effort per the design; it can be added later if a real S3 bucket is available in the test environment
- All test commands run from `test/terratest/` directory where `go.mod` resides
- The shared KMS key fixture is applied once in the top-level test function and destroyed after all subtests complete, avoiding accumulation of scheduled-for-deletion keys during CI runs
- State validation uses `terraform show -json` parsed into typed structs; nested blocks (actions, targets) are matched by name/key rather than array index for order independence
- Property 8 (log_group_arn) assertions must normalize the ARN: the FIS resource stores `<arn>:*` while the module output returns the bare `<arn>`; compare persisted value to `output + ":*"`

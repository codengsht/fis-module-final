# Changelog

## [Unreleased] - 2026-03-25

### Added
- Terratest integration test suite for the `terraform-aws-fis-experiment-template` module
- Shared test fixtures: KMS key and IAM role for FIS (`test/examples/shared-fixtures/`)
- 4 test scenarios covering core module behavior:
  - **S3Action**: Baseline single-action template creation with output validation (P1-P4)
  - **MultiAction**: Multi-action/multi-target/multi-stop-condition with state validation (P1-P6, P8)
  - **ActionChaining**: `start_after` dependencies and `actions.targets` mappings in state (P1-P5)
  - **NestedFields**: `resource_arns`, `resource_tags`, `filters` nested block serialization with state validation (P1-P8)
- Go test helpers: `defaultTerraformOptions`, `assertTemplateCreated`, `getResourceFromState`, `findBlockByField`
- KMS key propagation retry logic (retryable Terraform errors with 10 retries / 30s interval)
- Unique template names via `random.UniqueId()` to prevent CI collisions
- Real IAM role for FIS (FIS validates `role_arn` at template creation time)
- `data.aws_caller_identity` in examples for account-scoped alarm ARNs
- `t.Cleanup` for shared fixture teardown to ensure correct lifecycle with parallel subtests

### Changed
- `cloudwatch-log.tf`: Added CloudWatch log group resource for FIS experiment logging

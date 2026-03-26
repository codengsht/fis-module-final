# Changelog

## [Unreleased] - 2026-03-25

### Added
- Terratest integration test suite for the `terraform-aws-fis-experiment-template` module
- 4 test scenarios covering core module behavior:
  - **S3Action**: Baseline single-action template creation with output validation (P1-P4)
  - **MultiAction**: Multi-action/multi-target/multi-stop-condition with state validation (P1-P6, P8)
  - **ActionChaining**: `start_after` dependencies and `actions.targets` mappings in state (P1-P5)
  - **NestedFields**: `resource_arns`, `resource_tags`, `filters` nested block serialization with state validation (P1-P8)
- Terratest state helpers: `getResourceFromState`, `findResourceInModule`, `findBlockByField`
- Real IAM role for FIS (FIS validates `role_arn` at template creation time)
- `data.aws_caller_identity` in examples for account-scoped alarm ARNs

### Changed
- `cloudwatch-log.tf`: Added CloudWatch log group resource for FIS experiment logging
- Removed CloudWatch log group customer-managed KMS encryption and the `cmk_key_arn_log_group` module input
- Simplified Terratest examples and helpers to remove Go-side fixture wiring and variable passing
- Terratest scenarios now provision their own minimal FIS IAM role and derive unique names inside Terraform

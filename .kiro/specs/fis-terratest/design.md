# Design Document: FIS Terratest Integration Tests

## Overview

This design describes the Terratest-based integration test suite for the `terraform-aws-fis-experiment-template` Terraform module. The test suite validates that the module correctly provisions AWS FIS experiment templates across all whitelisted FIS actions (S3, Lambda, DynamoDB, Network excluding transit gateway), handles list-type and nested inputs, and persists the expected resource state in AWS.

Tests are written in Go using Terratest for Terraform orchestration and `stretchr/testify` for assertions. Each test scenario has a corresponding Terraform example configuration under `test/examples/` that invokes the module with specific inputs. The only real AWS resources created are a KMS key (test fixture for CloudWatch log group encryption) and the CloudWatch log group created internally by the module.

### Key Design Decisions

1. **Single Go test file with subtests** — All tests live in one `fis_experiment_template_test.go` file using `t.Run` subtests. This keeps the test suite cohesive while allowing individual test execution via `-run` flag.
2. **Shared helper functions** — Common Terraform options construction, KMS key policy generation, and state inspection logic are extracted into helpers to reduce duplication.
3. **One example directory per test scenario** — Each subtest gets its own `test/examples/<scenario>/` directory with a `main.tf` that calls the module. This isolates Terraform state per test.
4. **Fake data everywhere except KMS** — All ARNs (IAM roles, resources, CloudWatch alarms) are fake. Only the KMS key is real because the CloudWatch Logs service validates encryption at log group creation time.
5. **Shared suite-level KMS key** — Instead of creating a KMS key in every example directory, a single shared KMS key is provisioned in a dedicated `test/examples/shared-fixtures/` configuration. The Go test applies this fixture once at suite start, passes the KMS key ARN as a Terraform variable to each scenario, and destroys it after all subtests complete. This avoids accumulating scheduled-for-deletion keys during repeated CI runs (KMS keys have a minimum 7-day deletion window).
6. **State-based validation** — In addition to checking module outputs, tests parse `terraform.Show` output to inspect persisted resource attributes (`action_id`, `resource_type`, nested blocks) that are not exposed via outputs.

## Architecture

```mermaid
graph TD
    A[Go Test File<br/>fis_experiment_template_test.go] --> SF[test/examples/shared-fixtures/<br/>KMS Key]
    A --> B[test/examples/s3-action/]
    A --> C[test/examples/lambda-delay-action/]
    A --> D[test/examples/lambda-error-action/]
    A --> E[test/examples/lambda-http-action/]
    A --> F[test/examples/dynamodb-action/]
    A --> G[test/examples/network-disrupt-action/]
    A --> H[test/examples/network-route-action/]
    A --> I[test/examples/multi-action/]
    A --> J[test/examples/multi-stop-conditions/]
    A --> K[test/examples/nested-fields/]
    A --> L[test/examples/action-chaining/]
    A --> M[test/examples/experiment-options/]

    SF --> Q[AWS KMS Key<br/>shared fixture]

    B --> N[Module<br/>terraform-aws-fis-experiment-template]
    C --> N
    D --> N
    E --> N
    F --> N
    G --> N
    H --> N
    I --> N
    J --> N
    K --> N
    L --> N
    M --> N

    N --> O[AWS FIS Experiment Template]
    N --> P[AWS CloudWatch Log Group]
    Q -.->|KMS ARN passed as var| B
    Q -.->|KMS ARN passed as var| C
    Q -.->|KMS ARN passed as var| D
    Q -.->|KMS ARN passed as var| E
    Q -.->|KMS ARN passed as var| F
    Q -.->|KMS ARN passed as var| G
    Q -.->|KMS ARN passed as var| H
    Q -.->|KMS ARN passed as var| I
    Q -.->|KMS ARN passed as var| J
    Q -.->|KMS ARN passed as var| K
    Q -.->|KMS ARN passed as var| L
    Q -.->|KMS ARN passed as var| M
```

### Test Execution Flow

```mermaid
sequenceDiagram
    participant T as Go Test
    participant TF as Terraform
    participant AWS as AWS API

    Note over T,AWS: Suite Setup (once)
    T->>TF: terraform.Options for shared-fixtures
    T->>T: defer terraform.Destroy (shared fixtures)
    T->>TF: terraform.InitAndApply (shared-fixtures)
    TF->>AWS: Create KMS Key
    TF-->>T: KMS Key ARN

    Note over T,AWS: Per Subtest (repeated)
    T->>TF: terraform.Options with example dir + KMS ARN var
    T->>T: defer terraform.Destroy (scenario)
    T->>TF: terraform.InitAndApplyE<br/>(WithDefaultRetryableErrors)
    TF->>AWS: Create CloudWatch Log Group
    TF->>AWS: Create FIS Experiment Template
    TF-->>T: Apply complete
    T->>TF: terraform.Output / OutputList
    T->>T: Assert outputs (template ID, action names, etc.)
    T->>TF: terraform.Show (for state validation tests)
    T->>T: Assert persisted state attributes
    T->>TF: terraform.Destroy (deferred per scenario)
    TF->>AWS: Destroy scenario resources

    Note over T,AWS: Suite Teardown (once)
    T->>TF: terraform.Destroy (shared fixtures, deferred)
    TF->>AWS: Schedule KMS Key deletion
```

## Components and Interfaces

### 1. Go Test File (`test/terratest/fis_experiment_template_test.go`)

**Responsibilities:**
- Define one top-level `TestFisExperimentTemplate` function (or a small set of top-level functions)
- Use `t.Run` subtests for each scenario (S3, Lambda variants, DynamoDB, Network variants, multi-action, nested fields, etc.)
- Construct `terraform.Options` pointing to the appropriate example directory
- Register cleanup via `defer terraform.Destroy` before apply
- Call `terraform.InitAndApply` with `terraform.WithDefaultRetryableErrors`
- Retrieve and assert outputs using `terraform.Output` / `terraform.OutputList`
- For state validation tests, call `terraform.Show` and inspect resource attributes

**Exported Interface:**
```go
func TestFisExperimentTemplate(t *testing.T)
```

### 2. Terraform Example Configurations (`test/examples/<scenario>/main.tf`)

Each example directory contains a single `main.tf` that:
- Accepts a `kms_key_arn` variable (passed from the shared fixture)
- Calls the module under test via a `module "fis"` block
- Passes fake ARNs for `role_arn`, target `resource_arns`, and stop condition alarm ARNs
- Passes the shared KMS key ARN via `cmk_key_arn_log_group`
- Declares outputs that proxy the module's outputs for Terratest to read

**Example scenarios and their primary purpose:**

| Scenario Directory | Primary Validation |
|---|---|
| `shared-fixtures` | KMS key provisioned once, ARN shared across all scenarios |
| `s3-action` | `aws:s3:bucket-pause-replication` action |
| `lambda-delay-action` | `aws:lambda:invocation-add-delay` action |
| `lambda-error-action` | `aws:lambda:invocation-error` action |
| `lambda-http-action` | `aws:lambda:invocation-http-integration-response` action |
| `dynamodb-action` | `aws:dynamodb:global-table-pause-replication` action |
| `network-disrupt-action` | `aws:network:disrupt-connectivity` action |
| `network-route-action` | `aws:network:route-table-disrupt-cross-region-connectivity` action |
| `multi-action` | Multiple actions from different services + multiple targets |
| `multi-stop-conditions` | Mixed stop conditions (`aws:cloudwatch:alarm` + `none`) |
| `nested-fields` | `resource_tags`, `filters`, multi `resource_arns`, `actions.targets` |
| `action-chaining` | `start_after` dependencies + `actions.targets` mappings |
| `experiment-options` | Custom `experiment_options` override |

### 3. Helper Functions (within test file)

| Helper | Purpose |
|---|---|
| `setupSharedFixtures(t)` | Applies `test/examples/shared-fixtures/`, returns KMS key ARN, registers deferred destroy |
| `defaultTerraformOptions(t, exampleDir, kmsKeyArn)` | Constructs `terraform.Options` with retryable errors, KMS ARN var, and the example path |
| `assertTemplateCreated(t, opts)` | Asserts `experiment_template_id` output is non-empty |
| `getResourceFromState(t, opts, addr)` | Parses `terraform.Show` output and returns attributes for a resource address |

## Data Models

### Terraform Example Input Structure

Each example `main.tf` follows this pattern:

```hcl
provider "aws" {
  region = "us-east-1"
}

variable "kms_key_arn" {
  type        = string
  description = "KMS key ARN from shared fixtures"
}

module "fis" {
  source = "../../../"  # points to module root

  experiment_template_name = "test-<scenario>-<random_suffix>"
  description              = "Test experiment for <scenario>"
  role_arn                 = "arn:aws:iam::123456789012:role/fake-fis-role"
  cmk_key_arn_log_group    = var.kms_key_arn
  tags                     = { Environment = "test" }

  targets = [/* scenario-specific */]
  actions = [/* scenario-specific */]
  stop_conditions = [/* scenario-specific */]
}

output "experiment_template_id" {
  value = module.fis.experiment_template_id
}
output "action_names" {
  value = module.fis.action_names
}
output "target_names" {
  value = module.fis.target_names
}
output "stop_condition_count" {
  value = module.fis.stop_condition_count
}
output "cloudwatch_log_group_arn" {
  value = module.fis.cloudwatch_log_group_arn
}
```

**Shared fixtures (`test/examples/shared-fixtures/main.tf`):**

```hcl
provider "aws" {
  region = "us-east-1"
}

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

resource "aws_kms_key" "test" {
  description             = "Shared KMS key for FIS terratest suite"
  deletion_window_in_days = 7
  policy                  = data.aws_iam_policy_document.kms_policy.json
}

data "aws_iam_policy_document" "kms_policy" {
  statement {
    sid       = "AllowRootAccess"
    effect    = "Allow"
    principals {
      type        = "AWS"
      identifiers = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"]
    }
    actions   = ["kms:*"]
    resources = ["*"]
  }
  statement {
    sid    = "AllowCloudWatchLogs"
    effect = "Allow"
    principals {
      type        = "Service"
      identifiers = ["logs.${data.aws_region.current.name}.amazonaws.com"]
    }
    actions = [
      "kms:Encrypt",
      "kms:Decrypt",
      "kms:GenerateDataKey*",
      "kms:DescribeKey",
      "kms:ReEncrypt*"
    ]
    resources = ["*"]
  }
}

output "kms_key_arn" {
  value = aws_kms_key.test.arn
}
```

### Fake Data Conventions

| Field | Fake Value Pattern |
|---|---|
| `role_arn` | `arn:aws:iam::123456789012:role/fake-fis-role` |
| `resource_arns` (S3) | `arn:aws:s3:::fake-bucket-<suffix>` |
| `resource_arns` (Lambda) | `arn:aws:lambda:us-east-1:123456789012:function:fake-fn-<suffix>` |
| `resource_arns` (DynamoDB) | `arn:aws:dynamodb:us-east-1:123456789012:table/fake-table-<suffix>` |
| `resource_arns` (Network) | `arn:aws:ec2:us-east-1:123456789012:subnet/subnet-fake123` |
| Stop condition alarm | `arn:aws:cloudwatch:us-east-1:123456789012:alarm:fake-alarm` |

### State Validation Data Model

When using `terraform.Show`, the test inspects the JSON plan/state output. The relevant resource is at address `module.fis.aws_fis_experiment_template.main`. Key attributes to validate:

```
action {
  name      = "<action_name>"
  action_id = "<fis_action_id>"   # NOT in module outputs — must read from state
  target { key = "..." value = "..." }
  parameter { key = "..." value = "..." }
  start_after = [...]
}

target {
  name           = "<target_name>"
  resource_type  = "<resource_type>"   # NOT in module outputs
  selection_mode = "<mode>"
  resource_arns  = [...]
  resource_tag { key = "..." value = "..." }
  filter { path = "..." values = [...] }
}

log_configuration {
  log_schema_version = 2
  cloudwatch_logs_configuration {
    log_group_arn = "<arn>:*"   # Note: FIS stores ARN with :* suffix; module output returns bare ARN without suffix
  }
}
```

## Correctness Properties

*A property is a characteristic or behavior that should hold true across all valid executions of a system — essentially, a formal statement about what the system should do. Properties serve as the bridge between human-readable specifications and machine-verifiable correctness guarantees.*

The following properties were derived from the acceptance criteria after prework analysis and redundancy elimination. Many individual acceptance criteria (e.g., "S3 test verifies template ID is non-empty", "Lambda test verifies template ID is non-empty") collapse into the same universal property. The properties below represent the deduplicated set.

### Property 1: Successful template creation

*For any* valid module configuration (valid actions, targets, stop conditions, and KMS key), applying the Terraform configuration should produce a non-empty `experiment_template_id` output.

**Validates: Requirements 3.2, 4.4, 5.2, 6.4, 7 (implicit), 8.3, 9.5, 10.3, 15.3 (optional), 16.2 (optional)**

### Property 2: Action names output matches configured action names

*For any* module configuration with a set of actions, the `action_names` output should contain exactly the set of action names provided in the input configuration (order-independent).

**Validates: Requirements 3.3, 4.5, 5.3, 6.5, 7.3, 9.6, 10.4**

### Property 3: Target names output matches configured target names

*For any* module configuration with a set of targets, the `target_names` output should contain exactly the set of target names provided in the input configuration (order-independent).

**Validates: Requirements 7.4, 9.6**

### Property 4: Stop condition count matches configured count

*For any* module configuration with a list of stop conditions, the `stop_condition_count` output should equal the length of the `stop_conditions` input list.

**Validates: Requirements 7.5, 8.2**

### Property 5: Persisted action_id matches configured FIS action ID

*For any* action in the module configuration, the `action_id` attribute persisted in the Terraform state for `aws_fis_experiment_template.main` should exactly match the `action_id` value provided in the input.

**Validates: Requirement 11.2**

### Property 6: Persisted target attributes match configured values

*For any* target in the module configuration, the `resource_type` and `selection_mode` attributes persisted in the Terraform state should exactly match the values provided in the input configuration.

**Validates: Requirement 11.3**

### Property 7: Persisted nested target fields match configured inputs

*For any* target with nested fields (`resource_tags`, `filters`, `resource_arns`), the persisted values in the Terraform state should match the configured input values — including the correct number of entries and their key/value contents.

**Validates: Requirement 11.4**

### Property 8: Persisted log configuration contains valid CloudWatch log group ARN

*For any* module configuration, the persisted `log_configuration` block in the Terraform state should contain a `cloudwatch_logs_configuration` with a non-empty `log_group_arn`. Note: the module stores the ARN with a `:*` suffix in the FIS resource (i.e., `${log_group_arn}:*`) while the module output returns the bare ARN without the suffix. The test must account for this by comparing the persisted value to `output + ":*"`, or by stripping the `:*` suffix from the persisted value before comparing to the output.

**Validates: Requirement 11.5**

## Error Handling

### Terraform Apply Failures

- **Transient AWS API errors**: Handled by `terraform.WithDefaultRetryableErrors` which retries on throttling, eventual consistency, and common transient failures. If the default set is insufficient, `RetryableTerraformErrors` in `terraform.Options` can be extended.
- **KMS key policy propagation delay**: CloudWatch Logs may fail to create the log group if the KMS key policy hasn't propagated. The retryable errors mechanism handles this.
- **Invalid FIS action IDs**: If a test uses an action ID not recognized by the FIS API, apply will fail. Tests use only whitelisted action IDs to avoid this.

### Test Cleanup Failures

- **Deferred destroy**: `defer terraform.Destroy` ensures cleanup runs even on test panics or assertion failures. If destroy itself fails (e.g., resource already deleted), Terraform handles this gracefully.
- **KMS key deletion window**: The shared KMS key has a minimum 7-day deletion window. It is scheduled for deletion on suite teardown but not immediately removed. Using a single shared key (rather than one per example) minimizes the accumulation of scheduled-for-deletion keys during repeated CI runs.

### S3 Log Configuration Edge Case

- The AWS FIS API may validate S3 bucket existence at apply time. If no real bucket is available, the S3 log configuration test should be skipped using `t.Skip()` or the example should create a temporary bucket as a fixture.

### State Validation Failures

- If `terraform.Show` fails or returns unexpected structure, tests should fail with a clear error message indicating the state parsing issue rather than a nil pointer panic. Use `require` assertions for state access to fail fast.

## Testing Strategy

### Dual Testing Approach

The test suite uses two complementary approaches:

1. **Example-based tests (unit test style)**: Each test scenario is a specific example that exercises a particular FIS action or input combination. These verify concrete behavior for known configurations.

2. **Property-based validation within each test**: While the test inputs are fixed (specific Terraform examples), the assertions are written as universal checks that validate the properties above. For instance, every test that creates a template asserts Property 1 (non-empty template ID), and every test with actions asserts Property 2 (action names match).

### Property-Based Testing Configuration

Because this is an infrastructure integration test suite (not a pure function test), traditional property-based testing with random input generation is not directly applicable — each test requires a real `terraform apply` against AWS. Instead, the properties are validated across the full matrix of test scenarios:

- **Library**: `stretchr/testify` for assertions (standard for Terratest suites)
- **Property coverage**: Each property is validated across multiple test scenarios. For example, Property 1 is checked in every single test, Property 2 is checked in every test that has actions, and Property 5 is checked in the state validation test(s).
- **Minimum coverage**: Each property must be validated in at least one test scenario
- **Tag format**: Each assertion group is annotated with a comment referencing the property:
  ```go
  // Feature: fis-terratest, Property 1: Successful template creation
  require.NotEmpty(t, templateID)
  ```

### Test Scenarios Matrix

| Test Scenario | P1 | P2 | P3 | P4 | P5 | P6 | P7 | P8 |
|---|---|---|---|---|---|---|---|---|
| S3 action | ✓ | ✓ | ✓ | ✓ | | | | |
| Lambda delay | ✓ | ✓ | ✓ | ✓ | | | | |
| Lambda error | ✓ | ✓ | ✓ | ✓ | | | | |
| Lambda HTTP | ✓ | ✓ | ✓ | ✓ | | | | |
| DynamoDB | ✓ | ✓ | ✓ | ✓ | | | | |
| Network disrupt | ✓ | ✓ | ✓ | ✓ | | | | |
| Network route | ✓ | ✓ | ✓ | ✓ | | | | |
| Multi-action | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | | ✓ |
| Multi-stop-conditions | ✓ | ✓ | ✓ | ✓ | | | | |
| Nested fields | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| Action chaining | ✓ | ✓ | ✓ | ✓ | ✓ | | | |
| Experiment options | ✓ | ✓ | ✓ | ✓ | | | | |

### Test Execution Notes

- Tests should be run with `go test -v -timeout 30m ./test/terratest/` (infrastructure tests need longer timeouts)
- Each subtest is independent and can be run individually via `-run TestFisExperimentTemplate/<subtest_name>`
- Tests create real AWS resources and require valid AWS credentials
- Random suffixes on template names prevent collisions during parallel execution
- All tests follow the pattern: setup shared fixtures → per subtest: setup options → defer destroy → init+apply → assert outputs → (optionally) assert state → cleanup → teardown shared fixtures

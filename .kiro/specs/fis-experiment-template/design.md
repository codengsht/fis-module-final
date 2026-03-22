# Design Document: terraform-aws-fis-experiment-template

## Overview

This document describes the technical design for the `terraform-aws-fis-experiment-template` Terraform module. The module wraps the `aws_fis_experiment_template` resource to provide a reusable, opinionated interface for creating AWS FIS experiment templates with mandatory CloudWatch logging, configurable stop conditions, and tag management.

The module follows a pass-through design philosophy: it delegates input validation to the Terraform AWS provider, IAM role management to external modules, and region enforcement to OPA policies. This keeps the module focused on resource composition and configuration mapping.

### Key Design Decisions

| Decision | Rationale |
|---|---|
| No custom validation blocks | AWS provider handles validation; avoids duplicating logic that may drift |
| No IAM role management | Separation of concerns; roles managed by dedicated IAM modules |
| No region enforcement | OPA policies handle this externally at the pipeline level |
| Mandatory CloudWatch logging | Audit trail is non-negotiable for chaos experiments |
| Default experiment_options | Safe defaults (single-account, fail on empty targets) prevent accidental blast radius |
| Tags as required input (no default) | Forces callers to provide tags for resource management |
| Dynamic blocks for all collections | Handles variable-length inputs cleanly via `for_each` |

## Architecture

The module is a single-resource Terraform module with no sub-modules or external dependencies beyond the AWS provider.

```mermaid
graph TD
    A[Caller Module / Root Config] -->|inputs| B[terraform-aws-fis-experiment-template]
    B -->|creates| C[aws_fis_experiment_template.main]
    B -->|reads| D[data.aws_caller_identity.main]
    B -->|reads| E[data.aws_region.main]
    
    C -->|targets| F[AWS Resources<br/>EC2, Lambda, ECS, etc.]
    C -->|logs to| G[CloudWatch Log Group]
    C -->|optionally logs to| H[S3 Bucket]
    C -->|stop conditions| I[CloudWatch Alarms]
    
    subgraph Module Files
        J[main.tf]
        K[variables.tf]
        L[outputs.tf]
        M[versions.tf]
    end
    
    subgraph Examples
        N[examples/basic-ec2-stop/]
        O[examples/multi-action-cascading/]
        P[examples/network-latency-ssm/]
        Q[examples/lambda-fault-injection/]
    end
```

### File Structure

```
terraform-aws-fis-experiment-template/
├── main.tf              # Resource definition, locals, data sources
├── variables.tf         # Input variable declarations (no validation blocks)
├── outputs.tf           # Output declarations
├── versions.tf          # Terraform and provider version constraints
├── README.md            # Module documentation with import instructions
└── examples/
    ├── basic-ec2-stop/
    │   └── main.tf
    ├── multi-action-cascading/
    │   └── main.tf
    ├── network-latency-ssm/
    │   └── main.tf
    └── lambda-fault-injection/
        └── main.tf
```

## Components and Interfaces

### Input Variables (`variables.tf`)

All variables are declared without custom `validation` blocks per Requirement 10.4.

| Variable | Type | Required | Default | Description |
|---|---|---|---|---|
| `name` | `string` | yes | — | Name for the experiment template |
| `description` | `string` | yes | — | Description of the experiment template |
| `role_arn` | `string` | yes | — | IAM role ARN for FIS to assume during experiments |
| `tags` | `map(string)` | yes | — | Tags to apply to the experiment template |
| `targets` | `list(object)` | yes | — | List of target definitions |
| `actions` | `list(object)` | yes | — | List of action definitions |
| `stop_conditions` | `list(object)` | yes | — | List of stop condition definitions |
| `cloudwatch_log_group_arn` | `string` | yes | — | CloudWatch Log Group ARN for experiment logging |
| `log_schema_version` | `number` | no | `2` | Log schema version |
| `s3_log_configuration` | `object` | no | `null` | Optional S3 logging configuration |
| `experiment_options` | `object` | no | `null` | Override experiment options (defaults applied in locals) |

#### Complex Type Definitions


**`targets` type:**
```hcl
list(object({
  name           = string
  resource_type  = string
  selection_mode = string
  resource_arns  = optional(list(string), null)
  resource_tags  = optional(list(object({
    key   = string
    value = string
  })), null)
  filters = optional(list(object({
    path   = string
    values = list(string)
  })), null)
  parameters = optional(map(string), null)
}))
```

**`actions` type:**
```hcl
list(object({
  name        = string
  action_id   = string
  description = optional(string, null)
  start_after = optional(list(string), null)
  parameters  = optional(map(string), null)
  targets     = optional(list(object({
    key   = string
    value = string
  })), null)
}))
```

**`stop_conditions` type:**
```hcl
list(object({
  source = string
  value  = optional(string, null)
}))
```

**`s3_log_configuration` type:**
```hcl
object({
  bucket_name = string
  prefix      = optional(string, null)
})
```

**`experiment_options` type:**
```hcl
object({
  account_targeting            = optional(string, "single-account")
  empty_target_resolution_mode = optional(string, "fail")
})
```

### Locals (`main.tf`)

```hcl
locals {
  module_version = "1.0.0"

  tags = merge(var.tags, {
    ModuleVersion = local.module_version
  })

  targets_map         = { for t in var.targets : t.name => t }
  actions_map         = { for a in var.actions : a.name => a }
  stop_conditions_map = { for idx, sc in var.stop_conditions : "stop-condition-${idx}" => sc }

  experiment_options = var.experiment_options != null ? var.experiment_options : {
    account_targeting            = "single-account"
    empty_target_resolution_mode = "fail"
  }
}
```

The `targets_map` and `actions_map` use `name` as the key for `for_each` in dynamic blocks, which gives stable Terraform state keys. `stop_conditions_map` uses index-based keys since stop conditions don't have a natural unique identifier.

### Data Sources (`main.tf`)

```hcl
data "aws_caller_identity" "main" {}
data "aws_region" "main" {}
```

These are used for constructing the experiment template ARN in outputs and for any region-aware logic.

### Resource: `aws_fis_experiment_template.main`

The single resource uses dynamic blocks for all collection-type inputs:

- `dynamic "target"` — iterates `local.targets_map`
- `dynamic "action"` — iterates `local.actions_map` with nested `dynamic "parameter"` and `dynamic "target"` blocks
- `dynamic "stop_condition"` — iterates `local.stop_conditions_map`, conditionally omitting `value` when `source == "none"`
- `log_configuration` — always present with `cloudwatch_logs_configuration`; `dynamic "s3_configuration"` conditionally included
- `dynamic "experiment_options"` — uses `local.experiment_options` (always present due to defaults in locals)

### Output Values (`outputs.tf`)

| Output | Source | Description |
|---|---|---|
| `experiment_template_id` | `aws_fis_experiment_template.main.id` | Template ID |
| `experiment_template_arn` | Constructed from data sources | Template ARN |
| `experiment_template_name` | `var.name` | Input name pass-through |
| `experiment_template_description` | `var.description` | Input description pass-through |
| `experiment_template_role_arn` | `var.role_arn` | Input role ARN pass-through |
| `experiment_template_tags` | `local.tags` | Merged tags applied to resource |
| `target_names` | `keys(local.targets_map)` | List of target names |
| `action_names` | `keys(local.actions_map)` | List of action names |
| `stop_condition_count` | `length(var.stop_conditions)` | Number of stop conditions |
| `cloudwatch_log_group_arn` | `var.cloudwatch_log_group_arn` | CloudWatch Log Group ARN |
| `module_version` | `local.module_version` | Module version string |

### Provider Configuration (`versions.tf`)

```hcl
terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 6.7.0"
    }
  }
}
```

The module does not declare a provider block itself — it inherits the provider from the calling configuration. This follows Terraform best practices for reusable modules.

## Data Models

### Terraform State Representation

The module manages a single resource in state: `aws_fis_experiment_template.main`. All dynamic blocks are flattened into the resource's state representation by Terraform.

### Input-to-Resource Mapping

```mermaid
graph LR
    subgraph Inputs
        A[var.targets]
        B[var.actions]
        C[var.stop_conditions]
        D[var.cloudwatch_log_group_arn]
        E[var.s3_log_configuration]
        F[var.experiment_options]
        G[var.tags]
    end

    subgraph Locals
        H[targets_map]
        I[actions_map]
        J[stop_conditions_map]
        K[experiment_options with defaults]
        L[tags with ModuleVersion]
    end

    subgraph Resource Blocks
        M[dynamic target blocks]
        N[dynamic action blocks]
        O[dynamic stop_condition blocks]
        P[log_configuration block]
        Q[dynamic experiment_options block]
    end

    A --> H --> M
    B --> I --> N
    C --> J --> O
    D --> P
    E --> P
    F --> K --> Q
    G --> L
```

### Key Transformations

1. **Lists to Maps**: `var.targets` and `var.actions` are converted from lists to maps keyed by `name` for stable `for_each` iteration. This ensures Terraform tracks resources by name rather than index, preventing unnecessary destroy/recreate cycles when list order changes.

2. **Stop Condition Indexing**: Stop conditions use `"stop-condition-${idx}"` keys since they lack a natural unique identifier. Reordering stop conditions will cause in-place updates but not resource recreation.

3. **Null Coalescing**: Optional nested collections (`resource_tags`, `filters`, `parameters`, `targets` within actions) use `!= null ? ... : []` or `!= null ? ... : {}` patterns to safely handle absent values in dynamic blocks.

4. **Experiment Options Defaults**: When `var.experiment_options` is `null`, locals provide safe defaults (`single-account`, `fail`). The dynamic block always renders since `local.experiment_options` is never null.


## Correctness Properties

*A property is a characteristic or behavior that should hold true across all valid executions of a system — essentially, a formal statement about what the system should do. Properties serve as the bridge between human-readable specifications and machine-verifiable correctness guarantees.*

### Property 1: Target configuration fidelity

*For any* list of target objects with arbitrary combinations of `resource_arns`, `resource_tags`, `filters`, and `parameters`, the resulting Terraform plan should contain exactly one target block per input target, and each block should faithfully reproduce the `name`, `resource_type`, `selection_mode`, and all optional attributes from the corresponding input.

**Validates: Requirements 2.1, 2.2, 2.3, 2.4, 2.5, 2.6**

### Property 2: Action configuration fidelity

*For any* list of action objects with arbitrary combinations of `description`, `parameters`, `start_after`, and `targets`, the resulting Terraform plan should contain exactly one action block per input action, and each block should faithfully reproduce the `name`, `action_id`, and all optional attributes from the corresponding input.

**Validates: Requirements 3.1, 3.2, 3.3, 3.4, 3.5, 3.6**

### Property 3: Stop condition mapping with conditional value

*For any* list of stop condition objects, the resulting plan should contain exactly one stop_condition block per input. For each block: the `source` attribute should match the input, the `value` attribute should equal the input `value` when `source` is `"aws:cloudwatch:alarm"`, and `value` should be null/omitted when `source` is `"none"`.

**Validates: Requirements 4.1, 4.2, 4.3, 4.4**

### Property 4: Mandatory CloudWatch log configuration

*For any* valid module input combination, the resulting plan should always contain a `log_configuration` block with a `cloudwatch_logs_configuration` sub-block whose `log_group_arn` matches the `cloudwatch_log_group_arn` input, and whose `log_schema_version` matches the input or defaults to `2`.

**Validates: Requirements 5.1, 5.2, 5.3**

### Property 5: Conditional S3 log configuration

*For any* module input where `s3_log_configuration` is non-null, the plan should include an `s3_configuration` block with matching `bucket_name` and `prefix`. *For any* input where `s3_log_configuration` is null, the plan should contain no `s3_configuration` block.

**Validates: Requirements 6.1, 6.2, 6.3**

### Property 6: Experiment options override with safe defaults

*For any* provided `experiment_options` object, the plan should contain an `experiment_options` block with the exact provided `account_targeting` and `empty_target_resolution_mode` values. When `experiment_options` is null, the block should default to `account_targeting = "single-account"` and `empty_target_resolution_mode = "fail"`.

**Validates: Requirements 7.1, 7.2, 7.3, 7.4**

### Property 7: Tag merge invariant

*For any* `tags` input map, the tags applied to the experiment template resource should be a superset of the input tags and should always include a `ModuleVersion` key equal to `local.module_version`.

**Validates: Requirements 8.1, 8.2**

### Property 8: Output pass-through correctness

*For any* valid module inputs, the outputs `experiment_template_name`, `experiment_template_description`, `experiment_template_role_arn`, and `cloudwatch_log_group_arn` should exactly equal the corresponding input variable values.

**Validates: Requirements 9.3, 9.4, 9.5, 9.10**

### Property 9: Derived output correctness

*For any* valid module inputs, `target_names` should equal the set of names from the `targets` input, `action_names` should equal the set of names from the `actions` input, `stop_condition_count` should equal the length of the `stop_conditions` input, and `experiment_template_tags` should equal the merged tags (input tags + ModuleVersion).

**Validates: Requirements 9.6, 9.7, 9.8, 9.9**

## Error Handling

Since the module delegates validation to the Terraform AWS provider (Requirement 1.4, 10.4), error handling is primarily at the Terraform plan/apply level:

| Error Scenario | Handling |
|---|---|
| Invalid `role_arn` format | AWS provider rejects during `terraform plan` |
| Invalid `action_id` | AWS API rejects during `terraform apply` |
| Invalid `selection_mode` value | AWS API rejects during `terraform apply` |
| Missing required variables | Terraform core rejects during `terraform plan` (no default = required) |
| Invalid `resource_type` for target | AWS API rejects during `terraform apply` |
| CloudWatch alarm ARN invalid for stop condition | AWS API rejects during `terraform apply` |
| S3 bucket doesn't exist for logging | AWS API rejects during `terraform apply` |
| Duplicate target names | `for_each` on `targets_map` will error if names collide (Terraform core) |
| Duplicate action names | `for_each` on `actions_map` will error if names collide (Terraform core) |
| `start_after` references non-existent action | AWS API rejects during `terraform apply` |

The module intentionally does not add custom error messages or validation blocks. This keeps the module thin and avoids validation logic that could drift from the AWS API's actual constraints.

### Duplicate Name Detection

The list-to-map transformation (`{ for t in var.targets : t.name => t }`) will cause a Terraform error if two targets share the same name. This is a desirable fail-fast behavior — FIS requires unique target names within a template. The same applies to action names.

## Testing Strategy

### Dual Testing Approach

The module uses both unit tests and property-based tests for comprehensive coverage:

- **Unit tests** (Terraform `terraform test` or Terratest): Verify specific examples, edge cases, and structural constraints
- **Property-based tests**: Verify universal properties across randomly generated inputs

### Unit Tests

Unit tests focus on:

1. **Structural checks**: Verify `variables.tf` has no validation blocks, `tags` has no default, expected files exist
2. **Example validation**: Run `terraform validate` on each example configuration
3. **Default behavior**: Verify experiment_options defaults when input is null
4. **Import support**: Document and verify import command syntax
5. **Edge cases**: Empty `resource_tags`, empty `filters`, single stop condition with `source = "none"`

### Property-Based Tests

Property-based tests use a Terraform plan-based testing approach. Since this is a Terraform module (HCL, not a general-purpose language), property-based testing is implemented by generating random valid input combinations and verifying the resulting `terraform plan` JSON output.

**Library**: Use a property-based testing framework in the test harness language (e.g., `fast-check` with TypeScript/Terratest, or `hypothesis` with Python, or Go's `rapid` with Terratest in Go).

**Configuration**: Each property test runs a minimum of 100 iterations with randomly generated inputs.

**Tag format**: Each test is tagged with a comment:
```
// Feature: fis-experiment-template, Property {number}: {property_text}
```

**Property test implementation mapping**:

| Property | Test Description |
|---|---|
| Property 1 | Generate random target lists, plan, verify target block count and attribute fidelity |
| Property 2 | Generate random action lists, plan, verify action block count and attribute fidelity |
| Property 3 | Generate random stop conditions (mix of "none" and "aws:cloudwatch:alarm"), plan, verify conditional value logic |
| Property 4 | Generate random valid inputs, plan, verify CloudWatch log config always present with correct ARN and schema version |
| Property 5 | Generate inputs with and without S3 config, plan, verify conditional inclusion |
| Property 6 | Generate inputs with and without experiment_options, plan, verify defaults and overrides |
| Property 7 | Generate random tag maps, plan, verify merged tags include all input tags plus ModuleVersion |
| Property 8 | Generate random name/description/role_arn/log_group_arn, plan, verify outputs match inputs |
| Property 9 | Generate random targets/actions/stop_conditions, plan, verify derived outputs |

Each correctness property is implemented by a single property-based test. Property tests and unit tests are complementary — unit tests catch concrete bugs in specific scenarios, property tests verify general correctness across the input space.


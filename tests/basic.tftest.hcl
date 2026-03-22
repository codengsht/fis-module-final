# Basic validation test for the FIS experiment template module
# Verifies the module can be planned with minimal valid inputs

mock_provider "aws" {}

variables {
  name        = "test-experiment"
  description = "Test experiment template"
  role_arn    = "arn:aws:iam::123456789012:role/test-fis-role"

  tags = {
    Environment = "test"
  }

  cloudwatch_log_group_arn = "arn:aws:logs:us-east-1:123456789012:log-group:/aws/fis/test:*"

  targets = [
    {
      name           = "test-target"
      resource_type  = "aws:ec2:instance"
      selection_mode = "ALL"
      resource_tags = [
        {
          key   = "Test"
          value = "true"
        }
      ]
    }
  ]

  actions = [
    {
      name      = "test-action"
      action_id = "aws:ec2:stop-instances"
      targets = [
        {
          key   = "Instances"
          value = "test-target"
        }
      ]
    }
  ]

  stop_conditions = [
    {
      source = "none"
    }
  ]
}

run "plan_basic_experiment" {
  command = plan

  assert {
    condition     = output.experiment_template_name == "test-experiment"
    error_message = "Expected experiment template name to be 'test-experiment'"
  }

  assert {
    condition     = output.experiment_template_description == "Test experiment template"
    error_message = "Expected experiment template description to match input"
  }

  assert {
    condition     = output.experiment_template_role_arn == "arn:aws:iam::123456789012:role/test-fis-role"
    error_message = "Expected role ARN to match input"
  }

  assert {
    condition     = output.cloudwatch_log_group_arn == "arn:aws:logs:us-east-1:123456789012:log-group:/aws/fis/test:*"
    error_message = "Expected CloudWatch log group ARN to match input"
  }

  assert {
    condition     = output.module_version == "1.0.0"
    error_message = "Expected module version to be 1.0.0"
  }

  assert {
    condition     = length(output.target_names) == 1
    error_message = "Expected exactly one target name"
  }

  assert {
    condition     = length(output.action_names) == 1
    error_message = "Expected exactly one action name"
  }

  assert {
    condition     = output.stop_condition_count == 1
    error_message = "Expected exactly one stop condition"
  }
}

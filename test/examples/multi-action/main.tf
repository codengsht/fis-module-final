provider "aws" {
  region = "us-east-1"
}

data "aws_iam_policy_document" "fis_assume_role" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["fis.amazonaws.com"]
    }
  }
}

data "aws_caller_identity" "current" {}

resource "aws_iam_role" "fis" {
  name_prefix        = "fis-terratest-multi-"
  assume_role_policy = data.aws_iam_policy_document.fis_assume_role.json
}

locals {
  unique_suffix = replace(aws_iam_role.fis.name, "fis-terratest-multi-", "")
}

module "fis" {
  source = "../../../"

  experiment_template_name = "test-multi-action-${local.unique_suffix}"
  description              = "Test experiment for multi-action scenario"
  role_arn                 = aws_iam_role.fis.arn
  tags                     = { Environment = "test" }

  targets = [
    {
      name           = "s3-target"
      resource_type  = "aws:s3:bucket"
      selection_mode = "ALL"
      resource_tags = [
        { key = "Name", value = "fake-bucket-test" }
      ]
    },
    {
      name           = "lambda-target"
      resource_type  = "aws:lambda:function"
      selection_mode = "ALL"
      resource_arns  = ["arn:aws:lambda:us-east-1:${data.aws_caller_identity.current.account_id}:function:fake-fn-test"]
    },
    {
      name           = "dynamodb-target"
      resource_type  = "aws:dynamodb:global-table"
      selection_mode = "ALL"
      resource_tags = [
        { key = "Name", value = "fake-global-table" }
      ]
    }
  ]

  actions = [
    {
      name      = "s3-pause-replication"
      action_id = "aws:s3:bucket-pause-replication"
      parameters = {
        duration = "PT5M"
        region   = "us-east-1"
      }
      targets = [{ key = "Buckets", value = "s3-target" }]
    },
    {
      name      = "lambda-add-delay"
      action_id = "aws:lambda:invocation-add-delay"
      parameters = {
        duration                 = "PT5M"
        startupDelayMilliseconds = "200"
        invocationPercentage     = "100"
      }
      targets = [{ key = "Functions", value = "lambda-target" }]
    },
    {
      name      = "dynamodb-pause-replication"
      action_id = "aws:dynamodb:global-table-pause-replication"
      parameters = {
        duration = "PT5M"
      }
      targets = [
        {
          key   = "Tables"
          value = "dynamodb-target"
        }
      ]
    }
  ]

  stop_conditions = [
    {
      source = "aws:cloudwatch:alarm"
      value  = "arn:aws:cloudwatch:us-east-1:${data.aws_caller_identity.current.account_id}:alarm:fake-alarm-1"
    },
    {
      source = "aws:cloudwatch:alarm"
      value  = "arn:aws:cloudwatch:us-east-1:${data.aws_caller_identity.current.account_id}:alarm:fake-alarm-2"
    }
  ]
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

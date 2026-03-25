provider "aws" {
  region = "us-east-1"
}

variable "kms_key_arn" {
  type        = string
  description = "KMS key ARN from shared fixtures"
}

variable "unique_id" {
  type        = string
  description = "Unique suffix for resource names to avoid collisions"
}

variable "role_arn" {
  type        = string
  description = "IAM role ARN for FIS from shared fixtures"
}

data "aws_caller_identity" "current" {}

module "fis" {
  source = "../../../"

  experiment_template_name = "test-s3-action-${var.unique_id}"
  description              = "Test experiment for S3 action"
  role_arn                 = var.role_arn
  cmk_key_arn_log_group    = var.kms_key_arn
  tags                     = { Environment = "test" }

  targets = [
    {
      name           = "s3-target"
      resource_type  = "aws:s3:bucket"
      selection_mode = "ALL"
      resource_tags = [
        { key = "Name", value = "fake-bucket-test" }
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
    }
  ]

  stop_conditions = [
    {
      source = "aws:cloudwatch:alarm"
      value  = "arn:aws:cloudwatch:us-east-1:${data.aws_caller_identity.current.account_id}:alarm:fake-alarm"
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

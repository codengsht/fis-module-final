data "aws_caller_identity" "main" {}
data "aws_region" "main" {}

locals {
  module_version = "1.0.0"

  tags = merge(var.tags, {
    Name          = var.experiment_template_name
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
resource "aws_fis_experiment_template" "main" {
  description = var.description
  role_arn    = var.role_arn

  dynamic "target" {
    for_each = local.targets_map
    content {
      name           = target.key
      resource_type  = target.value.resource_type
      selection_mode = target.value.selection_mode
      resource_arns  = target.value.resource_arns

      dynamic "resource_tag" {
        for_each = target.value.resource_tags != null ? target.value.resource_tags : []
        content {
          key   = resource_tag.value.key
          value = resource_tag.value.value
        }
      }

      dynamic "filter" {
        for_each = target.value.filters != null ? target.value.filters : []
        content {
          path   = filter.value.path
          values = filter.value.values
        }
      }

      parameters = target.value.parameters
    }
  }

  dynamic "action" {
    for_each = local.actions_map
    content {
      name      = action.key
      action_id = action.value.action_id

      dynamic "parameter" {
        for_each = action.value.parameters != null ? action.value.parameters : {}
        content {
          key   = parameter.key
          value = parameter.value
        }
      }

      dynamic "target" {
        for_each = action.value.targets != null ? action.value.targets : []
        content {
          key   = target.value.key
          value = target.value.value
        }
      }

      start_after = action.value.start_after
      description = action.value.description
    }
  }

  dynamic "stop_condition" {
    for_each = local.stop_conditions_map
    content {
      source = stop_condition.value.source
      value  = stop_condition.value.source != "none" ? stop_condition.value.value : null
    }
  }

  log_configuration {
    log_schema_version = var.log_schema_version

    cloudwatch_logs_configuration {
      log_group_arn = "${aws_cloudwatch_log_group.fis_experiment_log_group.arn}:*"
    }

    dynamic "s3_configuration" {
      for_each = var.s3_log_configuration != null ? [var.s3_log_configuration] : []
      content {
        bucket_name = s3_configuration.value.bucket_name
        prefix      = s3_configuration.value.prefix
      }
    }
  }

  dynamic "experiment_options" {
    for_each = local.experiment_options != null ? [local.experiment_options] : []
    content {
      account_targeting            = experiment_options.value.account_targeting
      empty_target_resolution_mode = experiment_options.value.empty_target_resolution_mode
    }
  }

  tags = local.tags
}

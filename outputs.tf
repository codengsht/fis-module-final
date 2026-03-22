output "experiment_template_id" {
  description = "The ID of the FIS experiment template"
  value       = aws_fis_experiment_template.main.id
}

output "experiment_template_arn" {
  description = "The ARN of the FIS experiment template"
  value       = "arn:aws:fis:${data.aws_region.main.name}:${data.aws_caller_identity.main.account_id}:experiment-template/${aws_fis_experiment_template.main.id}"
}

output "experiment_template_name" {
  description = "The name of the experiment template"
  value       = var.name
}

output "experiment_template_description" {
  description = "The description of the experiment template"
  value       = var.description
}

output "experiment_template_role_arn" {
  description = "The IAM role ARN used by the experiment template"
  value       = var.role_arn
}

output "experiment_template_tags" {
  description = "The tags applied to the experiment template"
  value       = local.tags
}

output "target_names" {
  description = "List of target names configured in the experiment template"
  value       = keys(local.targets_map)
}

output "action_names" {
  description = "List of action names configured in the experiment template"
  value       = keys(local.actions_map)
}

output "stop_condition_count" {
  description = "The number of stop conditions configured"
  value       = length(var.stop_conditions)
}

output "cloudwatch_log_group_arn" {
  description = "The CloudWatch Log Group ARN used for experiment logging"
  value       = var.cloudwatch_log_group_arn
}

output "module_version" {
  description = "The version of this module"
  value       = local.module_version
}

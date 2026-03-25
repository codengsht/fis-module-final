resource "aws_cloudwatch_log_group" "fis_experiment_log_group" {
  name = "/fis/${var.experiment_template_name}"
  kms_key_id = var.cmk_key_arn_log_group
  retention_in_days = var.cloudwatch_log_group_retention_days
}

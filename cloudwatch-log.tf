resource "aws_cloudwatch_log_group" "fis_experiment_log_group" {
  name              = "/fis/${var.experiment_template_name}"
  retention_in_days = var.cloudwatch_log_group_retention_days
}

terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 6.7.0"
    }
  }
}

provider "aws" {
  region = "us-east-1"
}

resource "aws_cloudwatch_log_group" "fis_experiments" {
  name              = "/aws/fis/integration-response"
  retention_in_days = 30
}

resource "aws_iam_role" "fis" {
  name = "fis-integration-response"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = "fis.amazonaws.com"
        }
        Action = "sts:AssumeRole"
      }
    ]
  })
}

resource "aws_cloudwatch_metric_alarm" "fis_integration_response_alarm" {
  alarm_name          = "fis-integration-response-errors"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 1
  metric_name         = "Errors"
  namespace           = "AWS/Lambda"
  period              = 60
  statistic           = "Sum"
  threshold           = 10
  alarm_description   = "Stop FIS experiment if Lambda errors exceed threshold"
}

module "integration_response_fis" {
  source = "../../../"

  name        = "integration-response"
  description = "FIS integration error POC test update"
  region      = "us-east-1"
  role_arn    = aws_iam_role.fis.arn

  tags = {
    Environment = "development"
    Project     = "chaos-engineering"
  }

  targets = [
    {
      name           = "Functions-Target-1"
      resource_type  = "aws:lambda:function"
      selection_mode = "ALL"
      resource_arns  = ["arn:aws:lambda:us-east-1:930215424959:function:fis-lambda"]
      parameters     = {}
    }
  ]

  actions = [
    {
      name        = "integration-response"
      action_id   = "aws:lambda:invocation-http-integration-response"
      description = null
      start_after = []
      parameters = {
        contentTypeHeader    = "application/json"
        duration             = "PT2M"
        invocationPercentage = "100"
        preventExecution     = "true"
        statusCode           = "403"
      }
      targets = [
        {
          key   = "Functions"
          value = "Functions-Target-1"
        }
      ]
    }
  ]

  stop_conditions = [
    {
      source = "aws:cloudwatch:alarm"
      value  = aws_cloudwatch_metric_alarm.fis_integration_response_alarm.arn
    }
  ]

  cloudwatch_log_group_arn = aws_cloudwatch_log_group.fis_experiments.arn
  log_schema_version       = 2

  experiment_options = {
    account_targeting            = "single-account"
    empty_target_resolution_mode = "fail"
  }
}

output "experiment_template_role_arn" {
  value = module.integration_response_fis.experiment_template_role_arn
}

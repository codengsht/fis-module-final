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

resource "aws_cloudwatch_log_group" "fis" {
  name              = "/aws/fis/lambda-fault-injection"
  retention_in_days = 30
}

resource "aws_iam_role" "fis" {
  name = "fis-lambda-fault-injection"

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

resource "aws_cloudwatch_metric_alarm" "lambda_errors" {
  alarm_name          = "fis-lambda-fault-injection-errors"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 1
  metric_name         = "Errors"
  namespace           = "AWS/Lambda"
  period              = 60
  statistic           = "Sum"
  threshold           = 10
  alarm_description   = "Stop FIS experiment if Lambda errors exceed threshold"
}

module "lambda_fault_injection" {
  source = "../../"

  name        = "lambda-fault-injection"
  description = "Lambda fault injection experiment"
  role_arn    = aws_iam_role.fis.arn
  region      = "us-east-1"

  tags = {
    Environment = "development"
    Project     = "chaos-engineering"
  }

  targets = [
    {
      name           = "lambda-functions"
      resource_type  = "aws:lambda:function"
      selection_mode = "ALL"
      resource_tags = [
        {
          key   = "ChaosTarget"
          value = "true"
        }
      ]
    }
  ]

  actions = [
    {
      name      = "add-invocation-delay"
      action_id = "aws:lambda:invocation-add-delay"
      parameters = {
        duration          = "PT5M"
        delayMilliseconds = "500"
      }
      targets = [
        {
          key   = "Functions"
          value = "lambda-functions"
        }
      ]
    }
  ]

  stop_conditions = [
    {
      source = "aws:cloudwatch:alarm"
      value  = aws_cloudwatch_metric_alarm.lambda_errors.arn
    }
  ]

  cloudwatch_log_group_arn = aws_cloudwatch_log_group.fis.arn
}

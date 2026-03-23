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
  name              = "/aws/fis/basic-ec2-stop"
  retention_in_days = 30
}

resource "aws_iam_role" "fis" {
  name = "fis-basic-ec2-stop"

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

resource "aws_cloudwatch_metric_alarm" "high_cpu" {
  alarm_name          = "fis-basic-ec2-stop-high-cpu"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 1
  metric_name         = "CPUUtilization"
  namespace           = "AWS/EC2"
  period              = 60
  statistic           = "Average"
  threshold           = 90
  alarm_description   = "Stop FIS experiment if CPU exceeds 90%"
}

module "ec2_stop_experiment" {
  source = "../../"

  name        = "basic-ec2-stop"
  description = "Basic EC2 instance stop experiment"
  role_arn    = aws_iam_role.fis.arn
  region      = "us-east-1"

  tags = {
    Environment = "development"
    Project     = "chaos-engineering"
  }

  targets = [
    {
      name           = "ec2-instances"
      resource_type  = "aws:ec2:instance"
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
      name      = "stop-instances"
      action_id = "aws:ec2:stop-instances"
      targets = [
        {
          key   = "Instances"
          value = "ec2-instances"
        }
      ]
    }
  ]

  stop_conditions = [
    {
      source = "aws:cloudwatch:alarm"
      value  = aws_cloudwatch_metric_alarm.high_cpu.arn
    }
  ]

  cloudwatch_log_group_arn = aws_cloudwatch_log_group.fis.arn
}

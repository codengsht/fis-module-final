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
  name              = "/aws/fis/network-latency-ssm"
  retention_in_days = 30
}

resource "aws_iam_role" "fis" {
  name = "fis-network-latency-ssm"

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

resource "aws_cloudwatch_metric_alarm" "high_latency" {
  alarm_name          = "fis-network-latency-ssm-high-latency"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 1
  metric_name         = "NetworkOut"
  namespace           = "AWS/EC2"
  period              = 60
  statistic           = "Average"
  threshold           = 1000000
  alarm_description   = "Stop FIS experiment if network output exceeds threshold"
}

module "network_latency_experiment" {
  source = "../../"

  name        = "network-latency-ssm"
  description = "Network latency injection via SSM"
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
      name      = "inject-network-latency"
      action_id = "aws:ssm:send-command"
      parameters = {
        documentArn = "arn:aws:ssm:us-east-1::document/AWSFIS-Run-Network-Latency"
        documentParameters = jsonencode({
          delayMilliseconds = "200"
          durationSeconds   = "300"
          interface         = "eth0"
        })
        duration = "PT5M"
      }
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
      value  = aws_cloudwatch_metric_alarm.high_latency.arn
    }
  ]

  cloudwatch_log_group_arn = aws_cloudwatch_log_group.fis.arn
}

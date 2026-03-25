provider "aws" {
  region = "us-east-1"
}

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

data "aws_iam_policy_document" "kms_policy" {
  statement {
    sid    = "AllowRootAccess"
    effect = "Allow"

    principals {
      type        = "AWS"
      identifiers = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"]
    }

    actions   = ["kms:*"]
    resources = ["*"]
  }

  statement {
    sid    = "AllowCloudWatchLogs"
    effect = "Allow"

    principals {
      type        = "Service"
      identifiers = ["logs.${data.aws_region.current.region}.amazonaws.com"]
    }

    actions = [
      "kms:Encrypt",
      "kms:Decrypt",
      "kms:GenerateDataKey*",
      "kms:DescribeKey",
      "kms:ReEncrypt*",
    ]

    resources = ["*"]
  }
}

resource "aws_kms_key" "test" {
  description             = "Shared KMS key for FIS terratest suite"
  deletion_window_in_days = 7
  policy                  = data.aws_iam_policy_document.kms_policy.json
}

# Minimal IAM role for FIS experiment templates.
# FIS validates role_arn at template creation time, so a real role is required.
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

resource "aws_iam_role" "fis" {
  name               = "fis-terratest-role"
  assume_role_policy = data.aws_iam_policy_document.fis_assume_role.json
}

output "kms_key_arn" {
  value = aws_kms_key.test.arn
}

output "fis_role_arn" {
  value = aws_iam_role.fis.arn
}

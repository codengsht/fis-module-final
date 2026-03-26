provider "aws" {
  region = "us-east-1"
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

output "fis_role_arn" {
  value = aws_iam_role.fis.arn
}

variable "experiment_template_name" {
  type        = string
  description = "Name for the experiment template"
}

variable "description" {
  type        = string
  description = "Description of the experiment template"
}

variable "region" {
  type        = string
  description = "AWS region for the experiment template"
  default     = null

  validation {
    condition     = var.region == null || contains(["us-east-1", "us-west-2"], var.region)
    error_message = "Region must be us-east-1 or us-west-2."
  }
}

variable "role_arn" {
  type        = string
  description = "IAM role ARN for FIS to assume during experiments"
}

variable "tags" {
  type        = map(string)
  description = "Tags to apply to the experiment template"
}

variable "targets" {
  type = list(object({
    name           = string
    resource_type  = string
    selection_mode = string
    resource_arns  = optional(list(string), null)
    resource_tags = optional(list(object({
      key   = string
      value = string
    })), null)
    filters = optional(list(object({
      path   = string
      values = list(string)
    })), null)
    parameters = optional(map(string), null)
  }))
  description = "List of target definitions for the experiment template"
}

variable "actions" {
  type = list(object({
    name        = string
    action_id   = string
    description = optional(string, null)
    start_after = optional(list(string), null)
    parameters  = optional(map(string), null)
    targets = optional(list(object({
      key   = string
      value = string
    })), null)
  }))
  description = "List of action definitions for the experiment template"
}

variable "stop_conditions" {
  type = list(object({
    source = string
    value  = optional(string, null)
  }))
  description = "List of stop condition definitions for the experiment template"
}

variable "log_schema_version" {
  type        = number
  default     = 2
  description = "Log schema version for experiment logging"
}

variable "s3_log_configuration" {
  type = object({
    bucket_name = string
    prefix      = optional(string, null)
  })
  default     = null
  description = "Optional S3 logging configuration for the experiment template"
}

variable "experiment_options" {
  type = object({
    account_targeting            = optional(string, "single-account")
    empty_target_resolution_mode = optional(string, "fail")
  })
  default     = null
  description = "Override experiment options (defaults to single-account targeting and fail on empty targets)"
}

variable "cloudwatch_log_group_retention_days" {
  description = "value"
  default = 1
}

variable "cmk_key_arn_log_group"{
  description = "The arn of the cmk for the kms encryption of log group"
  type = string
}
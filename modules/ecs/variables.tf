variable "name_prefix" {
  type = string
}

variable "table_arn" {
  type = string
}

variable "bucket_arn" {
  type = string
}

variable "queue_arn" {
  type = string
}

variable "tags" {
  type    = map(string)
  default = {}
}
variable "region" {
  type    = string
  default = "ap-southeast-2"
}

variable "api_image" {
  type = string
}

variable "worker_image" {
  type = string
}

variable "bucket_name" {
  type = string
}

variable "table_name" {
  type = string
}

variable "queue_url" {
  type = string
}

variable "log_retention_days" {
  type    = number
  default = 7
}
variable "vpc_id" {
  type = string
}

variable "public_subnet_ids" {
  type = list(string)
}

variable "api_desired_count" {
  type    = number
  default = 1
}

variable "worker_desired_count" {
  type    = number
  default = 1
}
variable "private_subnet_ids" {
  type = list(string)
}

variable "ecr_repository_arns" {
  type = list(string)
}

variable "kms_key_arn" {
  description = "ARN of the customer-managed KMS key used by the pipeline"
  type        = string
}

variable "permissions_boundary_arn" {
  type = string
}

variable "alb_ingress_prefix_list_id" {
  description = "Optional managed prefix list ID allowed into the ALB on port 80 (defaults to 0.0.0.0/0)"
  type        = string
  default     = null
}

variable "vpc_cidr" {
  type = string
}

variable "s3_prefix_list_id" {
  type = string
}

variable "dynamodb_prefix_list_id" {
  type = string
}


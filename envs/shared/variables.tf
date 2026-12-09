variable "region" {
  type    = string
  default = "ap-southeast-2"
}

variable "github_repo" {
  description = "GitHub repository allowed to assume the CI role, as owner/name"
  type        = string
  default     = "Rohanchauhan98/aws-multi-env-cloud-platform"
}

variable "ecr_repository_names" {
  description = "ECR repositories the CI role may push images to"
  type        = list(string)
  default     = ["dev-api", "dev-worker"]
}

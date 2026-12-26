variable "enable_web" {
  description = "Create the S3 + CloudFront frontend. Needs a CloudFront-verified AWS account."
  type        = bool
  default     = false
}

module "web" {
  count       = var.enable_web ? 1 : 0
  source      = "../../modules/web"
  name_prefix = "dev"
  api_domain  = module.ecs.alb_dns_name
  index_file  = "${path.root}/../../app/web/index.html"
}

output "web_url" {
  value = one(module.web[*].url)
}

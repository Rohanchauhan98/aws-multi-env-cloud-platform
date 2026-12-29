variable "enable_web" {
  description = "Create the S3 + CloudFront frontend. Needs a CloudFront-verified AWS account."
  type        = bool
  default     = true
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

resource "aws_s3_bucket_cors_configuration" "uploads_web" {
  count  = var.enable_web ? 1 : 0
  bucket = module.pipeline.bucket_name

  cors_rule {
    allowed_methods = ["POST"]
    allowed_origins = [module.web[0].url]
    allowed_headers = ["*"]
    max_age_seconds = 3000
  }
}
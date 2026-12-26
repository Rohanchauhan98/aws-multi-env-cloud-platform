module "web" {
  source      = "../../modules/web"
  name_prefix = "dev"
  api_domain  = module.ecs.alb_dns_name
  index_file  = "${path.root}/../../app/web/index.html"
}

output "web_url" {
  value = module.web.url
}

provider "aws" {
  region = "ap-southeast-2"
}

data "aws_ecr_repository" "app" {
  for_each = toset(["api", "worker"])
  name     = "dev-${each.key}"
}

locals {
  image_tag = "f32d5f4"
  tags = {
    Project     = "multi-env-cloud-platform"
    ManagedBy   = "terraform"
    Environment = "prod"
  }
}

module "network" {
  source   = "../../modules/network"
  env_name = "prod"
  vpc_cidr = "10.20.0.0/16"

  enable_nat_gateway          = var.enable_nat_gateway
  interface_endpoint_services = var.interface_endpoint_services

  tags = local.tags
}

module "pipeline" {
  source        = "../../modules/pipeline"
  env_name      = "prod"
  force_destroy = false
  enable_pitr   = true

  tags = local.tags
}

module "ecs" {
  source      = "../../modules/ecs"
  name_prefix = "prod"

  vpc_id                  = module.network.vpc_id
  public_subnet_ids       = module.network.public_subnet_ids
  private_subnet_ids      = module.network.private_subnet_ids
  vpc_cidr                = module.network.vpc_cidr
  s3_prefix_list_id       = module.network.s3_prefix_list_id
  dynamodb_prefix_list_id = module.network.dynamodb_prefix_list_id

  table_arn   = module.pipeline.table_arn
  table_name  = module.pipeline.table_name
  bucket_arn  = module.pipeline.bucket_arn
  bucket_name = module.pipeline.bucket_name
  queue_arn   = module.pipeline.queue_arn
  queue_url   = module.pipeline.queue_url

  ecr_repository_arns      = [for r in data.aws_ecr_repository.app : r.arn]
  kms_key_arn              = module.pipeline.kms_key_arn
  permissions_boundary_arn = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:policy/prod-role-boundary"

  api_image    = "${data.aws_ecr_repository.app["api"].repository_url}:${local.image_tag}"
  worker_image = "${data.aws_ecr_repository.app["worker"].repository_url}:${local.image_tag}"

  tags = local.tags
}

data "aws_caller_identity" "current" {}

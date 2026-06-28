# ---------------------------------------------------------------------------
# 개발 환경
# 개발 및 테스트를 위한 비용 최적화 구성
#
# 운영 환경과의 주요 차이점:
# - NAT Gateway 1개만 사용 (비용 절감)
# - 앱 노드에 스팟 인스턴스 사용
# - API 엔드포인트 퍼블릭 액세스 활성화
# - 최소한의 레플리카 수
# ---------------------------------------------------------------------------

terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.40"
    }
    tls = {
      source  = "hashicorp/tls"
      version = "~> 4.0"
    }
  }
}

provider "aws" {
  region = var.region

  default_tags {
    tags = {
      Project = var.project_name
      Environment = var.environment
      ManagedBy = "terraform"
    }
  }
}

# Local values

locals {
  cluster_name = "${var.project_name}-${var.environment}"
}

# IAM (created first, no cluster dependency)

module "iam" {
  source = "../../modules/iam"

  cluster_name = local.cluster_name
  oidc_provider_arn = module.eks.oidc_provider_arn
  oidc_provider_url = module.eks.oidc_provider_url
}

# VPC

module "vpc" {
  source = "../../modules/network"

  cluster_name = local.cluster_name
  vpc_cidr = var.vpc_cidr
  az_count = var.az_count
  single_nat_gateway = var.single_nat_gateway
}

# EKS

module "eks" {
  source = "../../modules/eks"

  cluster_name = local.cluster_name
  cluster_version = var.cluster_version
  vpc_id = module.vpc.vpc_id
  private_subnet_ids = module.vpc.private_subnet_ids
  cluster_role_arn = module.iam.cluster_role_arn
  node_role_arn = module.iam.node_role_arn
  ebs_csi_role_arn = module.iam.ebs_csi_role_arn
  endpoint_public_access = var.endpoint_public_access

  # System nodes: On-Demand (always stable)
  system_instance_types = var.system_instance_types
  system_node_count = var.system_node_count

  # App nodes: Spot (cost saving in dev)
  app_capacity_type = var.app_capacity_type
  app_instance_types = var.app_instance_types
  app_node_desired = var.app_node_desired
  app_node_min = var.app_node_min
  app_node_max = var.app_node_max
}

# ECR Repositories (for sample apps)

resource "aws_ecr_repository" "apps" {
  for_each = toset(var.ecr_repositories)

  name = "${var.project_name}/${each.key}"
  image_tag_mutability = "IMMUTABLE"
  force_delete = var.environment == "dev" ? true : false

  image_scanning_configuration {
    scan_on_push = true
  }

  encryption_configuration {
    encryption_type = "AES256"
  }
}

resource "aws_ecr_lifecycle_policy" "apps" {
  for_each = toset(var.ecr_repositories)

  repository = aws_ecr_repository.apps[each.key].name

  policy = jsonencode({
    rules = [{
      rulePriority = 1
      description = "Keep last 10 images"
      selection = {
        tagStatus = "any"
        countType = "imageCountMoreThan"
        countNumber = 10
      }
      action = {
        type = "expire"
      }
    }]
  })
}

# ---------------------------------------------------------------------------
# EKS 모듈
# 구성 가능한 노드 그룹을 포함한 관리형 Kubernetes 클러스터
#
# 설계 결정 사항:
# - 운영 간소화를 위한 관리형 노드 그룹 사용
# - 시스템 노드 그룹(온디맨드) + 앱 노드 그룹(개발 환경에서 스팟 사용)
# - 파드 수준 IAM을 위한 IRSA 활성화 (노드 수준의 광범위한 권한 방지)
# - 개발 환경에서는 퍼블릭 엔드포인트, 운영 환경에서는 프라이빗 전용
# ---------------------------------------------------------------------------

# EKS Cluster

resource "aws_eks_cluster" "main" {
  name = var.cluster_name
  version = var.cluster_version
  role_arn = var.cluster_role_arn

  vpc_config {
    subnet_ids = var.private_subnet_ids
    endpoint_private_access = true
    endpoint_public_access = var.endpoint_public_access
    public_access_cidrs = var.endpoint_public_access ? var.public_access_cidrs : []
    security_group_ids = [aws_security_group.cluster.id]
  }

  tags = {
    Name = var.cluster_name
  }

  depends_on = [var.cluster_role_arn]
}

# Cluster Security Group

resource "aws_security_group" "cluster" {
  name_prefix = "${var.cluster_name}-cluster-"
  description = "EKS cluster security group"
  vpc_id = var.vpc_id

  tags = {
    Name = "${var.cluster_name}-cluster-sg"
  }

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_security_group_rule" "cluster_egress" {
  type = "egress"
  from_port = 0
  to_port = 0
  protocol = "-1"
  cidr_blocks = ["0.0.0.0/0"]
  security_group_id = aws_security_group.cluster.id
  description = "Allow all outbound"
}

# System Node Group (On-Demand, always stable)
# Runs: CoreDNS, kube-proxy, ArgoCD, monitoring agents

resource "aws_eks_node_group" "system" {
  cluster_name = aws_eks_cluster.main.name
  node_group_name = "${var.cluster_name}-system"
  node_role_arn = var.node_role_arn
  subnet_ids = var.private_subnet_ids

  capacity_type = "ON_DEMAND"
  instance_types = var.system_instance_types

  scaling_config {
    desired_size = var.system_node_count
    max_size = var.system_node_count + 1
    min_size = var.system_node_count
  }

  update_config {
    max_unavailable = 1
  }

  labels = {
    role = "system"
  }

  taint {
    key = "CriticalAddonsOnly"
    value  = "true"
    effect = "PREFER_NO_SCHEDULE"
  }

  tags = {
    Name = "${var.cluster_name}-system-node"
    NodeType = "system"
  }

  lifecycle {
    ignore_changes = [scaling_config[0].desired_size]
  }
}

# App Node Group (Spot for dev, On-Demand for prod)
# Runs: Application workloads

resource "aws_eks_node_group" "app" {
  cluster_name = aws_eks_cluster.main.name
  node_group_name = "${var.cluster_name}-app"
  node_role_arn = var.node_role_arn
  subnet_ids = var.private_subnet_ids

  capacity_type = var.app_capacity_type
  instance_types = var.app_instance_types

  scaling_config {
    desired_size = var.app_node_desired
    max_size = var.app_node_max
    min_size = var.app_node_min
  }

  update_config {
    max_unavailable = 1
  }

  labels = {
    role = "app"
  }

  tags = {
    Name = "${var.cluster_name}-app-node"
    NodeType = "app"
  }

  lifecycle {
    ignore_changes = [scaling_config[0].desired_size]
  }
}

# OIDC Provider (for IRSA - IAM Roles for Service Accounts)

data "tls_certificate" "cluster" {
  url = aws_eks_cluster.main.identity[0].oidc[0].issuer
}

resource "aws_iam_openid_connect_provider" "cluster" {
  client_id_list = ["sts.amazonaws.com"]
  thumbprint_list = [data.tls_certificate.cluster.certificates[0].sha1_fingerprint]
  url = aws_eks_cluster.main.identity[0].oidc[0].issuer

  tags = {
    Name = "${var.cluster_name}-oidc"
  }
}

# EKS Addons

resource "aws_eks_addon" "vpc_cni" {
  cluster_name = aws_eks_cluster.main.name
  addon_name = "vpc-cni"
  resolve_conflicts_on_update = "OVERWRITE"
}

resource "aws_eks_addon" "coredns" {
  cluster_name = aws_eks_cluster.main.name
  addon_name = "coredns"
  resolve_conflicts_on_update = "OVERWRITE"

  depends_on = [aws_eks_node_group.system]
}

resource "aws_eks_addon" "kube_proxy" {
  cluster_name = aws_eks_cluster.main.name
  addon_name = "kube-proxy"
  resolve_conflicts_on_update = "OVERWRITE"
}

resource "aws_eks_addon" "ebs_csi" {
  cluster_name = aws_eks_cluster.main.name
  addon_name = "aws-ebs-csi-driver"
  service_account_role_arn = var.ebs_csi_role_arn
  resolve_conflicts_on_update = "OVERWRITE"

  depends_on = [aws_eks_node_group.system]
}

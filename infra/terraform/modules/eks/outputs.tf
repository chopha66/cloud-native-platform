output "cluster_id" {
  description = "EKS cluster ID"
  value = aws_eks_cluster.main.id
}

output "cluster_name" {
  description = "EKS cluster name"
  value = aws_eks_cluster.main.name
}

output "cluster_endpoint" {
  description = "EKS cluster API endpoint"
  value = aws_eks_cluster.main.endpoint
}

output "cluster_ca_certificate" {
  description = "Base64 encoded cluster CA certificate"
  value = aws_eks_cluster.main.certificate_authority[0].data
}

output "cluster_security_group_id" {
  description = "Cluster security group ID"
  value = aws_security_group.cluster.id
}

output "oidc_provider_arn" {
  description = "OIDC provider ARN for IRSA"
  value = aws_iam_openid_connect_provider.cluster.arn
}

output "oidc_provider_url" {
  description = "OIDC provider URL (without https://)"
  value = replace(aws_eks_cluster.main.identity[0].oidc[0].issuer, "https://", "")
}

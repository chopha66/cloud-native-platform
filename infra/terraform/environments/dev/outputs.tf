output "vpc_id" {
  description = "VPC ID"
  value       = module.vpc.vpc_id
}

output "cluster_name" {
  description = "EKS cluster name"
  value       = module.eks.cluster_name
}

output "cluster_endpoint" {
  description = "EKS cluster endpoint"
  value       = module.eks.cluster_endpoint
}

output "configure_kubectl" {
  description = "Command to configure kubectl"
  value       = "aws eks update-kubeconfig --region ${var.region} --name ${module.eks.cluster_name}"
}

output "ecr_repositories" {
  description = "ECR repository URLs"
  value       = { for k, v in aws_ecr_repository.apps : k => v.repository_url }
}

output "alb_controller_role_arn" {
  description = "ALB Controller IRSA role ARN (for Helm values)"
  value       = module.iam.alb_controller_role_arn
}

output "external_dns_role_arn" {
  description = "External DNS IRSA role ARN (for Helm values)"
  value       = module.iam.external_dns_role_arn
}

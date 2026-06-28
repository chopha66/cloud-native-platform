output "cluster_role_arn" {
  description = "EKS cluster IAM role ARN"
  value = aws_iam_role.cluster.arn
}

output "node_role_arn" {
  description = "EKS node IAM role ARN"
  value = aws_iam_role.node.arn
}

output "ebs_csi_role_arn" {
  description = "EBS CSI driver IRSA role ARN"
  value = aws_iam_role.ebs_csi.arn
}

output "alb_controller_role_arn" {
  description = "ALB Controller IRSA role ARN"
  value = aws_iam_role.alb_controller.arn
}

output "external_dns_role_arn" {
  description = "External DNS IRSA role ARN"
  value = aws_iam_role.external_dns.arn
}

variable "cluster_name" {
  description = "EKS cluster name"
  type = string
}

variable "oidc_provider_arn" {
  description = "EKS OIDC provider ARN"
  type = string
  default = ""
}

variable "oidc_provider_url" {
  description = "EKS OIDC provider URL (without https://)"
  type = string
  default = ""
}

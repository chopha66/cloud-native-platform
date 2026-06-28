variable "cluster_name" {
  description = "Name of the EKS cluster (used for resource naming and K8s tags)"
  type = string
  default = "cnp"
}

variable "vpc_cidr" {
  description = "CIDR block for the VPC"
  type = string
  default = "10.0.0.0/16"
}

variable "az_count" {
  description = "Number of availability zones to use"
  type = number
  default = 2 # 기본 2AZ
  validation {
    condition = var.az_count >= 2 && var.az_count <= 3
    error_message = "AZ count must be 2 or 3."
  }
}

variable "single_nat_gateway" {
  description = "Use a single NAT Gateway (cost saving for dev)"
  type = bool
  default = true
}

variable "cluster_name" {
  description = "EKS cluster name"
  type = string
}

variable "cluster_version" {
  description = "Kubernetes version"
  type = string
  default = "1.35"
}

variable "vpc_id" {
  description = "VPC ID where EKS is deployed"
  type = string
}

variable "private_subnet_ids" {
  description = "Private subnet IDs for EKS nodes"
  type = list(string)
}

variable "cluster_role_arn" {
  description = "IAM role ARN for EKS cluster"
  type = string
}

variable "node_role_arn" {
  description = "IAM role ARN for EKS nodes"
  type = string
}

variable "ebs_csi_role_arn" {
  description = "IAM role ARN for EBS CSI driver (IRSA)"
  type = string
}

# --- Endpoint Access ---

variable "endpoint_public_access" {
  description = "Enable public API endpoint (true for dev, false for prod)"
  type = bool
  default = true
}

variable "public_access_cidrs" {
  description = "CIDR blocks allowed to access the public endpoint"
  type = list(string)
  default = ["0.0.0.0/0"]
}

# --- System Node Group ---

variable "system_instance_types" {
  description = "Instance types for system node group"
  type = list(string)
  default = ["t3.medium"]
}

variable "system_node_count" {
  description = "Number of system nodes"
  type = number
  default = 1
}

# --- App Node Group ---

variable "app_capacity_type" {
  description = "Capacity type: ON_DEMAND or SPOT"
  type = string
  default = "SPOT"

  validation {
    condition = contains(["ON_DEMAND", "SPOT"], var.app_capacity_type)
    error_message = "Capacity type must be ON_DEMAND or SPOT."
  }
}

variable "app_instance_types" {
  description = "Instance types for app node group (multiple for Spot diversification)"
  type = list(string)
  default = ["t3.medium", "t3a.medium", "t3.large"]
}

variable "app_node_desired" {
  description = "Desired number of app nodes"
  type = number
  default = 1
}

variable "app_node_min" {
  description = "Minimum number of app nodes"
  type = number
  default = 1
}

variable "app_node_max" {
  description = "Maximum number of app nodes"
  type = number
  default = 3
}

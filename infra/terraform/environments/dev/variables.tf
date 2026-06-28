variable "region" {
  description = "AWS region"
  type = string
}

variable "project_name" {
  description = "Project name for resource naming"
  type = string
}

variable "environment" {
  description = "Environment name (dev/prod)"
  type = string
}

# --- VPC ---

variable "vpc_cidr" {
  description = "VPC CIDR block"
  type = string
}

variable "az_count" {
  description = "Number of availability zones"
  type = number
}

variable "single_nat_gateway" {
  description = "Use single NAT Gateway (cost saving)"
  type = bool
}

# --- EKS ---

variable "cluster_version" {
  description = "Kubernetes version"
  type = string
}

variable "endpoint_public_access" {
  description = "Enable public API endpoint"
  type = bool
}

variable "system_instance_types" {
  description = "Instance types for system nodes"
  type = list(string)
}

variable "system_node_count" {
  description = "Number of system nodes"
  type = number
}

variable "app_capacity_type" {
  description = "ON_DEMAND or SPOT for app nodes"
  type = string
}

variable "app_instance_types" {
  description = "Instance types for app nodes"
  type = list(string)
}

variable "app_node_desired" {
  type = number
}

variable "app_node_min" {
  type = number
}

variable "app_node_max" {
  type = number
}

# --- ECR ---

variable "ecr_repositories" {
  description = "ECR repository names for sample apps"
  type = list(string)
  default = []
}

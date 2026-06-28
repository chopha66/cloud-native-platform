# ---------------------------------------------------------------------------
# Dev Environment Configuration
# Optimized for cost: Spot instances, single NAT, minimal replicas
# ---------------------------------------------------------------------------

region = "ap-northeast-2"
project_name = "cnp"
environment = "dev"

# --- VPC ---
vpc_cidr = "10.0.0.0/16"
az_count = 2 # 2 AZ is enough for dev
single_nat_gateway = true # Save ~$32/month
enable_flow_logs   = false # Not needed in dev

# --- EKS ---
cluster_version = "1.35"
endpoint_public_access = true # Convenient for dev access

system_instance_types = ["t3.medium"]
system_node_count     = 1

app_capacity_type  = "SPOT" # 60-70% cost saving
app_instance_types = ["t3.medium", "t3a.medium"] # Spot diversification
app_node_desired   = 2
app_node_min       = 2
app_node_max       = 4

# --- ECR ---
ecr_repositories = ["frontend", "backend-api", "worker"]

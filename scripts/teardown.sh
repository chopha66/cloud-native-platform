#!/usr/bin/env bash
# ---------------------------------------------------------------------------
# teardown.sh
# Safely destroy infrastructure to stop billing
# Removes K8s resources first (to clean up ALBs, EBS volumes) then Terraform
# Usage: ./scripts/teardown.sh <environment>
# ---------------------------------------------------------------------------

set -euo pipefail

ENV="${1:?Usage: $0 <dev|staging|prod>}"
CLUSTER_NAME="cnp-${ENV}"
TF_DIR="infra/terraform/environments/${ENV}"

echo "============================================"
echo "  Tearing down: ${CLUSTER_NAME}"
echo "  This will DESTROY all resources."
echo "============================================"
echo ""
read -p "Type '${ENV}' to confirm: " CONFIRM

if [ "${CONFIRM}" != "${ENV}" ]; then
  echo "Aborted."
  exit 1
fi

# ---------------------------------------------------------------------------
# Step 1: Delete K8s resources that create AWS resources
# (LoadBalancers, PVCs create ALBs and EBS volumes)
# ---------------------------------------------------------------------------
echo ">>> Step 1: Cleaning Kubernetes resources..."

if kubectl config get-contexts "${CLUSTER_NAME}" &>/dev/null; then
  kubectl config use-context "${CLUSTER_NAME}"

  # Delete all LoadBalancer services (creates ALBs)
  echo "  Deleting LoadBalancer services..."
  kubectl get svc --all-namespaces -o json | \
    jq -r '.items[] | select(.spec.type=="LoadBalancer") | "\(.metadata.namespace) \(.metadata.name)"' | \
    while read ns name; do
      kubectl delete svc "${name}" -n "${ns}" --timeout=60s || true
    done

  # Delete all Ingress resources (creates ALBs via ALB Controller)
  echo "  Deleting Ingress resources..."
  kubectl delete ingress --all --all-namespaces --timeout=60s || true

  # Wait for ALB cleanup
  echo "  Waiting 30s for AWS resource cleanup..."
  sleep 30
else
  echo "  kubectl context not found, skipping K8s cleanup."
fi

# ---------------------------------------------------------------------------
# Step 2: Terraform destroy
# ---------------------------------------------------------------------------
echo ">>> Step 2: Destroying Terraform infrastructure..."
cd "${TF_DIR}"
terraform init -input=false
terraform destroy -var-file=terraform.tfvars -auto-approve

echo ""
echo "============================================"
echo "  ${CLUSTER_NAME} has been torn down."
echo "  Monthly cost: $0"
echo "============================================"

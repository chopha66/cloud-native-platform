#!/usr/bin/env bash
# ---------------------------------------------------------------------------
# install-addons.sh
# Install essential Kubernetes addons via Helm
# Usage: ./scripts/install-addons.sh <environment>
# ---------------------------------------------------------------------------

set -euo pipefail

ENV="${1:?Usage: $0 <dev|staging|prod>}"
CLUSTER_NAME="cnp-${ENV}"
REGION="ap-northeast-2"
TF_DIR="infra/terraform/environments/${ENV}"

echo "=== Installing addons for ${CLUSTER_NAME} ==="

# ---------------------------------------------------------------------------
# Get values from Terraform outputs
# ---------------------------------------------------------------------------
echo ">>> Fetching Terraform outputs..."
cd "${TF_DIR}"
ALB_ROLE_ARN=$(terraform output -raw alb_controller_role_arn 2>/dev/null || echo "")
EXTERNAL_DNS_ROLE_ARN=$(terraform output -raw external_dns_role_arn 2>/dev/null || echo "")
VPC_ID=$(terraform output -raw vpc_id 2>/dev/null || echo "")
cd - > /dev/null

# ---------------------------------------------------------------------------
# Add Helm repos
# ---------------------------------------------------------------------------
echo ">>> Adding Helm repositories..."
helm repo add eks https://aws.github.io/eks-charts 2>/dev/null || true
helm repo add jetstack https://charts.jetstack.io 2>/dev/null || true
helm repo add metrics-server https://kubernetes-sigs.github.io/metrics-server/ 2>/dev/null || true
helm repo update

# ---------------------------------------------------------------------------
# Metrics Server
# ---------------------------------------------------------------------------
echo ">>> Installing Metrics Server..."
helm upgrade --install metrics-server metrics-server/metrics-server \
  --namespace kube-system \
  --set args[0]="--kubelet-preferred-address-types=InternalIP" \
  --wait

# ---------------------------------------------------------------------------
# AWS Load Balancer Controller
# ---------------------------------------------------------------------------
if [ -n "${ALB_ROLE_ARN}" ]; then
  echo ">>> Installing AWS Load Balancer Controller..."
  helm upgrade --install aws-load-balancer-controller eks/aws-load-balancer-controller \
    --namespace kube-system \
    --set clusterName="${CLUSTER_NAME}" \
    --set region="${REGION}" \
    --set vpcId="${VPC_ID}" \
    --set serviceAccount.create=true \
    --set serviceAccount.name=aws-load-balancer-controller \
    --set serviceAccount.annotations."eks\.amazonaws\.com/role-arn"="${ALB_ROLE_ARN}" \
    --wait
fi

# ---------------------------------------------------------------------------
# Cert Manager
# ---------------------------------------------------------------------------
echo ">>> Installing Cert Manager..."
helm upgrade --install cert-manager jetstack/cert-manager \
  --namespace cert-manager \
  --create-namespace \
  --set crds.enabled=true \
  --wait

# ---------------------------------------------------------------------------
# Namespaces for environments
# ---------------------------------------------------------------------------
echo ">>> Creating application namespaces..."
for ns in dev staging prod platform-system observability; do
  kubectl create namespace "${ns}" --dry-run=client -o yaml | kubectl apply -f -
done

# ---------------------------------------------------------------------------
# Resource Quotas (per environment namespace)
# ---------------------------------------------------------------------------
if [ "${ENV}" = "dev" ]; then
  echo ">>> Applying resource quotas for dev..."
  cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: ResourceQuota
metadata:
  name: default-quota
  namespace: dev
spec:
  hard:
    requests.cpu: "2"
    requests.memory: 4Gi
    limits.cpu: "4"
    limits.memory: 8Gi
    pods: "20"
EOF
fi

# ---------------------------------------------------------------------------
# Network Policies (default deny)
# ---------------------------------------------------------------------------
echo ">>> Applying default network policies..."
for ns in dev staging prod; do
  cat <<EOF | kubectl apply -f -
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: default-deny-ingress
  namespace: ${ns}
spec:
  podSelector: {}
  policyTypes:
  - Ingress
---
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: allow-same-namespace
  namespace: ${ns}
spec:
  podSelector: {}
  policyTypes:
  - Ingress
  ingress:
  - from:
    - podSelector: {}
EOF
done

echo ""
echo "=== Addons installed successfully for ${CLUSTER_NAME} ==="
echo "Run 'kubectl get pods -A' to verify."

# Architecture & Design Decisions

## Network Design

### VPC CIDR Strategy

환경 간 VPC Peering을 고려하여 겹치지 않는 CIDR을 할당했습니다:

| Environment | VPC CIDR | 가용 IP | 근거 |
|-------------|----------|---------|------|
| Dev | 10.0.0.0/16 | ~65,000 | 개발/테스트용 |
| Prod | 10.2.0.0/16 | ~65,000 | 프로덕션 |

### Subnet Layout (Dev 기준)

```
VPC: 10.0.0.0/16
├── Public Subnets (/20 each = 4,094 IPs)
│   ├── 10.0.0.0/20   (AZ-a) ─ ALB, NAT Gateway
│   └── 10.0.16.0/20  (AZ-c) ─ ALB
│
└── Private Subnets (/20 each = 4,094 IPs)
    ├── 10.0.128.0/20  (AZ-a) ─ EKS Nodes, Pods
    └── 10.0.144.0/20  (AZ-c) ─ EKS Nodes, Pods
```

**/20을 선택한 이유:**
- EKS VPC CNI는 Pod마다 ENI secondary IP를 할당하므로 IP 소모가 큼
- t3.medium은 ENI당 6개 IP → 노드 3대 기준 약 18 Pods
- /24로는 Pod 스케일링 시 IP 부족 위험

## Node Group Strategy

```
┌────────────────────────────────────────────┐
│             EKS Cluster                    │
│                                            │
│  ┌─────────────────┐  ┌─────────────────┐  │
│  │  System Nodes   │  │   App Nodes     │  │
│  │  (On-Demand)    │  │  (Spot in Dev)  │  │
│  │                 │  │                 │  │
│  │  - CoreDNS      │  │  - Frontend     │  │
│  │  - kube-proxy   │  │  - Backend API  │  │
│  │  - ArgoCD       │  │  - Worker       │  │
│  │  - Prometheus   │  │  - User apps    │  │
│  │                 │  │                 │  │
│  │  Taint:         │  │  Label:         │  │
│  │  CriticalAddons │  │  role=app       │  │
│  │  Only           │  │                 │  │
│  └─────────────────┘  └─────────────────┘  │
└────────────────────────────────────────────┘
```

**분리 이유:**
- System 노드 Spot 중단 → CoreDNS 다운 → 전체 서비스 DNS 장애
- App 노드 Spot 중단 → 해당 Pod만 재스케줄링 (영향 최소화)
- Taint로 일반 워크로드가 System 노드를 점유하지 못하게 방지

## Security Model

### IAM: IRSA (IAM Roles for Service Accounts)

```
기존 방식 (Node Role):
  Node IAM Role에 모든 권한 부여
  → 해당 노드의 모든 Pod가 동일 권한 보유 (과잉 권한)

IRSA 방식 (이 프로젝트):
  Service Account별로 별도 IAM Role 매핑
  → Pod 단위 최소 권한 (blast radius 최소화)
```

| Service Account | IAM Role | 허용 권한 |
|----------------|----------|----------|
| aws-load-balancer-controller | cnp-dev-alb-controller-role | ALB/NLB 생성/관리 |
| external-dns | cnp-dev-external-dns-role | Route53 레코드 관리 |
| ebs-csi-controller-sa | cnp-dev-ebs-csi-role | EBS 볼륨 생성/관리 |

### Network Security

1. **Default Deny**: 모든 namespace에 기본 Ingress 차단 NetworkPolicy 적용
2. **Same-namespace Allow**: 같은 namespace 내 Pod 간 통신만 허용
3. **Cross-namespace**: 명시적 NetworkPolicy로 필요한 통신만 개방 (Phase 2에서 추가)

## Cost Architecture

### 환경별 비용 최적화 전략

```
Dev ($0.20/hr when running):
  ├── Single NAT Gateway (saves $0.045/hr per extra NAT)
  ├── 2 AZ only (saves 1 NAT + subnet)
  ├── Spot instances (saves ~70% on EC2)
  ├── Auto-teardown at midnight KST
  └── No VPC Flow Logs

Prod ($0.30/hr when running):
  ├── Multi NAT Gateway (HA across AZs)
  ├── 3 AZ (full availability)
  ├── On-Demand instances (stability)
  ├── Always running
  └── VPC Flow Logs enabled
```

### 비용 절감 자동화

1. **GitHub Actions 스케줄**: 매일 자정 KST에 dev 환경 자동 destroy
2. **ECR Lifecycle**: 이미지 10개 초과 시 자동 삭제
3. **Infracost**: PR에서 비용 변화 사전 확인

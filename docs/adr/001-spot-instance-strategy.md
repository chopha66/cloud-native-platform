# ADR-001: Spot 인스턴스 활용 전략

## Context
EKS 노드 비용이 전체 인프라 비용의 60% 이상을 차지합니다.
개발/테스트 환경에서는 가용성보다 비용 효율이 중요합니다.

## Decision
환경별로 다른 Spot 전략을 적용합니다:

| 환경 | System Nodes | App Nodes | 근거 |
|------|-------------|-----------|------|
| Dev | On-Demand | **Spot** | 중단 허용, 비용 최우선 |
| Prod | On-Demand | **On-Demand** | 안정성 최우선 |

## Rationale

**Spot을 사용하는 이유 (Dev):**
- t3.medium Spot 가격: ~$0.013/hr (On-Demand $0.042/hr 대비 **69% 절감**)
- 개발 중 간헐적 중단은 허용 가능
- 복수 인스턴스 타입 지정으로 Spot 가용성 확보 (t3.medium + t3a.medium)

**System 노드를 On-Demand로 유지하는 이유:**
- CoreDNS, ArgoCD 등 핵심 컴포넌트가 중단되면 전체 클러스터에 영향
- Taint로 앱 워크로드가 System 노드에 스케줄링되지 않도록 방지

**Prod에서 On-Demand를 사용하는 이유:**
- 2분 사전 통보로는 graceful shutdown이 불충분한 워크로드 존재
- SLO 준수를 위해 예측 가능한 인프라 필요

## Consequences
- Dev 드물게 Spot 중단 발생 시 Pod 재스케줄링 지연 (1-2분)
- Spot 가격 변동에 따라 비용 절감률이 달라질 수 있음
- 월 예상 절감: Dev 기준 약 $20~30

# 클라우드 네이티브 셀프서비스 플랫폼

## 프로젝트 개요

GitOps 기반 멀티 환경 관리, Internal Developer Platform, 풀스택 Observability를 하나의 플랫폼으로 통합합니다.

- **프로젝트명**: cloud-native-platform
- **목표 클라우드**: AWS EKS
- **GitHub 구조**: 모노레포

---

## 레포지토리 구조

```
cloud-native-platform/
├── README.md                 # 아키텍처 다이어그램 + 프로젝트 소개
├── docs/
│   ├── architecture.md       # 설계 결정 및 트레이드오프
│   ├── adr/                  # Architecture Decision Records
│   └── troubleshooting.md
├── infra/
│   ├── terraform/            # Phase 1: 인프라 프로비저닝
│         ├── modules/
│         │   ├── network/
│         │   ├── eks/
│         │   ├── iam/
│         └── environments/
│               ├── dev/
│               └── prod/
├── gitops/
│   ├── argocd/                # Phase 2: ArgoCD 설정
│   │   ├── app-of-apps.yaml
│   │   ├── projects/
│   │   └── applicationsets/
│   ├── base/                  # Kustomize base
│   │   ├── sample-app/
│   │   └── platform-services/
│   └── overlays/              # 환경별 오버레이
│       ├── dev/
│       ├── staging/
│       └── prod/
├── platform/
│   ├── backstage/             # Phase 3: IDP
│   │   ├── catalog/
│   │   ├── templates/
│   │   └── plugins/
│   └── service-templates/     # 서비스 스캐폴딩 템플릿
├── observability/
│   ├── prometheus/            # Phase 4: 모니터링
│   ├── grafana/
│   │   ├── dashboards/
│   │   └── provisioning/
│   ├── loki/
│   ├── tempo/
│   └── alerting/
│       ├── rules/
│       └── slo/
├── chaos/                     # Phase 5: Chaos Engineering
│   ├── experiments/
│   └── gamedays/
├── ci/
│   └── github-actions/        # CI 파이프라인
├── scripts/
│   ├── bootstrap.sh
│   └── teardown.sh
└── Makefile                   # 원커맨드 실행
```

---

## Phase 1: 인프라 기반 구축

### 목표
Terraform으로 재현 가능한 클라우드 인프라를 코드로 정의합니다.

### Terraform 기초 인프라

**작업 내용**

- VPC 모듈 작성 (퍼블릭/프라이빗 서브넷, NAT Gateway)
- EKS 클러스터 모듈 작성 (노드 그룹, IRSA 설정)
- IAM 모듈 작성 (최소 권한 원칙 적용)
- environments/ 디렉토리로 dev/prod 분리

**핵심 포인트**

- 모듈화: 재사용 가능한 Terraform 모듈 구조
- 변수 관리: tfvars로 환경별 값 분리
- 비용 절감: dev는 Spot 인스턴스, prod는 On-Demand (이 판단을 ADR에 기록)

### 클러스터 부트스트랩

**작업 내용**

- Helm/Kustomize로 핵심 애드온 설치 자동화
  - aws-load-balancer-controller
  - external-dns
  - cert-manager
  - external-secrets-operator
- Namespace 전략 수립 (팀별 또는 서비스별)
- NetworkPolicy 기본 정책 적용
- RBAC 설정 (admin / developer / viewer 역할)

---

## Phase 2: GitOps 배포 파이프라인

### 목표
ArgoCD 기반으로 코드 변경 → 자동 배포 → 환경 승격 흐름을 구현합니다.

### ArgoCD + 샘플 앱 배포

**작업 내용**

- ArgoCD 설치 및 SSO 연동 (GitHub OAuth)
- App-of-Apps 패턴으로 전체 앱 관리 구조 설계
- ApplicationSet으로 멀티 환경 자동 생성
- 샘플 애플리케이션 2~3개 준비
  - Frontend (React/Next.js 간단한 앱)
  - Backend API (Go 또는 Python FastAPI)
  - Worker (큐 기반 비동기 처리)

**샘플 앱 요구사항**

- Dockerfile 최적화 (멀티 스테이지 빌드, 경량 이미지)
- Health check 엔드포인트 (/healthz, /readyz)
- Structured logging (JSON 포맷)
- Graceful shutdown 처리

### CI 파이프라인 + 배포 전략

**작업 내용**

- GitHub Actions CI 파이프라인 구성
  - Lint → Test → Build → Image Push → Manifest Update
  - 이미지 태그 전략: Git SHA 기반
- Kustomize overlays로 환경별 리소스 차이 관리
  - dev: replica 1, 리소스 최소
  - staging: replica 2, prod와 동일 설정
  - prod: replica 3, HPA, PDB 적용
- 배포 전략 구현 (Canary 또는 Blue-Green)
  - Argo Rollouts 활용
  - 자동 롤백 조건 설정
- PR 기반 배포 승인 워크플로우 (staging → prod)

---

## Phase 3: Internal Developer Platform

### 목표
개발자가 인프라 지식 없이도 서비스를 생성하고 배포할 수 있는 셀프서비스 환경을 만듭니다.

### Backstage 기본 구축

**작업 내용**

- Backstage 앱 셋업 및 GitHub 연동
- Software Catalog에 기존 샘플 앱 등록
  - catalog-info.yaml 작성
  - 소유자, 의존성, API 명세 포함
- Software Template 작성
  - "새 마이크로서비스 생성" 템플릿
  - 실행 시: GitHub 레포 생성 → Dockerfile + K8s manifest + CI 파이프라인 자동 생성 → ArgoCD 앱 자동 등록
- TechDocs 플러그인으로 기술 문서 자동 렌더링

### 셀프서비스 워크플로우 완성

**작업 내용**

- Backstage 커스텀 플러그인 개발 (간단하게)
  - 배포 현황 위젯 (ArgoCD 연동)
  - Kubernetes 리소스 뷰어
- 서비스 템플릿 고도화
  - DB가 필요한 서비스 템플릿 (RDS 자동 프로비저닝 포함)
  - Cronjob 서비스 템플릿
- RBAC: 팀별 서비스 접근 제한

---

## Phase 4: Observability 통합

### 목표
메트릭/로그/트레이스를 통합 수집하고 SLO 기반 알림 체계를 구축합니다.

### 모니터링 스택 구축

**작업 내용**

- Prometheus + Grafana 설치 (kube-prometheus-stack)
- Loki로 로그 수집 파이프라인 구성
  - Promtail 또는 Grafana Agent로 수집
  - 로그 라벨 전략 수립
- Tempo로 분산 트레이싱 구성
  - OpenTelemetry Collector 배포
  - 샘플 앱에 OTel SDK 계측 추가
- 3대 시그널 통합 대시보드 구성
  - Grafana에서 메트릭 → 로그 → 트레이스 연결 (Exemplar)

### SLO 및 알림 체계

**작업 내용**

- SLO 정의 및 대시보드 구성
  - 가용성 SLO: 99.9% (Error Budget 계산)
  - 지연시간 SLO: p99 < 500ms
  - Pyrra 또는 Sloth로 SLO 자동화
- 알림 규칙 작성
  - 심각도별 분류: critical / warning / info
  - 알림 라우팅: Slack 연동 (또는 PagerDuty 모의)
  - 런북(Runbook) 링크 포함

---

## Phase 5: Chaos Engineering + 마무리

### 목표
장애 시나리오를 주입하고 시스템 복원력을 검증합니다.

### Chaos 실험

**작업 내용**

- LitmusChaos 또는 Chaos Mesh 설치
- 실험 시나리오 작성
  - Pod Kill: 서비스 하나의 Pod를 강제 종료 → HPA 자동 복구 확인
  - Network Latency: 서비스 간 지연 주입 → Circuit Breaker 작동 확인
  - Node Drain: 노드 하나 제거 → Pod 재스케줄링 확인
  - DNS Failure: DNS 장애 주입 → 에러 전파 범위 확인
- 각 실험의 가설/실행/결과/조치를 문서화

### 문서화 + 포트폴리오 정리

**작업 내용**

- README.md 완성
  - 프로젝트 한 줄 소개
  - 아키텍처 다이어그램 (draw.io 또는 Excalidraw)
  - 기술 스택 배지
  - Quick Start 가이드
  - 각 Phase별 상세 설명 링크
- Architecture Decision Records 정리

---

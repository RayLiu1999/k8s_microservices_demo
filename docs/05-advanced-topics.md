# 進階主題

## 1. 自動擴展（HPA）

Horizontal Pod Autoscaler 根據 CPU/Memory 自動調整 Pod 數量。

### 安裝 Metrics Server
```bash
# OrbStack 通常已內建，如需安裝：
kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml
```

### 應用 HPA
```bash
kubectl apply -f k8s/hpa/autoscaling.yaml

# 查看 HPA 狀態
kubectl get hpa -n microservices

# 監視 HPA
kubectl get hpa -n microservices -w
```

### 壓力測試觸發擴展
```bash
# 使用 hey 進行壓力測試
brew install hey  # macOS

hey -z 60s -c 50 http://localhost:30001/users

# 觀察 Pod 數量變化
kubectl get pods -n microservices -w
```

## 2. 監控和可觀測性

### Prometheus + Grafana 設置

```yaml
# prometheus-config.yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: prometheus-config
  namespace: monitoring
data:
  prometheus.yml: |
    global:
      scrape_interval: 15s
    scrape_configs:
      - job_name: 'microservices'
        kubernetes_sd_configs:
          - role: pod
            namespaces:
              names:
                - microservices
        relabel_configs:
          - source_labels: [__meta_kubernetes_pod_annotation_prometheus_io_scrape]
            action: keep
            regex: true
```

### 日誌聚合（EFK Stack）

```bash
# Elasticsearch + Fluentd + Kibana
# 用於集中式日誌管理
```

### 分散式追蹤（Jaeger）

在微服務中加入追蹤：
```python
from opentelemetry import trace
from opentelemetry.exporter.jaeger.thrift import JaegerExporter

tracer = trace.get_tracer(__name__)

@app.get("/users/{user_id}")
async def get_user(user_id: str):
    with tracer.start_as_current_span("get_user"):
        # 業務邏輯
        pass
```

## 3. 服務網格（Service Mesh）

### Istio 基礎

服務網格提供：
- 流量管理
- 安全性（mTLS）
- 可觀測性
- 策略執行

```bash
# 安裝 Istio
curl -L https://istio.io/downloadIstio | sh -
istioctl install --set profile=demo

# 啟用自動注入
kubectl label namespace microservices istio-injection=enabled
```

### 流量管理

```yaml
# 金絲雀發布
apiVersion: networking.istio.io/v1beta1
kind: VirtualService
metadata:
  name: user-service
spec:
  hosts:
    - user-service
  http:
    - route:
        - destination:
            host: user-service
            subset: v1
          weight: 90
        - destination:
            host: user-service
            subset: v2
          weight: 10  # 10% 流量到新版本
```

## 4. CI/CD 流水線

### GitHub Actions 示例

```yaml
# .github/workflows/deploy.yml
name: Build and Deploy

on:
  push:
    branches: [main]

jobs:
  build:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v3
      
      - name: Build Docker images
        run: |
          docker build -t user-service:${{ github.sha }} ./services/user_service
          docker build -t product-service:${{ github.sha }} ./services/product_service
          docker build -t order-service:${{ github.sha }} ./services/order_service
      
      - name: Push to Registry
        run: |
          docker tag user-service:${{ github.sha }} myregistry/user-service:${{ github.sha }}
          docker push myregistry/user-service:${{ github.sha }}
      
      - name: Deploy to Kubernetes
        run: |
          kubectl set image deployment/user-service \
            user-service=myregistry/user-service:${{ github.sha }} \
            -n microservices
```

### ArgoCD GitOps

```yaml
# argocd-application.yaml
apiVersion: argoproj.io/v1alpha1
kind: Application
metadata:
  name: microservices
  namespace: argocd
spec:
  project: default
  source:
    repoURL: https://github.com/your-org/k8s-configs.git
    targetRevision: HEAD
    path: k8s/overlays/production
  destination:
    server: https://kubernetes.default.svc
    namespace: microservices
  syncPolicy:
    automated:
      prune: true
      selfHeal: true
```

## 5. 安全性最佳實踐

### 網路策略

```yaml
# 限制 Pod 間通信
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: order-service-policy
  namespace: microservices
spec:
  podSelector:
    matchLabels:
      app: order-service
  policyTypes:
    - Ingress
    - Egress
  ingress:
    - from:
        - podSelector:
            matchLabels:
              app: api-gateway
  egress:
    - to:
        - podSelector:
            matchLabels:
              app: user-service
        - podSelector:
            matchLabels:
              app: product-service
```

### Pod 安全標準

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: secure-pod
spec:
  securityContext:
    runAsNonRoot: true
    runAsUser: 1000
    fsGroup: 2000
  containers:
    - name: app
      securityContext:
        allowPrivilegeEscalation: false
        readOnlyRootFilesystem: true
        capabilities:
          drop:
            - ALL
```

### Secret 管理

```bash
# 使用 Sealed Secrets
kubeseal --format yaml < secret.yaml > sealed-secret.yaml

# 或使用外部 Secret 管理（Vault）
```

## 6. 生產環境檢查清單

### 可靠性
- [ ] 設置適當的資源 requests/limits
- [ ] 配置 liveness/readiness/startup probes
- [ ] 設置 PodDisruptionBudget
- [ ] 配置 HPA 自動擴展
- [ ] 實施重試和斷路器

### 安全性
- [ ] 使用非 root 用戶運行
- [ ] 限制容器權限
- [ ] 實施網路策略
- [ ] 使用 Secret 管理敏感資訊
- [ ] 定期更新基礎映像

### 可觀測性
- [ ] 設置集中式日誌
- [ ] 配置 Prometheus 監控
- [ ] 實施分散式追蹤
- [ ] 設置告警規則

### 運維
- [ ] 設置 CI/CD 流水線
- [ ] 配置 GitOps
- [ ] 準備災難恢復計劃
- [ ] 文檔化運維流程

## 7. 業界常見架構模式

### API Gateway 模式
```
Client → API Gateway → [User Service]
                    → [Product Service]
                    → [Order Service]
```

### Saga 模式（分散式事務）
```
Order Created → Reserve Inventory → Charge Payment → Confirm Order
                    ↓                    ↓
              Compensate ←────── Compensate (失敗時)
```

### CQRS 模式
```
Command (寫) → Write Model → Event Store
Query (讀)  → Read Model  → Materialized View
```

### Event Sourcing
```
Events: [UserCreated, UserUpdated, OrderPlaced, ...]
     ↓
Current State (通過重放事件計算)
```

## 下一步學習

1. **深入學習**
   - [Kubernetes 官方文檔](https://kubernetes.io/docs/)
   - [CNCF 雲原生路線圖](https://landscape.cncf.io/)

2. **認證**
   - CKA（Certified Kubernetes Administrator）
   - CKAD（Certified Kubernetes Application Developer）

3. **進階主題**
   - Operator Pattern
   - Custom Resource Definitions（CRD）
   - Kubernetes 原生開發

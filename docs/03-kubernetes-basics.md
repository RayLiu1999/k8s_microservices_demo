# Kubernetes 核心概念

## 什麼是 Kubernetes？

Kubernetes（K8s）是一個開源的容器編排平台，用於自動化容器的部署、擴展和管理。

### K8s vs K3s
| 特性 | K8s | K3s |
|------|-----|-----|
| 大小 | ~1GB | ~100MB |
| 適用場景 | 生產環境 | 邊緣計算、開發環境 |
| 複雜度 | 高 | 低 |
| 資源需求 | 高 | 低 |
| 功能 | 完整 | 精簡（移除非必要組件）|

OrbStack 提供的 K8s 是輕量級的，適合本地開發。

## Kubernetes 架構

```
┌──────────────────────────────────────────────────────────────┐
│                      Kubernetes Cluster                       │
│  ┌────────────────────────────────────────────────────────┐  │
│  │                    Control Plane                        │  │
│  │  ┌──────────┐ ┌──────────┐ ┌──────────┐ ┌──────────┐  │  │
│  │  │   API    │ │ Scheduler│ │Controller│ │   etcd   │  │  │
│  │  │  Server  │ │          │ │ Manager  │ │          │  │  │
│  │  └──────────┘ └──────────┘ └──────────┘ └──────────┘  │  │
│  └────────────────────────────────────────────────────────┘  │
│                              │                                │
│  ┌───────────────────────────┼────────────────────────────┐  │
│  │                     Worker Nodes                        │  │
│  │  ┌─────────────────┐  ┌─────────────────┐              │  │
│  │  │     Node 1      │  │     Node 2      │              │  │
│  │  │ ┌─────┐ ┌─────┐ │  │ ┌─────┐ ┌─────┐ │              │  │
│  │  │ │ Pod │ │ Pod │ │  │ │ Pod │ │ Pod │ │              │  │
│  │  │ └─────┘ └─────┘ │  │ └─────┘ └─────┘ │              │  │
│  │  │    kubelet      │  │    kubelet      │              │  │
│  │  └─────────────────┘  └─────────────────┘              │  │
│  └────────────────────────────────────────────────────────┘  │
└──────────────────────────────────────────────────────────────┘
```

## 核心資源對象

### 1. Pod
最小的部署單位，可以包含一個或多個容器。

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: my-pod
  labels:
    app: my-app
spec:
  containers:
    - name: my-container
      image: my-image:v1
      ports:
        - containerPort: 8080
```

**常用命令：**
```bash
# 列出 Pod
kubectl get pods -n microservices

# 查看 Pod 詳情
kubectl describe pod <pod-name> -n microservices

# 查看 Pod 日誌
kubectl logs <pod-name> -n microservices

# 進入 Pod
kubectl exec -it <pod-name> -n microservices -- /bin/sh
```

### 2. Deployment
管理 Pod 的副本和更新策略。

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: user-service
spec:
  replicas: 3  # 運行 3 個副本
  selector:
    matchLabels:
      app: user-service
  template:
    metadata:
      labels:
        app: user-service
    spec:
      containers:
        - name: user-service
          image: user-service:v1
```

**常用命令：**
```bash
# 列出 Deployment
kubectl get deployments -n microservices

# 擴展副本
kubectl scale deployment user-service --replicas=5 -n microservices

# 更新映像
kubectl set image deployment/user-service user-service=user-service:v2 -n microservices

# 回滾
kubectl rollout undo deployment/user-service -n microservices

# 查看更新狀態
kubectl rollout status deployment/user-service -n microservices
```

### 3. Service
提供穩定的網路端點和負載均衡。

```yaml
apiVersion: v1
kind: Service
metadata:
  name: user-service
spec:
  type: ClusterIP  # 只在集群內部可訪問
  selector:
    app: user-service
  ports:
    - port: 8001
      targetPort: 8001
```

**Service 類型：**
| 類型 | 說明 | 使用場景 |
|------|------|----------|
| ClusterIP | 只在集群內部可訪問 | 內部服務 |
| NodePort | 在每個 Node 上開放端口 | 開發測試 |
| LoadBalancer | 使用雲端負載均衡器 | 生產環境 |

**服務發現：**
在 K8s 中，服務可以通過 DNS 訪問：
- `user-service` - 同一 Namespace
- `user-service.microservices` - 不同 Namespace
- `user-service.microservices.svc.cluster.local` - 完整 FQDN

### 4. ConfigMap 和 Secret
管理配置和敏感資訊。

```yaml
# ConfigMap - 非敏感配置
apiVersion: v1
kind: ConfigMap
metadata:
  name: app-config
data:
  LOG_LEVEL: "INFO"
  REDIS_HOST: "redis-service"

---
# Secret - 敏感資訊（Base64 編碼）
apiVersion: v1
kind: Secret
metadata:
  name: app-secrets
type: Opaque
data:
  DB_PASSWORD: cGFzc3dvcmQxMjM=  # base64 encoded
```

**在 Pod 中使用：**
```yaml
spec:
  containers:
    - name: app
      envFrom:
        - configMapRef:
            name: app-config
        - secretRef:
            name: app-secrets
```

### 5. Ingress
提供外部訪問入口和路由規則。

```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: api-ingress
spec:
  rules:
    - host: api.example.com
      http:
        paths:
          - path: /users
            pathType: Prefix
            backend:
              service:
                name: user-service
                port:
                  number: 8001
          - path: /products
            pathType: Prefix
            backend:
              service:
                name: product-service
                port:
                  number: 8002
```

### 6. Namespace
邏輯隔離資源。

```bash
# 創建 Namespace
kubectl create namespace microservices

# 列出所有 Namespace
kubectl get namespaces

# 在特定 Namespace 執行命令
kubectl get pods -n microservices
```

## 健康檢查（Probes）

```yaml
spec:
  containers:
    - name: app
      # 存活探針：容器是否活著
      livenessProbe:
        httpGet:
          path: /health
          port: 8080
        initialDelaySeconds: 10
        periodSeconds: 15
        
      # 就緒探針：容器是否準備好接收流量
      readinessProbe:
        httpGet:
          path: /ready
          port: 8080
        initialDelaySeconds: 5
        periodSeconds: 10
        
      # 啟動探針：應用是否已啟動
      startupProbe:
        httpGet:
          path: /health
          port: 8080
        failureThreshold: 30
        periodSeconds: 10
```

## 資源管理

```yaml
spec:
  containers:
    - name: app
      resources:
        # 請求：調度時保證的資源
        requests:
          cpu: "100m"     # 0.1 CPU
          memory: "128Mi"
        # 限制：最大可用資源
        limits:
          cpu: "500m"     # 0.5 CPU
          memory: "256Mi"
```

## kubectl 常用命令速查

```bash
# ========== 查看資源 ==========
kubectl get all -n microservices           # 所有資源
kubectl get pods -n microservices -o wide  # Pod 詳細信息
kubectl get svc -n microservices           # Services
kubectl get deploy -n microservices        # Deployments

# ========== 調試 ==========
kubectl describe pod <name> -n microservices  # Pod 詳情
kubectl logs <pod-name> -n microservices      # 日誌
kubectl logs -f <pod-name> -n microservices   # 實時日誌
kubectl exec -it <pod-name> -- /bin/sh        # 進入容器

# ========== 部署管理 ==========
kubectl apply -f deployment.yaml              # 應用配置
kubectl delete -f deployment.yaml             # 刪除資源
kubectl rollout restart deploy/<name>         # 重啟 Deployment

# ========== 網路調試 ==========
kubectl port-forward svc/user-service 8001:8001 -n microservices
```

## 實戰練習

### 練習 1：部署微服務
```bash
./scripts/deploy.sh
```

### 練習 2：觀察 Pod 生命週期
```bash
# 監視 Pod 狀態
kubectl get pods -n microservices -w

# 刪除一個 Pod，觀察自動恢復
kubectl delete pod <pod-name> -n microservices
```

### 練習 3：擴展服務
```bash
# 擴展到 5 個副本
kubectl scale deployment user-service --replicas=5 -n microservices

# 觀察負載均衡
for i in {1..10}; do
  curl -s http://localhost:30001/health | jq .pod_name
done
```

### 練習 4：查看服務通信
```bash
# 進入一個 Pod
kubectl exec -it <pod-name> -n microservices -- /bin/sh

# 在 Pod 內部調用其他服務
curl http://user-service:8001/health
curl http://product-service:8002/products
```

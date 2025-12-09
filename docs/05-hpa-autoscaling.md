# 05 - HPA 自動水平擴展

## 📚 本章學習目標

完成本章後，你將能夠：
- 理解 HPA 的工作原理
- 配置基於 CPU/Memory 的自動擴展
- 觀察和驗證擴展行為
- 理解擴展策略和穩定視窗

---

## 💡 什麼是 HPA？

**HPA (Horizontal Pod Autoscaler)** 是 Kubernetes 內建的自動擴展機制。

```
                    流量增加
                       │
                       ▼
┌─────────────────────────────────────────────────────────┐
│                      HPA Controller                      │
│                                                          │
│   1. 監控 Pod 的 CPU/Memory 使用率                        │
│   2. 與目標值比較                                         │
│   3. 計算需要的副本數                                     │
│   4. 調整 Deployment 的 replicas                         │
└─────────────────────────────────────────────────────────┘
                       │
                       ▼
┌─────────┐  ┌─────────┐  ┌─────────┐  ┌─────────┐
│  Pod 1  │  │  Pod 2  │  │  Pod 3  │  │  Pod 4  │  ← 自動增加
└─────────┘  └─────────┘  └─────────┘  └─────────┘
```

### 🎯 面試重點

> **Q: HPA 和 VPA 有什麼區別？**
> 
> - **HPA (Horizontal)**: 水平擴展，增加/減少 Pod 數量
> - **VPA (Vertical)**: 垂直擴展，調整單個 Pod 的資源配額
> 
> 生產環境通常優先使用 HPA，因為增加 Pod 比調整資源更安全。

---

## 📌 HPA 配置詳解

### 基本結構

```yaml
# k8s/hpa/autoscaling.yaml
apiVersion: autoscaling/v2
kind: HorizontalPodAutoscaler
metadata:
  name: user-service-hpa
  namespace: microservices
spec:
  # 1. 指定要擴展的目標
  scaleTargetRef:
    apiVersion: apps/v1
    kind: Deployment
    name: user-service
  
  # 2. 副本數範圍
  minReplicas: 2      # 最少 2 個 Pod（高可用）
  maxReplicas: 10     # 最多 10 個 Pod（成本控制）
  
  # 3. 擴展指標
  metrics:
    - type: Resource
      resource:
        name: cpu
        target:
          type: Utilization
          averageUtilization: 70    # CPU 超過 70% 就擴展
```

### 💡 關鍵參數說明

| 參數 | 說明 | 建議值 |
|------|------|--------|
| `minReplicas` | 最少副本數 | 生產環境 ≥ 2 |
| `maxReplicas` | 最多副本數 | 根據資源和成本決定 |
| `averageUtilization` | 目標使用率 | 70-80% |

### ⚠️ 常見錯誤

```yaml
# ❌ 錯誤：沒有設定 resources
spec:
  containers:
    - name: app
      image: myapp:latest
      # 沒有 resources，HPA 無法計算使用率！

# ✅ 正確：必須設定 resources
spec:
  containers:
    - name: app
      image: myapp:latest
      resources:
        requests:
          cpu: 100m      # HPA 需要這個來計算百分比
          memory: 128Mi
        limits:
          cpu: 500m
          memory: 512Mi
```

---

## 🔧 動手練習

### 練習 1：查看 HPA 狀態

```bash
# 查看 HPA
kubectl get hpa -n microservices

# 輸出範例：
# NAME               REFERENCE                 TARGETS   MINPODS   MAXPODS   REPLICAS
# user-service-hpa   Deployment/user-service   23%/70%   2         10        2
#                                              ↑    ↑
#                                           當前  目標
```

### 練習 2：詳細資訊

```bash
kubectl describe hpa user-service-hpa -n microservices

# 重點看：
# - Metrics: 當前指標值
# - Conditions: 是否能正常擴展
# - Events: 擴展/縮容事件
```

### 練習 3：觸發自動擴展

```bash
# 方法 1：使用練習腳本
./scripts/practice-hpa.sh

# 方法 2：手動壓測
# 終端 1：port-forward
kubectl port-forward svc/user-service 8001:8001 -n microservices

# 終端 2：持續發送請求
while true; do curl -s http://localhost:8001/health > /dev/null; done

# 終端 3：觀察 HPA
kubectl get hpa -n microservices -w
```

### 練習 4：觀察擴展過程

```bash
# 監控 Pod 數量變化
kubectl get pods -n microservices -w

# 查看 HPA 事件
kubectl get events -n microservices --field-selector reason=SuccessfulRescale
```

---

## 📌 進階配置：擴展行為

### 控制擴展速度

```yaml
spec:
  behavior:
    # 擴容行為
    scaleUp:
      stabilizationWindowSeconds: 0      # 立即擴容
      policies:
        - type: Percent
          value: 100                      # 每次最多翻倍
          periodSeconds: 15
        - type: Pods
          value: 4                        # 或每次最多加 4 個
          periodSeconds: 15
      selectPolicy: Max                   # 取較大的值
    
    # 縮容行為
    scaleDown:
      stabilizationWindowSeconds: 300    # 穩定 5 分鐘才縮容
      policies:
        - type: Percent
          value: 10                       # 每次最多減少 10%
          periodSeconds: 60
```

### 💡 為什麼縮容要慢？

```
流量高峰                                    流量恢復
   │                                           │
   ▼                                           ▼
┌──────────────────────────────────────────────────────────┐
│  Pod 數量                                                 │
│                                                          │
│  10 ─┬───────────────────────────┐                       │
│      │       ← 快速擴容          │                       │
│   5 ─┤                           └──────┐  ← 緩慢縮容     │
│      │                                   └───────────    │
│   2 ─┴────────────────────────────────────────────────   │
│                                                          │
│       時間 ──────────────────────────────────────▶       │
└──────────────────────────────────────────────────────────┘

原因：
1. 避免流量再次升高時來不及擴容
2. 防止「震盪」（反覆擴縮）
3. 給系統緩衝時間
```

---

## 📊 Metrics Server 是關鍵

### HPA 需要 Metrics Server

```bash
# 檢查 Metrics Server 是否運行
kubectl get pods -n kube-system | grep metrics-server

# 測試是否正常
kubectl top pods -n microservices
kubectl top nodes
```

### ⚠️ 常見問題

```bash
# 問題：HPA 顯示 <unknown>
kubectl get hpa -n microservices
# NAME               TARGETS         MINPODS   MAXPODS   REPLICAS
# user-service-hpa   <unknown>/70%   2         10        2

# 原因：
# 1. Metrics Server 未安裝
# 2. Pod 沒有設定 resources.requests
# 3. Pod 剛啟動，metrics 還沒收集到

# 解決：
kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml
```

---

## 🎯 生產環境建議

### 1. 設定合理的擴展範圍

```yaml
minReplicas: 2      # 至少 2 個保證高可用
maxReplicas: 20     # 根據預算設定上限
```

### 2. 結合 PDB 使用

```yaml
# 確保擴縮容時服務可用
apiVersion: policy/v1
kind: PodDisruptionBudget
metadata:
  name: user-service-pdb
spec:
  minAvailable: 1    # 至少保持 1 個 Pod
  selector:
    matchLabels:
      app: user-service
```

### 3. 監控 HPA 狀態

在 Grafana 中添加以下指標：

```promql
# 當前副本數
kube_horizontalpodautoscaler_status_current_replicas

# 期望副本數
kube_horizontalpodautoscaler_status_desired_replicas

# CPU 使用率
sum(rate(container_cpu_usage_seconds_total{namespace="microservices"}[5m])) by (pod)
```

---

## ✅ 本章檢查清單

- [ ] 理解 HPA 的工作原理
- [ ] 能夠配置基於 CPU 的 HPA
- [ ] 知道 Metrics Server 的作用
- [ ] 理解擴容快、縮容慢的原因
- [ ] 能夠觀察和驗證 HPA 行為

---

## 📚 延伸閱讀

- 下一章：[06-滾動更新與回滾](./06-rollout-rollback.md)
- 相關配置：`k8s/hpa/autoscaling.yaml`
- 練習腳本：`scripts/practice-hpa.sh`

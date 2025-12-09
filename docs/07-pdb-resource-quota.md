# 07 - PDB 與資源配額

## 📚 本章學習目標

完成本章後，你將能夠：
- 理解 PDB 如何保護服務可用性
- 配置 ResourceQuota 限制命名空間資源
- 使用 LimitRange 設定預設資源限制
- 在生產環境中正確應用這些配置

---

## 💡 什麼是 PDB？

**PDB (Pod Disruption Budget)** 限制同時可被「主動中斷」的 Pod 數量，保護服務可用性。

### 主動中斷 vs 非主動中斷

```
主動中斷（PDB 可以阻止）：
├── kubectl drain（節點維護）
├── kubectl delete pod（手動刪除）
├── Cluster Autoscaler 縮容
└── 滾動更新

非主動中斷（PDB 無法阻止）：
├── 節點硬體故障
├── OOMKilled（記憶體不足）
├── 應用程式 crash
└── 容器運行時錯誤
```

### 🎯 面試重點

> **Q: 什麼時候需要配置 PDB？**
> 
> - 生產環境的所有關鍵服務
> - 有狀態服務（如 Redis、資料庫）
> - 需要高可用的無狀態服務
> 
> **Q: minAvailable 和 maxUnavailable 的區別？**
> 
> - `minAvailable: 2` → 至少保持 2 個 Pod 運行
> - `maxUnavailable: 1` → 最多允許 1 個 Pod 不可用
> - 兩者只能設定一個！

---

## 📌 PDB 配置詳解

### 基本配置

```yaml
# k8s/pdb/pdb.yaml
apiVersion: policy/v1
kind: PodDisruptionBudget
metadata:
  name: user-service-pdb
  namespace: microservices
spec:
  # 方式 1：最少可用數
  minAvailable: 1          # 至少 1 個 Pod 可用
  # 或
  # minAvailable: "50%"    # 至少 50% 的 Pod 可用
  
  # 方式 2：最多不可用數
  # maxUnavailable: 1      # 最多 1 個 Pod 不可用
  
  selector:
    matchLabels:
      app: user-service
```

### 💡 選擇策略

```
場景 1：3 副本的服務
├── minAvailable: 2  → 保證至少 2 個，最多 1 個被中斷
└── maxUnavailable: 1 → 同樣效果

場景 2：副本數會變化的服務（HPA）
├── minAvailable: "50%"   → 無論多少副本，保持一半
└── maxUnavailable: "50%" → 最多一半被中斷

場景 3：單副本服務（如 Redis）
└── maxUnavailable: 0    → 不允許任何主動中斷
                          （需要先擴容或遷移資料）
```

---

## 🔧 動手練習

### 練習 1：查看 PDB 狀態

```bash
# 部署 PDB
kubectl apply -f k8s/pdb/pdb.yaml

# 查看 PDB
kubectl get pdb -n microservices

# 輸出範例：
# NAME               MIN AVAILABLE   MAX UNAVAILABLE   ALLOWED DISRUPTIONS   AGE
# user-service-pdb   1               N/A               2                     1m
#                    ↑                                 ↑
#                    最少可用                          還可以中斷幾個
```

### 練習 2：測試 PDB 保護

```bash
# 嘗試刪除超過限制的 Pod
kubectl delete pod -l app=user-service -n microservices --all

# 會看到部分 Pod 被刪除，但至少保留 minAvailable 個

# 查看事件
kubectl get events -n microservices --field-selector reason=DisruptionBlocked
```

### 練習 3：模擬節點維護

```bash
# 獲取節點名稱
kubectl get nodes

# 嘗試 drain 節點（會被 PDB 阻止或等待）
kubectl drain <node-name> --ignore-daemonsets --delete-emptydir-data

# 如果 PDB 阻止，會看到類似訊息：
# error: Cannot evict pod as it would violate the pod's disruption budget
```

---

## 📊 ResourceQuota - 命名空間資源配額

### 為什麼需要 ResourceQuota？

```
沒有 ResourceQuota：
┌─────────────────────────────────────────────────────┐
│                    Cluster                           │
│  ┌─────────────────────────────────────────────┐    │
│  │  Namespace A                                 │    │
│  │  Pod Pod Pod Pod Pod Pod Pod Pod Pod Pod ... │    │
│  │  ← 吃掉所有資源！                             │    │
│  └─────────────────────────────────────────────┘    │
│                                                      │
│  ┌─────────────────────────────────────────────┐    │
│  │  Namespace B                                 │    │
│  │  (沒有資源可用) ❌                           │    │
│  └─────────────────────────────────────────────┘    │
└─────────────────────────────────────────────────────┘

有 ResourceQuota：
┌─────────────────────────────────────────────────────┐
│                    Cluster                           │
│  ┌─────────────────────┐  ┌─────────────────────┐   │
│  │  Namespace A        │  │  Namespace B        │   │
│  │  CPU: 4 核          │  │  CPU: 4 核          │   │
│  │  Memory: 8Gi        │  │  Memory: 8Gi        │   │
│  │  Pods: 20           │  │  Pods: 20           │   │
│  └─────────────────────┘  └─────────────────────┘   │
└─────────────────────────────────────────────────────┘
```

### 配置範例

```yaml
# k8s/pdb/resource-quota.yaml
apiVersion: v1
kind: ResourceQuota
metadata:
  name: microservices-quota
  namespace: microservices
spec:
  hard:
    # 計算資源
    requests.cpu: "4"        # 總 CPU 請求上限
    limits.cpu: "8"          # 總 CPU 限制上限
    requests.memory: 4Gi     # 總記憶體請求上限
    limits.memory: 8Gi       # 總記憶體限制上限
    
    # 物件數量
    pods: "20"               # 最多 20 個 Pod
    services: "10"           # 最多 10 個 Service
    configmaps: "20"         # 最多 20 個 ConfigMap
    secrets: "20"            # 最多 20 個 Secret
    
    # 儲存
    persistentvolumeclaims: "10"
    requests.storage: 50Gi
```

### 🔧 練習：測試配額限制

```bash
# 部署 ResourceQuota
kubectl apply -f k8s/pdb/resource-quota.yaml

# 查看配額使用情況
kubectl describe quota -n microservices

# 輸出範例：
# Name:            microservices-quota
# Namespace:       microservices
# Resource         Used   Hard
# --------         ----   ----
# limits.cpu       2      8
# limits.memory    1Gi    8Gi
# pods             6      20
# requests.cpu     500m   4
# requests.memory  512Mi  4Gi

# 嘗試超過配額（會被拒絕）
kubectl run test-pod --image=nginx --requests='cpu=10' -n microservices
# Error: exceeded quota: microservices-quota
```

---

## 📏 LimitRange - 預設資源限制

### 為什麼需要 LimitRange？

```
問題：開發者忘記設定 resources

apiVersion: v1
kind: Pod
spec:
  containers:
    - name: app
      image: myapp
      # 沒有設定 resources！
      # Pod 可能吃掉大量資源

解決：LimitRange 提供預設值

apiVersion: v1
kind: LimitRange
metadata:
  name: default-limits
spec:
  limits:
    - type: Container
      default:           # 預設 limits
        cpu: 500m
        memory: 512Mi
      defaultRequest:    # 預設 requests
        cpu: 100m
        memory: 128Mi
```

### 配置範例

```yaml
apiVersion: v1
kind: LimitRange
metadata:
  name: microservices-limits
  namespace: microservices
spec:
  limits:
    - type: Container
      # 預設值（Pod 沒指定時套用）
      default:
        cpu: 500m
        memory: 512Mi
      defaultRequest:
        cpu: 100m
        memory: 128Mi
      
      # 強制限制（超過會被拒絕）
      min:
        cpu: 50m
        memory: 64Mi
      max:
        cpu: 2
        memory: 2Gi
    
    - type: Pod
      max:
        cpu: 4
        memory: 4Gi
```

### 🔧 練習：測試 LimitRange

```bash
# 部署 LimitRange
kubectl apply -f k8s/pdb/resource-quota.yaml

# 創建沒有指定 resources 的 Pod
kubectl run test-no-resources --image=nginx -n microservices

# 查看自動套用的 resources
kubectl get pod test-no-resources -n microservices -o yaml | grep -A 10 resources

# 清理
kubectl delete pod test-no-resources -n microservices
```

---

## 📌 三者的關係

```
┌─────────────────────────────────────────────────────────────┐
│                     Kubernetes 資源管理                      │
├─────────────────────────────────────────────────────────────┤
│                                                              │
│  LimitRange                ResourceQuota                     │
│  ──────────                ─────────────                     │
│  「每個容器」的限制          「整個 Namespace」的限制          │
│                                                              │
│  ┌─────────────┐           ┌─────────────────────────────┐  │
│  │ Container   │           │     Namespace               │  │
│  │ min: 50m    │           │                             │  │
│  │ max: 2 CPU  │           │  總 CPU: 4 核               │  │
│  │ default:    │           │  總 Memory: 8Gi             │  │
│  │   500m      │           │  總 Pods: 20                │  │
│  └─────────────┘           └─────────────────────────────┘  │
│                                                              │
│                                                              │
│  PodDisruptionBudget                                        │
│  ────────────────────                                        │
│  「主動中斷」時的保護                                         │
│                                                              │
│  ┌─────────────────────────────────────────┐                │
│  │  維護/更新時，至少保持 N 個 Pod 運行      │                │
│  └─────────────────────────────────────────┘                │
│                                                              │
└─────────────────────────────────────────────────────────────┘
```

---

## 🎯 生產環境建議

### 1. 所有關鍵服務都要有 PDB

```yaml
# 無狀態服務
minAvailable: 1    # 或 "50%"

# 有狀態服務（如 Redis 單節點）
maxUnavailable: 0  # 不允許主動中斷
```

### 2. 每個團隊/專案的 Namespace 都要有 ResourceQuota

```yaml
# 防止資源被某個團隊獨占
spec:
  hard:
    requests.cpu: "10"
    limits.cpu: "20"
    requests.memory: 20Gi
    limits.memory: 40Gi
```

### 3. 強制所有 Pod 設定 resources

```yaml
# 使用 LimitRange 設定最小值
spec:
  limits:
    - type: Container
      min:
        cpu: 10m
        memory: 32Mi
```

---

## ⚠️ 常見問題

### 問題 1：PDB 阻止 drain

```bash
# 錯誤訊息
error: Cannot evict pod as it would violate the pod's disruption budget

# 解決方案：
# 1. 先擴容，增加 Pod 數量
kubectl scale deployment/user-service --replicas=4 -n microservices

# 2. 再執行 drain
kubectl drain <node-name> --ignore-daemonsets

# 3. 完成後縮容
kubectl scale deployment/user-service --replicas=2 -n microservices
```

### 問題 2：超過 ResourceQuota

```bash
# 錯誤訊息
Error: exceeded quota: pods is limited to 20

# 解決方案：
# 1. 清理不需要的資源
kubectl delete pods --field-selector=status.phase=Failed -n microservices

# 2. 或申請增加配額
kubectl edit quota microservices-quota -n microservices
```

---

## ✅ 本章檢查清單

- [ ] 理解 PDB 的作用和主動/非主動中斷
- [ ] 能配置 minAvailable 和 maxUnavailable
- [ ] 理解 ResourceQuota 的用途
- [ ] 理解 LimitRange 的用途
- [ ] 知道三者的關係和適用場景

---

## 📚 延伸閱讀

- 下一章：[08-Ingress 流量管理](./08-ingress-networking.md)
- 相關配置：`k8s/pdb/`

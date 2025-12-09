# 06 - 滾動更新與回滾

## 📚 本章學習目標

完成本章後，你將能夠：
- 理解 Kubernetes 滾動更新的機制
- 執行零停機部署
- 快速回滾到之前的版本
- 配置更新策略

---

## 💡 什麼是滾動更新？

**滾動更新 (Rolling Update)** 是 Kubernetes 預設的部署策略，它逐步替換舊版本的 Pod，確保服務不中斷。

```
更新過程視覺化：

時間 T0（更新前）:
┌─────────┐ ┌─────────┐ ┌─────────┐
│ Pod v1  │ │ Pod v1  │ │ Pod v1  │
└─────────┘ └─────────┘ └─────────┘

時間 T1（開始更新）:
┌─────────┐ ┌─────────┐ ┌─────────┐ ┌─────────┐
│ Pod v1  │ │ Pod v1  │ │ Pod v1  │ │ Pod v2  │ ← 新 Pod 啟動
└─────────┘ └─────────┘ └─────────┘ └─────────┘

時間 T2（v2 就緒）:
┌─────────┐ ┌─────────┐ ┌─────────┐
│ Pod v1  │ │ Pod v1  │ │ Pod v2  │  ← 一個 v1 被終止
└─────────┘ └─────────┘ └─────────┘

時間 T3（繼續更新）:
┌─────────┐ ┌─────────┐ ┌─────────┐
│ Pod v1  │ │ Pod v2  │ │ Pod v2  │
└─────────┘ └─────────┘ └─────────┘

時間 T4（更新完成）:
┌─────────┐ ┌─────────┐ ┌─────────┐
│ Pod v2  │ │ Pod v2  │ │ Pod v2  │
└─────────┘ └─────────┘ └─────────┘
```

### 🎯 面試重點

> **Q: 滾動更新如何確保零停機？**
> 
> 1. 新 Pod 必須通過 **readinessProbe** 才接收流量
> 2. **maxUnavailable** 控制同時不可用的 Pod 數量
> 3. **maxSurge** 允許臨時超出期望副本數
> 4. 舊 Pod 收到 SIGTERM 後有 **terminationGracePeriodSeconds** 處理請求

---

## 📌 更新策略配置

### Deployment 中的策略設定

```yaml
# k8s/deployments/user-service.yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: user-service
spec:
  replicas: 3
  
  # 更新策略
  strategy:
    type: RollingUpdate
    rollingUpdate:
      maxSurge: 1        # 最多額外創建 1 個 Pod
      maxUnavailable: 0  # 更新時不允許有 Pod 不可用
```

### 💡 關鍵參數

| 參數 | 說明 | 建議值 |
|------|------|--------|
| `maxSurge` | 超出副本數的最大 Pod 數 | 1 或 25% |
| `maxUnavailable` | 更新時最多不可用的 Pod 數 | 0（零停機）|

### 常見策略組合

```yaml
# 策略 1：謹慎更新（零停機，較慢）
maxSurge: 1
maxUnavailable: 0

# 策略 2：快速更新（可能短暫降級）
maxSurge: 2
maxUnavailable: 1

# 策略 3：原地替換（節省資源）
maxSurge: 0
maxUnavailable: 1
```

---

## 🔧 動手練習

### 練習 1：觸發滾動更新

```bash
# 方法 1：重啟 Deployment（常用於配置變更）
kubectl rollout restart deployment/user-service -n microservices

# 方法 2：更新映像版本
kubectl set image deployment/user-service user-service=user-service:v2 -n microservices

# 方法 3：編輯 Deployment
kubectl edit deployment/user-service -n microservices
```

### 練習 2：觀察更新過程

```bash
# 查看 rollout 狀態
kubectl rollout status deployment/user-service -n microservices

# 輸出範例：
# Waiting for deployment "user-service" rollout to finish: 1 out of 3 new replicas have been updated...
# Waiting for deployment "user-service" rollout to finish: 2 out of 3 new replicas have been updated...
# deployment "user-service" successfully rolled out

# 即時監控 Pod 變化
kubectl get pods -n microservices -w
```

### 練習 3：查看部署歷史

```bash
# 查看歷史版本
kubectl rollout history deployment/user-service -n microservices

# 輸出範例：
# REVISION  CHANGE-CAUSE
# 1         <none>
# 2         <none>
# 3         kubectl set image deployment/user-service...

# 查看特定版本的詳細資訊
kubectl rollout history deployment/user-service -n microservices --revision=2
```

---

## ⏪ 回滾操作

### 回滾到上一版本

```bash
# 回滾到前一個版本
kubectl rollout undo deployment/user-service -n microservices

# 確認回滾狀態
kubectl rollout status deployment/user-service -n microservices
```

### 回滾到指定版本

```bash
# 先查看歷史
kubectl rollout history deployment/user-service -n microservices

# 回滾到指定版本
kubectl rollout undo deployment/user-service -n microservices --to-revision=1
```

### 💡 回滾的原理

```
回滾不是「還原」，而是「重新部署舊的 ReplicaSet」

Deployment
    │
    ├── ReplicaSet (revision 1) ──── 舊版本，副本數=0
    │
    ├── ReplicaSet (revision 2) ──── 當前版本，副本數=3
    │
    └── ReplicaSet (revision 3) ──── 新版本（失敗）

回滾後：

Deployment
    │
    ├── ReplicaSet (revision 1) ──── 舊版本，副本數=3 ← 重新啟用
    │
    ├── ReplicaSet (revision 2) ──── 當前版本，副本數=0
    │
    └── ReplicaSet (revision 3) ──── 新版本（失敗），副本數=0
```

---

## 🔧 進階練習：模擬失敗部署

### 練習：部署錯誤的映像

```bash
# 1. 故意設定不存在的映像
kubectl set image deployment/user-service \
  user-service=user-service:nonexistent \
  -n microservices

# 2. 觀察 Pod 狀態（會看到 ImagePullBackOff）
kubectl get pods -n microservices

# 3. 查看事件
kubectl get events -n microservices --sort-by='.lastTimestamp'

# 4. 回滾修復
kubectl rollout undo deployment/user-service -n microservices

# 5. 確認恢復
kubectl get pods -n microservices
```

---

## ⏸️ 暫停與恢復

### 批量更新時使用

```bash
# 暫停 rollout
kubectl rollout pause deployment/user-service -n microservices

# 進行多個修改（不會觸發更新）
kubectl set image deployment/user-service user-service=user-service:v2 -n microservices
kubectl set env deployment/user-service LOG_LEVEL=debug -n microservices

# 恢復 rollout（一次性套用所有變更）
kubectl rollout resume deployment/user-service -n microservices
```

### 💡 使用場景

```
不使用暫停：
  修改 1 → 觸發更新 1 → 修改 2 → 觸發更新 2 → 修改 3 → 觸發更新 3
  （3 次滾動更新，耗時且浪費資源）

使用暫停：
  暫停 → 修改 1 → 修改 2 → 修改 3 → 恢復 → 觸發更新
  （只有 1 次滾動更新）
```

---

## 📌 健康檢查的重要性

### 為什麼需要 Readiness Probe？

```yaml
spec:
  containers:
    - name: user-service
      # 就緒探針：決定何時接收流量
      readinessProbe:
        httpGet:
          path: /health
          port: 8001
        initialDelaySeconds: 5
        periodSeconds: 10
        failureThreshold: 3
      
      # 存活探針：決定是否重啟 Pod
      livenessProbe:
        httpGet:
          path: /health
          port: 8001
        initialDelaySeconds: 10
        periodSeconds: 30
        failureThreshold: 3
```

### ⚠️ 沒有 Readiness Probe 的風險

```
沒有 readinessProbe 時：

1. 新 Pod 創建
2. 容器啟動（但應用程式還在初始化）
3. K8s 認為 Pod 就緒 ← 實際上還沒準備好！
4. 流量導入
5. 請求失敗！❌

有 readinessProbe 時：

1. 新 Pod 創建
2. 容器啟動
3. K8s 開始探測 /health
4. 等待探測成功
5. Pod 標記為就緒
6. 流量導入
7. 正常服務 ✅
```

---

## 🎯 生產環境最佳實踐

### 1. 記錄變更原因

```bash
# 使用 --record 記錄命令（已棄用，但仍可用）
kubectl set image deployment/user-service user-service=user-service:v2 \
  -n microservices --record

# 或使用 annotation
kubectl annotate deployment/user-service \
  kubernetes.io/change-cause="Update to v2 for feature X" \
  -n microservices
```

### 2. 設定歷史版本限制

```yaml
spec:
  revisionHistoryLimit: 10    # 保留 10 個版本（預設）
```

### 3. 結合 PDB 使用

```yaml
# 確保更新時至少有 1 個 Pod 可用
apiVersion: policy/v1
kind: PodDisruptionBudget
metadata:
  name: user-service-pdb
spec:
  minAvailable: 1
  selector:
    matchLabels:
      app: user-service
```

---

## 🔧 使用練習腳本

```bash
# 互動式練習滾動更新和回滾
./scripts/practice-rollout.sh

# 功能：
# 1. 查看當前部署狀態
# 2. 觸發滾動更新
# 3. 查看 rollout 狀態
# 4. 查看部署歷史
# 5. 回滾到上一版本
# 6. 回滾到指定版本
# 7. 模擬失敗部署
# 8. 暫停/恢復 rollout
```

---

## ✅ 本章檢查清單

- [ ] 理解滾動更新的原理
- [ ] 能配置 maxSurge 和 maxUnavailable
- [ ] 能觸發和觀察滾動更新
- [ ] 能回滾到之前的版本
- [ ] 理解 Readiness Probe 的重要性
- [ ] 知道何時使用暫停/恢復

---

## 📚 延伸閱讀

- 下一章：[07-PDB 與資源配額](./07-pdb-resource-quota.md)
- 相關配置：`k8s/deployments/`
- 練習腳本：`scripts/practice-rollout.sh`

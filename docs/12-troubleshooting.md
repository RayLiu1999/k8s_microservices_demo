# 12 - 故障排除與維運

## 📚 本章學習目標

完成本章後，你將能夠：
- 診斷常見的 K8s 問題
- 使用正確的工具和命令除錯
- 掌握日常維運操作
- 建立故障排除的思維框架

---

## 🧠 故障排除思維框架

### 診斷步驟

```
┌─────────────────────────────────────────────────────────────────┐
│                    故障排除流程                                  │
├─────────────────────────────────────────────────────────────────┤
│                                                                  │
│  1. 確認問題範圍                                                 │
│     ─────────────                                               │
│     - 哪個服務？哪個 Pod？                                       │
│     - 何時開始？                                                 │
│     - 影響範圍？                                                 │
│                                                                  │
│                         │                                        │
│                         ▼                                        │
│                                                                  │
│  2. 收集資訊                                                     │
│     ─────────                                                   │
│     - kubectl get pods/events                                   │
│     - kubectl describe                                          │
│     - kubectl logs                                              │
│                                                                  │
│                         │                                        │
│                         ▼                                        │
│                                                                  │
│  3. 分析原因                                                     │
│     ─────────                                                   │
│     - 事件時間線                                                 │
│     - 錯誤訊息                                                   │
│     - 資源狀態                                                   │
│                                                                  │
│                         │                                        │
│                         ▼                                        │
│                                                                  │
│  4. 執行修復                                                     │
│     ─────────                                                   │
│     - 修改配置                                                   │
│     - 重啟服務                                                   │
│     - 回滾版本                                                   │
│                                                                  │
│                         │                                        │
│                         ▼                                        │
│                                                                  │
│  5. 驗證並記錄                                                   │
│     ─────────────                                               │
│     - 確認問題解決                                               │
│     - 記錄根因和解決方案                                         │
│     - 建立預防措施                                               │
│                                                                  │
└─────────────────────────────────────────────────────────────────┘
```

---

## 🔍 常見問題診斷

### 問題 1：Pod 卡在 Pending

```bash
# 症狀
kubectl get pods -n microservices
# NAME              READY   STATUS    RESTARTS   AGE
# user-service-xxx  0/1     Pending   0          5m

# 診斷步驟
kubectl describe pod user-service-xxx -n microservices

# 常見原因和解決方案：
```

| Events 訊息 | 原因 | 解決方案 |
|------------|------|---------|
| `Insufficient cpu` | CPU 不足 | 減少 requests 或增加 Node |
| `Insufficient memory` | 記憶體不足 | 減少 requests 或增加 Node |
| `FailedScheduling` | 沒有符合條件的 Node | 檢查 nodeSelector/affinity |
| `Unschedulable` | Node 被標記為不可調度 | `kubectl uncordon <node>` |
| `PersistentVolumeClaim not found` | PVC 不存在 | 創建 PVC |

```bash
# 檢查 Node 資源
kubectl describe nodes | grep -A 5 "Allocated resources"

# 檢查 PVC 狀態
kubectl get pvc -n microservices
```

---

### 問題 2：Pod 在 CrashLoopBackOff

```bash
# 症狀
kubectl get pods -n microservices
# NAME              READY   STATUS             RESTARTS   AGE
# user-service-xxx  0/1     CrashLoopBackOff   5          5m

# 診斷步驟

# 1. 查看當前日誌
kubectl logs user-service-xxx -n microservices

# 2. 查看上一次 crash 的日誌
kubectl logs user-service-xxx -n microservices --previous

# 3. 查看詳細狀態
kubectl describe pod user-service-xxx -n microservices
```

| 常見原因 | 日誌/事件特徵 | 解決方案 |
|---------|-------------|---------|
| 應用程式錯誤 | Python/Java 異常 | 修復程式碼 |
| 配置錯誤 | 找不到環境變數 | 檢查 ConfigMap |
| 依賴服務不可用 | 連接超時 | 確認依賴服務狀態 |
| OOMKilled | Exit Code 137 | 增加記憶體 limits |
| 健康檢查失敗 | Liveness probe failed | 調整探針參數 |

```bash
# 檢查容器退出碼
kubectl get pod user-service-xxx -n microservices -o jsonpath='{.status.containerStatuses[0].lastState.terminated.exitCode}'

# Exit Code 含義：
# 0   - 正常退出
# 1   - 應用程式錯誤
# 137 - SIGKILL (OOMKilled)
# 143 - SIGTERM (正常終止)
```

---

### 問題 3：Pod 在 ImagePullBackOff

```bash
# 症狀
kubectl get pods -n microservices
# NAME              READY   STATUS             RESTARTS   AGE
# user-service-xxx  0/1     ImagePullBackOff   0          5m

# 診斷
kubectl describe pod user-service-xxx -n microservices | grep -A 5 Events
```

| 原因 | 解決方案 |
|------|---------|
| 映像名稱錯誤 | 確認映像名稱和 tag |
| 映像不存在 | 建構並推送映像 |
| 私有 registry 認證失敗 | 配置 imagePullSecrets |
| 網路問題 | 檢查 Node 網路連線 |

```bash
# 創建 docker registry secret
kubectl create secret docker-registry my-registry-secret \
  --docker-server=<registry-url> \
  --docker-username=<username> \
  --docker-password=<password> \
  -n microservices

# 在 Deployment 中使用
spec:
  template:
    spec:
      imagePullSecrets:
        - name: my-registry-secret
```

---

### 問題 4：Service 無法連接

```bash
# 症狀：curl service 失敗
kubectl run tmp --image=curlimages/curl -it --rm -- curl user-service:8001/health
# Connection refused

# 診斷步驟

# 1. 檢查 Service
kubectl get svc user-service -n microservices

# 2. 檢查 Endpoints
kubectl get endpoints user-service -n microservices
# 如果 ENDPOINTS 是 <none>，問題在 Pod 或 selector

# 3. 檢查 Pod labels
kubectl get pods -n microservices --show-labels

# 4. 檢查 Service selector
kubectl get svc user-service -n microservices -o yaml | grep -A 3 selector
```

| 問題 | 解決方案 |
|------|---------|
| Endpoints 為空 | Pod selector 不匹配，修正 labels |
| Pod 不健康 | Pod 的 readinessProbe 失敗 |
| Port 不匹配 | 確認 Service port 和 targetPort |

---

### 問題 5：記憶體/CPU 問題

```bash
# 檢查資源使用
kubectl top pods -n microservices
kubectl top nodes

# 檢查 OOMKilled
kubectl get pods -n microservices -o jsonpath='{range .items[*]}{.metadata.name}{"\t"}{.status.containerStatuses[0].lastState.terminated.reason}{"\n"}{end}'

# 檢查資源限制
kubectl get pods -n microservices -o jsonpath='{range .items[*]}{.metadata.name}{"\t"}{.spec.containers[0].resources}{"\n"}{end}'
```

**解決方案：**

```yaml
# 調整資源配置
spec:
  containers:
    - name: app
      resources:
        requests:
          memory: "256Mi"   # 增加
          cpu: "100m"
        limits:
          memory: "512Mi"   # 增加
          cpu: "500m"
```

---

## 🛠️ 必備診斷命令

### 快速診斷腳本

```bash
#!/bin/bash
# diagnose.sh - 快速診斷腳本

NAMESPACE=${1:-microservices}

echo "=== Pod 狀態 ==="
kubectl get pods -n $NAMESPACE -o wide

echo ""
echo "=== 非 Running 的 Pod ==="
kubectl get pods -n $NAMESPACE --field-selector=status.phase!=Running

echo ""
echo "=== 最近事件 ==="
kubectl get events -n $NAMESPACE --sort-by='.lastTimestamp' | tail -20

echo ""
echo "=== 資源使用 ==="
kubectl top pods -n $NAMESPACE 2>/dev/null || echo "Metrics 不可用"

echo ""
echo "=== Service/Endpoints ==="
kubectl get svc,endpoints -n $NAMESPACE
```

### 常用命令速查

```bash
# === Pod 診斷 ===
kubectl get pods -n <ns> -o wide                    # 列出 Pod
kubectl describe pod <pod> -n <ns>                  # 詳細資訊
kubectl logs <pod> -n <ns> -f                       # 即時日誌
kubectl logs <pod> -n <ns> --previous               # 上次日誌
kubectl exec -it <pod> -n <ns> -- /bin/sh           # 進入容器

# === 事件 ===
kubectl get events -n <ns> --sort-by='.lastTimestamp'
kubectl get events -n <ns> --field-selector type=Warning

# === 資源 ===
kubectl top pods -n <ns>
kubectl top nodes
kubectl describe node <node> | grep -A 10 Conditions

# === 網路 ===
kubectl get svc,endpoints -n <ns>
kubectl run tmp --image=curlimages/curl -it --rm -- curl <url>

# === 配置 ===
kubectl get configmap -n <ns>
kubectl get secret -n <ns>
```

---

## 🔧 日常維運操作

### 1. 滾動重啟

```bash
# 重啟 Deployment（滾動更新）
kubectl rollout restart deployment/<name> -n <ns>

# 等待完成
kubectl rollout status deployment/<name> -n <ns>
```

### 2. 擴展/縮容

```bash
# 手動擴展
kubectl scale deployment/<name> --replicas=5 -n <ns>

# 查看 HPA 狀態
kubectl get hpa -n <ns>
```

### 3. 節點維護

```bash
# 標記節點為不可調度
kubectl cordon <node>

# 驅逐 Pod 並標記為不可調度
kubectl drain <node> --ignore-daemonsets --delete-emptydir-data

# 恢復調度
kubectl uncordon <node>
```

### 4. 備份和恢復

```bash
# 導出資源
kubectl get all -n <ns> -o yaml > backup.yaml

# 恢復
kubectl apply -f backup.yaml
```

---

## 📊 使用 k9s 進行維運

### k9s 常用快捷鍵

```
基本操作：
  :       - 切換資源類型（輸入 pods, deploy, svc 等）
  /       - 搜尋/過濾
  Enter   - 進入/查看詳情
  Esc     - 返回

Pod 操作：
  l       - 查看日誌
  s       - 進入 shell
  d       - describe
  y       - 查看 YAML
  ctrl+k  - 刪除

其他：
  ?       - 幫助
  ctrl+a  - 顯示所有 namespace
  0-9     - 切換 namespace
```

### 啟動 k9s

```bash
# 啟動
k9s

# 指定 namespace
k9s -n microservices

# 唯讀模式
k9s --readonly
```

---

## 🎯 生產環境維運檢查清單

### 每日檢查

```bash
# 1. 檢查 Pod 狀態
kubectl get pods --all-namespaces | grep -v Running

# 2. 檢查節點狀態
kubectl get nodes
kubectl top nodes

# 3. 檢查告警
# 查看 AlertManager 或 Grafana

# 4. 檢查日誌中的錯誤
# 在 Grafana/Loki 中查詢
```

### 每週檢查

```bash
# 1. 資源使用趨勢
# 查看 Grafana Dashboard

# 2. PVC 使用率
kubectl get pvc --all-namespaces

# 3. 證書過期
kubectl get certificates --all-namespaces

# 4. Image 版本
kubectl get pods -o jsonpath='{range .items[*]}{.spec.containers[*].image}{"\n"}{end}' | sort | uniq
```

---

## 📝 故障記錄模板

```markdown
# 故障報告

## 基本資訊
- 時間：2024-XX-XX HH:MM
- 影響服務：user-service
- 影響範圍：所有用戶無法登入
- 持續時間：15 分鐘

## 時間線
- HH:MM - 告警觸發
- HH:MM - 開始調查
- HH:MM - 確認根因
- HH:MM - 執行修復
- HH:MM - 服務恢復

## 根因
配置錯誤導致應用程式無法連接資料庫

## 解決方案
1. 修正 ConfigMap 中的連接字串
2. 重啟 Deployment

## 後續行動
- [ ] 添加連接測試的健康檢查
- [ ] 改進監控告警
- [ ] 更新部署流程
```

---

## ⚠️ 緊急故障處理

### 快速回滾

```bash
# 回滾 Deployment
kubectl rollout undo deployment/<name> -n <ns>

# 回滾到指定版本
kubectl rollout undo deployment/<name> --to-revision=<num> -n <ns>

# 使用 ArgoCD 回滾
argocd app rollback <app-name> <revision>
```

### 緊急擴容

```bash
# 擴容
kubectl scale deployment/<name> --replicas=10 -n <ns>

# 或調整 HPA
kubectl patch hpa <name> -n <ns> --type='json' \
  -p='[{"op": "replace", "path": "/spec/maxReplicas", "value": 20}]'
```

### 緊急隔離

```bash
# 標記 Pod 為維護（從 Service 移除）
kubectl label pod <pod> maintenance=true -n <ns>
kubectl patch svc <svc> -n <ns> --type='json' \
  -p='[{"op": "add", "path": "/spec/selector/maintenance", "value": "false"}]'
```

---

## ✅ 本章檢查清單

- [ ] 能診斷 Pending Pod
- [ ] 能診斷 CrashLoopBackOff
- [ ] 能檢查 Service 連線問題
- [ ] 熟悉常用診斷命令
- [ ] 能使用 k9s 進行維運
- [ ] 知道如何快速回滾

---

## 📚 延伸閱讀

- 附錄：[命令速查表](./appendix-a1-commands.md)
- 練習腳本：`scripts/practice-rollout.sh`

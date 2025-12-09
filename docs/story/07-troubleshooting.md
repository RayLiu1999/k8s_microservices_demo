# 🔧 第七章：故障排除實戰

> 凌晨 3 點，小明被電話吵醒。
> 「網站掛了！」
> 這是每個 SRE 都會遇到的場景。
> 這一章，我們來學習如何快速定位和解決問題。

---

## 🚨 問題發生了！

```
┌─────────────────────────────────────────────────────────────────┐
│                    事故時間線                                    │
├─────────────────────────────────────────────────────────────────┤
│                                                                  │
│  03:00  PagerDuty 告警：order-service 錯誤率 > 50%              │
│                                                                  │
│  03:01  小明被吵醒，打開電腦                                    │
│                                                                  │
│  03:02  「冷靜！按照 SOP 來」                                   │
│                                                                  │
│         Step 1: 確認問題範圍                                    │
│         Step 2: 快速止血                                        │
│         Step 3: 深入調查                                        │
│         Step 4: 根本修復                                        │
│         Step 5: 事後檢討                                        │
│                                                                  │
└─────────────────────────────────────────────────────────────────┘
```

---

## 🔍 Step 1：確認問題範圍

首先，快速了解發生了什麼：

```bash
# 1. 看所有 Pod 狀態
kubectl get pods -A | grep -v Running

# 輸出可能是：
# NAMESPACE      NAME                           READY   STATUS             AGE
# microservices  order-service-xxx-abc          0/1     CrashLoopBackOff   5m
# microservices  order-service-xxx-def          0/1     CrashLoopBackOff   5m

# 2. 看最近發生了什麼事件
kubectl get events -n microservices --sort-by='.lastTimestamp' | tail -20

# 3. 檢查 HPA 狀態
kubectl get hpa -n microservices

# 4. 打開 Grafana 看監控儀表板
# http://grafana.local
```

**從這些資訊，你可以知道：**

```
┌─────────────────────────────────────────────────────────────────┐
│                    問題初步判斷                                  │
├─────────────────────────────────────────────────────────────────┤
│                                                                  │
│  Pod 狀態                    可能原因                           │
│  ─────────────               ─────────                          │
│  CrashLoopBackOff            程式啟動失敗，不斷重啟             │
│  ImagePullBackOff            拉取 Image 失敗                    │
│  Pending                     沒有足夠資源調度                   │
│  OOMKilled                   記憶體不足被砍                     │
│  Evicted                     節點資源不足，被驅逐               │
│                                                                  │
│  事件類型                    可能原因                           │
│  ─────────                   ─────────                          │
│  FailedScheduling            沒有節點可以放                     │
│  FailedMount                 掛載 Volume 失敗                   │
│  Unhealthy                   健康檢查失敗                       │
│  BackOff                     重啟次數太多                       │
│                                                                  │
└─────────────────────────────────────────────────────────────────┘
```

---

## 🩹 Step 2：快速止血

確認問題後，先想辦法恢復服務：

```bash
# 如果是新版本造成的問題，立刻回滾
kubectl rollout undo deployment/order-service -n microservices

# 如果是單一 Pod 有問題，先刪掉讓它重建
kubectl delete pod order-service-xxx-abc -n microservices

# 如果是資源不足，先擴展
kubectl scale deployment/order-service --replicas=5 -n microservices

# 如果是某個節點有問題，先隔離它
kubectl cordon problematic-node
kubectl drain problematic-node --ignore-daemonsets
```

**止血的原則：**

```
┌─────────────────────────────────────────────────────────────────┐
│                    止血優先順序                                  │
├─────────────────────────────────────────────────────────────────┤
│                                                                  │
│  1. 恢復服務比找原因重要                                        │
│     先讓系統能動，再慢慢查                                      │
│                                                                  │
│  2. 優先用最簡單的方法                                          │
│     回滾比修 Bug 快                                             │
│     重啟比分析問題快                                            │
│                                                                  │
│  3. 保留證據                                                    │
│     先截圖、存 log                                              │
│     不要急著刪除有問題的 Pod（可以先 cordon）                  │
│                                                                  │
└─────────────────────────────────────────────────────────────────┘
```

---

## 🔬 Step 3：深入調查

服務恢復後，開始調查根本原因：

### 查看 Pod 詳細資訊

```bash
# 看 Pod 的詳細狀態
kubectl describe pod order-service-xxx-abc -n microservices

# 輸出會包含：
# - 事件歷史（Events）
# - 容器狀態（Container Status）
# - 重啟次數（Restart Count）
# - 最後終止原因（Last State）
```

### 查看日誌

```bash
# 看當前日誌
kubectl logs order-service-xxx-abc -n microservices

# 看之前掛掉的容器的日誌（-p = previous）
kubectl logs order-service-xxx-abc -n microservices -p

# 即時追蹤日誌
kubectl logs -f order-service-xxx-abc -n microservices

# 看最後 100 行
kubectl logs --tail=100 order-service-xxx-abc -n microservices

# 用 Loki 查詢（在 Grafana）
{app="order-service"} |= "error"
```

### 進入容器除錯

```bash
# 進入容器內部
kubectl exec -it order-service-xxx-abc -n microservices -- /bin/sh

# 在容器內可以：
# - 檢查環境變數
env

# - 檢查網路連線
curl http://user-service:8001/health

# - 檢查檔案系統
ls -la /app

# - 檢查程序狀態
ps aux
```

### 檢查資源使用

```bash
# 看 Pod 資源使用
kubectl top pods -n microservices

# 看 Node 資源使用
kubectl top nodes

# 在 Grafana 看歷史趨勢
# Dashboard: Kubernetes / Pods
```

---

## 🎯 常見問題診斷

### 問題 1：CrashLoopBackOff

```
┌─────────────────────────────────────────────────────────────────┐
│                CrashLoopBackOff 診斷                            │
├─────────────────────────────────────────────────────────────────┤
│                                                                  │
│  症狀：Pod 不斷重啟                                             │
│                                                                  │
│  檢查步驟：                                                     │
│                                                                  │
│  1. 看日誌找錯誤訊息                                           │
│     kubectl logs pod-name -p                                    │
│                                                                  │
│  2. 常見原因：                                                  │
│     ├── 程式 panic/exception                                   │
│     ├── 找不到必要的環境變數                                   │
│     ├── 找不到必要的設定檔                                     │
│     ├── 資料庫連線失敗                                         │
│     └── 健康檢查設定太嚴格                                     │
│                                                                  │
│  3. 解決方法：                                                  │
│     ├── 修正程式 Bug                                           │
│     ├── 檢查 ConfigMap/Secret                                  │
│     ├── 調整 livenessProbe 設定                                │
│     └── 確認相依服務可用                                       │
│                                                                  │
└─────────────────────────────────────────────────────────────────┘
```

### 問題 2：OOMKilled

```
┌─────────────────────────────────────────────────────────────────┐
│                 OOMKilled 診斷                                   │
├─────────────────────────────────────────────────────────────────┤
│                                                                  │
│  症狀：Pod 被殺掉，Exit Code: 137                              │
│                                                                  │
│  檢查步驟：                                                     │
│                                                                  │
│  1. 確認記憶體限制                                             │
│     kubectl describe pod pod-name | grep -A5 Limits            │
│                                                                  │
│  2. 看記憶體使用趨勢                                           │
│     kubectl top pod pod-name                                   │
│     或在 Grafana 看歷史                                        │
│                                                                  │
│  3. 常見原因：                                                  │
│     ├── 記憶體洩漏（Memory Leak）                              │
│     ├── 記憶體限制設太低                                       │
│     ├── 資料量突然增加                                         │
│     └── 併發請求太多                                           │
│                                                                  │
│  4. 解決方法：                                                  │
│     ├── 增加 memory limits                                     │
│     ├── 修復記憶體洩漏                                         │
│     ├── 增加 Pod 數量分散負載                                  │
│     └── 加入限流機制                                           │
│                                                                  │
└─────────────────────────────────────────────────────────────────┘
```

### 問題 3：Pending（無法調度）

```
┌─────────────────────────────────────────────────────────────────┐
│                  Pending 診斷                                    │
├─────────────────────────────────────────────────────────────────┤
│                                                                  │
│  症狀：Pod 一直處於 Pending 狀態                               │
│                                                                  │
│  檢查步驟：                                                     │
│                                                                  │
│  1. 看 Pod 事件                                                │
│     kubectl describe pod pod-name                              │
│     → 找 Events 區塊的 FailedScheduling                        │
│                                                                  │
│  2. 常見原因：                                                  │
│     ├── 沒有足夠的 CPU/Memory                                  │
│     │   → 0/3 nodes are available: 3 Insufficient cpu          │
│     ├── 沒有符合 nodeSelector 的節點                           │
│     ├── PVC 無法綁定                                           │
│     └── 資源配額已達上限                                       │
│                                                                  │
│  3. 解決方法：                                                  │
│     ├── 增加節點或節點規格                                     │
│     ├── 減少 Pod 的 resource requests                          │
│     ├── 刪除不需要的 Pod                                       │
│     └── 增加 ResourceQuota                                     │
│                                                                  │
└─────────────────────────────────────────────────────────────────┘
```

### 問題 4：Service 連不到

```
┌─────────────────────────────────────────────────────────────────┐
│               Service 連線問題診斷                               │
├─────────────────────────────────────────────────────────────────┤
│                                                                  │
│  症狀：服務之間無法連線                                        │
│                                                                  │
│  檢查步驟：                                                     │
│                                                                  │
│  1. 確認 Service 存在                                          │
│     kubectl get svc -n microservices                           │
│                                                                  │
│  2. 確認 Endpoints 有 Pod                                      │
│     kubectl get endpoints user-service -n microservices        │
│     → 如果是空的，表示沒有 Pod 符合 selector                   │
│                                                                  │
│  3. 測試 DNS 解析                                              │
│     kubectl run test --rm -it --image=busybox -- nslookup \   │
│       user-service.microservices.svc.cluster.local             │
│                                                                  │
│  4. 測試連線                                                   │
│     kubectl run test --rm -it --image=busybox -- wget -qO- \  │
│       http://user-service.microservices:8001/health            │
│                                                                  │
│  5. 常見原因：                                                  │
│     ├── Service selector 和 Pod label 不匹配                   │
│     ├── Pod 的 readinessProbe 失敗                             │
│     ├── 網路策略（NetworkPolicy）阻擋                          │
│     └── 端口設定錯誤                                           │
│                                                                  │
└─────────────────────────────────────────────────────────────────┘
```

---

## 📊 善用監控加速診斷

```
┌─────────────────────────────────────────────────────────────────┐
│                  監控工具對照表                                  │
├─────────────────────────────────────────────────────────────────┤
│                                                                  │
│  我想知道...                        用什麼工具                  │
│  ────────────                       ───────────                 │
│                                                                  │
│  現在 CPU/Memory 使用率             kubectl top / Grafana       │
│  過去 24 小時的趨勢                 Grafana                     │
│  錯誤日誌                           kubectl logs / Loki        │
│  哪個 Pod 有問題                    kubectl get pods            │
│  為什麼 Pod 啟動失敗               kubectl describe pod        │
│  最近發生什麼事件                   kubectl get events          │
│  API 回應時間                       Prometheus / Grafana        │
│  告警歷史                           AlertManager                │
│                                                                  │
└─────────────────────────────────────────────────────────────────┘
```

---

## 📝 Step 4 & 5：修復與事後檢討

問題解決後，要做兩件事：

### 1. 永久修復

```
┌─────────────────────────────────────────────────────────────────┐
│                    永久修復清單                                  │
├─────────────────────────────────────────────────────────────────┤
│                                                                  │
│  □ 修正程式碼中的 Bug                                          │
│  □ 更新 Deployment YAML（資源限制、探針設定等）               │
│  □ 提交 PR，經過 Review 後合併                                 │
│  □ 等 ArgoCD 自動部署                                          │
│  □ 驗證問題已解決                                              │
│  □ 更新告警規則（如果需要）                                    │
│                                                                  │
└─────────────────────────────────────────────────────────────────┘
```

### 2. 寫事後檢討報告（Postmortem）

```markdown
# 事故報告：Order Service 當機

## 基本資訊
- 事故時間：2024-01-15 03:00 - 03:30
- 影響範圍：所有訂單功能無法使用
- 影響時長：30 分鐘

## 時間線
- 03:00 - 告警觸發
- 03:02 - On-call 工程師收到通知
- 03:05 - 確認問題：order-service OOMKilled
- 03:10 - 止血：增加記憶體限制並重啟
- 03:15 - 服務恢復
- 03:30 - 確認穩定

## 根本原因
雙 11 活動開始，訂單量是平時的 10 倍。
原本的記憶體限制（256Mi）不足以處理這麼多併發請求。

## 修復措施
1. 臨時：增加記憶體限制到 512Mi
2. 永久：
   - 優化程式碼，減少記憶體使用
   - 設定 HPA 在高負載時自動擴展
   - 新增記憶體使用告警

## 預防措施
1. 大型活動前進行壓力測試
2. 設定更敏感的記憶體告警
3. 預先擴展資源
```

---

## 🧰 故障排除工具箱

```bash
# 快速診斷腳本
#!/bin/bash
# troubleshoot.sh

NAMESPACE=${1:-microservices}

echo "=== Pod 狀態 ==="
kubectl get pods -n $NAMESPACE

echo ""
echo "=== 異常 Pod ==="
kubectl get pods -n $NAMESPACE | grep -v Running | grep -v Completed

echo ""
echo "=== 最近事件 ==="
kubectl get events -n $NAMESPACE --sort-by='.lastTimestamp' | tail -10

echo ""
echo "=== 資源使用 ==="
kubectl top pods -n $NAMESPACE

echo ""
echo "=== HPA 狀態 ==="
kubectl get hpa -n $NAMESPACE
```

---

## 🎯 本章重點回顧

**故障排除五步驟：**

```
1. 確認範圍 → 快速了解問題影響
2. 快速止血 → 先恢復服務
3. 深入調查 → 找到根本原因
4. 永久修復 → 避免問題再發生
5. 事後檢討 → 學習經驗
```

**常用命令：**

| 目的 | 命令 |
|------|------|
| 看 Pod 狀態 | `kubectl get pods` |
| 看詳細資訊 | `kubectl describe pod <name>` |
| 看日誌 | `kubectl logs <pod>` |
| 看之前的日誌 | `kubectl logs <pod> -p` |
| 進入容器 | `kubectl exec -it <pod> -- /bin/sh` |
| 看資源使用 | `kubectl top pods` |
| 看事件 | `kubectl get events` |
| 回滾 | `kubectl rollout undo deployment/<name>` |

---

## 🎉 恭喜完成！

你已經完成了整個系列的學習：

```
┌─────────────────────────────────────────────────────────────────┐
│                    學習路線回顧                                  │
├─────────────────────────────────────────────────────────────────┤
│                                                                  │
│  ✅ 序章：微服務的誕生                                          │
│     └─ 為什麼需要微服務架構                                    │
│                                                                  │
│  ✅ 第一章：Docker                                              │
│     └─ 如何把服務打包成容器                                    │
│                                                                  │
│  ✅ 第二章：Kubernetes                                          │
│     └─ 如何管理大量容器                                        │
│                                                                  │
│  ✅ 第三章：監控與可觀測性                                      │
│     └─ 如何知道系統狀態                                        │
│                                                                  │
│  ✅ 第四章：自動擴展 HPA                                        │
│     └─ 如何應對流量變化                                        │
│                                                                  │
│  ✅ 第五章：滾動更新                                            │
│     └─ 如何零停機更新                                          │
│                                                                  │
│  ✅ 第六章：GitOps                                              │
│     └─ 如何自動化部署                                          │
│                                                                  │
│  ✅ 第七章：故障排除                                            │
│     └─ 如何快速解決問題                                        │
│                                                                  │
└─────────────────────────────────────────────────────────────────┘
```

**你現在已經具備了管理生產級 Kubernetes 環境的基礎知識！**

繼續練習，繼續學習，成為優秀的雲原生工程師！ 🚀

---

← [上一章：GitOps 與 ArgoCD](./06-gitops-argocd.md) | [回到目錄](./README.md)

# 🔄 第五章：滾動更新與發布策略

> 快樂購要上新功能了！
> 但小明很擔心：上次更新時，網站停機了 30 分鐘。
> 這次，他要學習「零停機更新」！

---

## 😰 上次更新的悲劇

```
上次更新流程：

14:00 - 準備更新到 v2.0
        小明：「先把舊版本停掉」
        
14:01 - 所有 order-service 停止
        使用者：「怎麼訂單送不出去？」
        
14:05 - 開始部署新版本
        小明：「正在啟動中...」
        
14:15 - 新版本啟動完成
        小明：「好了！」
        
14:16 - 發現新版本有 Bug！
        使用者：「訂單金額算錯了！」
        
14:20 - 緊急回滾
        小明：「把舊版本找回來...在哪？」
        
14:35 - 終於恢復
        老闆：「這 35 分鐘損失了多少訂單？」
```

**問題總結：**
1. ❌ 停機時間太長
2. ❌ 新版本有 Bug 沒有及時發現
3. ❌ 回滾太慢

---

## 💡 滾動更新（Rolling Update）

Kubernetes 的滾動更新是這樣運作的：

```
┌─────────────────────────────────────────────────────────────────┐
│                    滾動更新過程                                  │
├─────────────────────────────────────────────────────────────────┤
│                                                                  │
│  Step 1: 目前狀態                                               │
│  ┌───────┐ ┌───────┐ ┌───────┐ ┌───────┐                       │
│  │v1 Pod │ │v1 Pod │ │v1 Pod │ │v1 Pod │                       │
│  │  ✓    │ │  ✓    │ │  ✓    │ │  ✓    │                       │
│  └───────┘ └───────┘ └───────┘ └───────┘                       │
│                                                                  │
│  Step 2: 啟動第一個新版本                                       │
│  ┌───────┐ ┌───────┐ ┌───────┐ ┌───────┐ ┌───────┐             │
│  │v1 Pod │ │v1 Pod │ │v1 Pod │ │v1 Pod │ │v2 Pod │ ← 新的     │
│  │  ✓    │ │  ✓    │ │  ✓    │ │  ✓    │ │啟動中 │             │
│  └───────┘ └───────┘ └───────┘ └───────┘ └───────┘             │
│                                                                  │
│  Step 3: 新版本就緒，關閉一個舊版本                             │
│  ┌───────┐ ┌───────┐ ┌───────┐ ┌───────┐                       │
│  │v1 Pod │ │v1 Pod │ │v1 Pod │ │v2 Pod │ ← 就緒了！            │
│  │  ✓    │ │  ✓    │ │  ✓    │ │  ✓    │                       │
│  └───────┘ └───────┘ └───────┘ └───────┘                       │
│                       ↑                                         │
│                       關閉一個舊的                               │
│                                                                  │
│  Step 4: 重複這個過程...                                        │
│  ┌───────┐ ┌───────┐ ┌───────┐ ┌───────┐                       │
│  │v1 Pod │ │v1 Pod │ │v2 Pod │ │v2 Pod │                       │
│  │  ✓    │ │  ✓    │ │  ✓    │ │  ✓    │                       │
│  └───────┘ └───────┘ └───────┘ └───────┘                       │
│                                                                  │
│  Step 5: 完成！                                                 │
│  ┌───────┐ ┌───────┐ ┌───────┐ ┌───────┐                       │
│  │v2 Pod │ │v2 Pod │ │v2 Pod │ │v2 Pod │                       │
│  │  ✓    │ │  ✓    │ │  ✓    │ │  ✓    │                       │
│  └───────┘ └───────┘ └───────┘ └───────┘                       │
│                                                                  │
│  整個過程中，永遠有 Pod 在服務，使用者完全感覺不到！            │
│                                                                  │
└─────────────────────────────────────────────────────────────────┘
```

**這就像餐廳換班：**

```
不是：所有服務生下班 → 沒人服務 → 新服務生上班
而是：新服務生先來 → 一個一個交接 → 舊服務生才離開

客人完全不會感覺到換班了！
```

---

## 📝 滾動更新設定

在 Deployment 中設定：

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: order-service
spec:
  replicas: 4
  
  # 滾動更新策略
  strategy:
    type: RollingUpdate
    rollingUpdate:
      maxSurge: 1        # 最多可以多出 1 個 Pod
      maxUnavailable: 0  # 不允許任何 Pod 不可用
      
  template:
    spec:
      containers:
      - name: order-service
        image: order-service:v2    # 改成新版本
```

**參數解釋：**

```
maxSurge: 1
→ 更新時最多可以多出 1 個 Pod
→ 如果原本 4 個，更新時最多 5 個同時存在

maxUnavailable: 0
→ 更新時不允許任何 Pod 不可用
→ 確保服務能力不會下降

這兩個參數確保：
1. 總是有足夠的 Pod 服務（maxUnavailable: 0）
2. 不會佔用太多資源（maxSurge: 1）
```

---

## 🎮 實際操作：執行滾動更新

```bash
# 方法 1：直接改 image
kubectl set image deployment/order-service \
  order-service=order-service:v2 \
  -n microservices

# 方法 2：修改 yaml 後 apply
kubectl apply -f k8s/deployments/order-service.yaml

# 觀察更新過程
kubectl rollout status deployment/order-service -n microservices

# 輸出：
# Waiting for deployment "order-service" rollout to finish: 1 out of 4 new replicas have been updated...
# Waiting for deployment "order-service" rollout to finish: 2 out of 4 new replicas have been updated...
# Waiting for deployment "order-service" rollout to finish: 3 out of 4 new replicas have been updated...
# Waiting for deployment "order-service" rollout to finish: 4 out of 4 new replicas have been updated...
# deployment "order-service" successfully rolled out
```

---

## ⏪ 回滾：發現問題怎麼辦？

新版本有問題？一個指令回到舊版本：

```bash
# 回滾到上一個版本
kubectl rollout undo deployment/order-service -n microservices

# 查看歷史版本
kubectl rollout history deployment/order-service -n microservices

# 輸出：
# REVISION  CHANGE-CAUSE
# 1         Initial deployment
# 2         Update to v2
# 3         Rollback to v1

# 回滾到指定版本
kubectl rollout undo deployment/order-service --to-revision=1 -n microservices
```

**回滾的過程也是滾動的！**

```
發現 v2 有 Bug，執行回滾：

Step 1: 當前都是 v2
┌───────┐ ┌───────┐ ┌───────┐ ┌───────┐
│v2 Pod │ │v2 Pod │ │v2 Pod │ │v2 Pod │
└───────┘ └───────┘ └───────┘ └───────┘

Step 2-4: 滾動替換回 v1
...（和更新過程一樣，只是方向相反）

Step 5: 完成回滾
┌───────┐ ┌───────┐ ┌───────┐ ┌───────┐
│v1 Pod │ │v1 Pod │ │v1 Pod │ │v1 Pod │
└───────┘ └───────┘ └───────┘ └───────┘

整個過程只需要幾分鐘！
```

---

## 🎯 更多發布策略

除了滾動更新，還有其他策略：

### 1. 藍綠部署（Blue-Green Deployment）

```
┌─────────────────────────────────────────────────────────────────┐
│                    藍綠部署                                      │
├─────────────────────────────────────────────────────────────────┤
│                                                                  │
│   流量                                                          │
│     │                                                           │
│     ▼                                                           │
│   ┌─────────────┐                                              │
│   │   Service   │ ← 切換指向的 Deployment                       │
│   └──────┬──────┘                                              │
│          │                                                      │
│    ┌─────┴─────┐                                               │
│    │           │                                               │
│    ▼           ▼                                               │
│  Blue        Green                                             │
│  (v1)        (v2)                                              │
│  ┌───┐┌───┐  ┌───┐┌───┐                                       │
│  │Pod││Pod│  │Pod││Pod│                                       │
│  └───┘└───┘  └───┘└───┘                                       │
│  目前服務    等待切換                                           │
│                                                                  │
│  優點：切換瞬間完成、回滾也是瞬間                              │
│  缺點：需要雙倍資源                                            │
│                                                                  │
└─────────────────────────────────────────────────────────────────┘
```

### 2. 金絲雀部署（Canary Deployment）

```
┌─────────────────────────────────────────────────────────────────┐
│                    金絲雀部署                                    │
├─────────────────────────────────────────────────────────────────┤
│                                                                  │
│   流量 100%                                                     │
│     │                                                           │
│     ├──────── 90% ──────────────▶ v1 (穩定版)                  │
│     │                             ┌───┐┌───┐┌───┐┌───┐         │
│     │                             │Pod││Pod││Pod││Pod│         │
│     │                             └───┘└───┘└───┘└───┘         │
│     │                                                           │
│     └──────── 10% ──────────────▶ v2 (新版本)                  │
│                                   ┌───┐                         │
│                                   │Pod│ ← 金絲雀               │
│                                   └───┘                         │
│                                                                  │
│   先讓 10% 的流量測試新版本                                     │
│   沒問題再逐漸增加比例：10% → 30% → 50% → 100%                 │
│                                                                  │
│   優點：風險最小、可以逐步驗證                                  │
│   缺點：需要更複雜的流量控制                                    │
│                                                                  │
└─────────────────────────────────────────────────────────────────┘
```

**為什麼叫金絲雀？**

```
以前礦工下礦坑會帶一隻金絲雀。
金絲雀對毒氣很敏感，如果金絲雀死了，表示有危險，礦工就趕快逃。

金絲雀部署的意思：
先放一小部分流量去測試新版本（金絲雀）
如果這小部分出問題，立刻停止，大部分使用者不受影響
```

---

## 🩺 健康檢查與更新

健康檢查在更新時非常重要：

```yaml
spec:
  containers:
  - name: order-service
    
    # 就緒探針：確保新 Pod 真的準備好了
    readinessProbe:
      httpGet:
        path: /ready
        port: 8003
      initialDelaySeconds: 10
      periodSeconds: 5
      successThreshold: 1
      failureThreshold: 3
```

**更新過程中的健康檢查：**

```
┌─────────────────────────────────────────────────────────────────┐
│              健康檢查與滾動更新                                  │
├─────────────────────────────────────────────────────────────────┤
│                                                                  │
│   新 Pod 啟動                                                   │
│       │                                                         │
│       ▼                                                         │
│   Container 啟動中...                                           │
│       │                                                         │
│       ▼                                                         │
│   等待 initialDelaySeconds (10秒)                               │
│       │                                                         │
│       ▼                                                         │
│   開始 Readiness 檢查                                           │
│       │                                                         │
│       ├─── 失敗 → 繼續等待，不接收流量                         │
│       │                                                         │
│       └─── 成功 → Pod 標記為 Ready ✓                           │
│                     │                                           │
│                     ▼                                           │
│              開始接收流量！                                     │
│                     │                                           │
│                     ▼                                           │
│              此時才會關閉一個舊 Pod                             │
│                                                                  │
│   這確保新 Pod 真的能工作，才會關閉舊的                        │
│                                                                  │
└─────────────────────────────────────────────────────────────────┘
```

---

## 🛡️ PodDisruptionBudget（PDB）

PDB 確保更新時不會關掉太多 Pod：

```yaml
apiVersion: policy/v1
kind: PodDisruptionBudget
metadata:
  name: order-service-pdb
  namespace: microservices
spec:
  # 至少要有多少 Pod 可用
  minAvailable: 2
  
  # 或者：最多可以有多少 Pod 不可用
  # maxUnavailable: 1
  
  selector:
    matchLabels:
      app: order-service
```

**PDB 的作用：**

```
情境：你有 4 個 order-service Pod
     設定 minAvailable: 2

滾動更新時：
Kubernetes：「我要關掉一個舊 Pod」
PDB：「目前有 4 個，關 1 個還有 3 個，可以！」

Kubernetes：「再關一個？」
PDB：「目前有 3 個，關 1 個還有 2 個，可以！」

Kubernetes：「再關一個？」
PDB：「不行！目前只有 2 個，再關就低於 minAvailable 了！」
Kubernetes：「好，等新 Pod 就緒再說」
```

這確保了即使在更新過程中，也有足夠的 Pod 服務！

---

## 🎮 實際練習腳本

```bash
# scripts/practice-rollout.sh

# 1. 查看當前版本
kubectl get pods -n microservices -o wide

# 2. 執行更新
kubectl set image deployment/order-service \
  order-service=order-service:v2 \
  -n microservices

# 3. 觀察更新過程
kubectl rollout status deployment/order-service -n microservices

# 4. 檢查新版本
kubectl get pods -n microservices

# 5. 模擬發現問題，執行回滾
kubectl rollout undo deployment/order-service -n microservices

# 6. 確認回滾完成
kubectl rollout status deployment/order-service -n microservices
```

---

## 📊 今年更新的過程（使用滾動更新）

```
14:00 - 準備更新到 v2.0
        小明：kubectl apply -f deployment.yaml
        
14:00 - 滾動更新開始
        新 v2 Pod 啟動中...
        使用者：毫無感覺
        
14:02 - 第一個 v2 Pod 就緒
        開始接收流量
        Readiness 檢查通過！
        
14:03 - 繼續替換舊 Pod
        使用者：還是毫無感覺
        
14:05 - 更新完成！
        所有 Pod 都是 v2
        零停機時間！
        
14:06 - 發現新版本有 Bug
        小明：kubectl rollout undo deployment/order-service
        
14:08 - 回滾完成！
        所有 Pod 回到 v1
        整個過程只花 2 分鐘
        
老闆：「這次更新很順利嘛！」
小明：「Kubernetes 的功勞！」
```

---

## 🎯 本章重點回顧

| 概念 | 說明 |
|------|------|
| **滾動更新** | 一個一個替換 Pod，保證服務不中斷 |
| **maxSurge** | 更新時最多可以多幾個 Pod |
| **maxUnavailable** | 更新時最多可以少幾個 Pod |
| **Rollback** | 回滾到之前的版本 |
| **藍綠部署** | 兩個環境，瞬間切換 |
| **金絲雀部署** | 小比例流量測試新版本 |
| **PDB** | 確保最少可用 Pod 數量 |

**關鍵命令：**

```bash
# 執行更新
kubectl apply -f deployment.yaml

# 觀察更新狀態
kubectl rollout status deployment/order-service

# 回滾
kubectl rollout undo deployment/order-service

# 查看歷史
kubectl rollout history deployment/order-service
```

---

## 📚 下一章預告

現在我們有了：
- ✅ 監控告警
- ✅ 自動擴展
- ✅ 滾動更新

但還有一個問題：**誰來執行這些更新？**

每次都要工程師手動操作嗎？

下一章，我們來看 **GitOps 和 ArgoCD**：讓 Git 成為唯一的真理來源！

---

← [上一章：自動擴展 HPA](./04-hpa-autoscaling.md) | [下一章：GitOps 與 ArgoCD](./06-gitops-argocd.md) →

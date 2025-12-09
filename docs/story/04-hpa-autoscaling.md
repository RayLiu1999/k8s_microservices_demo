# 📈 第四章：自動擴展 - HPA

> 雙 11 要來了！小明很緊張。
> 去年雙 11，網站因為流量太大而當機。
> 今年，他決定讓 Kubernetes 自動幫他擴展！

---

## 💥 去年雙 11 的悲劇

去年雙 11 凌晨：

```
00:00 - 活動開始！

00:01 - 流量開始上升
        order-service CPU: 50%
        一切正常 ✓

00:05 - 流量持續上升  
        order-service CPU: 80%
        回應變慢...

00:10 - 流量爆發！
        order-service CPU: 100%
        開始丟失請求...
        
00:15 - 完全崩潰
        order-service: OOMKilled（記憶體不足被砍）
        訂單系統：無法連線
        
00:20 - 客服電話被打爆
        「為什麼我的訂單送不出去！」
        「網站又掛了！」

00:30 - 小明被叫醒
        手動啟動更多 order-service...
        但已經太晚了，使用者都走了
```

**問題：為什麼不能自動擴展？**

---

## 💡 HPA：Horizontal Pod Autoscaler

HPA 就是「水平自動擴展器」：

```
┌─────────────────────────────────────────────────────────────────┐
│                     HPA 運作原理                                 │
├─────────────────────────────────────────────────────────────────┤
│                                                                  │
│                        ┌────────────┐                           │
│                        │    HPA     │                           │
│                        │  (監工)    │                           │
│                        └─────┬──────┘                           │
│                              │                                   │
│                              │ 每 15 秒檢查一次                  │
│                              │                                   │
│                              ▼                                   │
│                     「現在 CPU 使用率多少？」                    │
│                              │                                   │
│                              ▼                                   │
│              ┌───────────────┴───────────────┐                  │
│              │                               │                  │
│              ▼                               ▼                  │
│      CPU < 50%                        CPU > 70%                 │
│      「太閒了，減少 Pod」            「太忙了，增加 Pod」        │
│              │                               │                  │
│              ▼                               ▼                  │
│      ┌─────┐ ┌─────┐               ┌─────┐ ┌─────┐ ┌─────┐    │
│      │ Pod │ │ Pod │               │ Pod │ │ Pod │ │ Pod │    │
│      └─────┘ └─────┘               └─────┘ └─────┘ └─────┘    │
│         2 個                           變成 3 個               │
│                                                                  │
└─────────────────────────────────────────────────────────────────┘
```

**就像餐廳的服務生調度：**

```
平日中午：2 個服務生就夠了
週末晚餐：自動增加到 5 個服務生
半夜打烊：減少到 1 個服務生

HPA 自動幫你管理「員工」數量！
```

---

## 📝 HPA 設定

打開 `k8s/hpa/autoscaling.yaml`：

```yaml
apiVersion: autoscaling/v2
kind: HorizontalPodAutoscaler
metadata:
  name: order-service-hpa
  namespace: microservices
spec:
  # 要監控哪個服務
  scaleTargetRef:
    apiVersion: apps/v1
    kind: Deployment
    name: order-service
    
  # 數量範圍
  minReplicas: 2        # 最少 2 個（確保高可用）
  maxReplicas: 10       # 最多 10 個（避免無限擴展）
  
  # 擴展條件
  metrics:
  - type: Resource
    resource:
      name: cpu
      target:
        type: Utilization
        averageUtilization: 70    # CPU 超過 70% 就擴展
        
  - type: Resource
    resource:
      name: memory
      target:
        type: Utilization
        averageUtilization: 80    # 記憶體超過 80% 就擴展
```

**這段設定的意思是：**

```
「Kubernetes 先生，請幫我監控 order-service：

  1. 最少保持 2 個 Pod（不能再少了）
  2. 最多可以開到 10 個 Pod（別太誇張）
  
  3. 當 CPU 平均使用率超過 70%
     → 自動增加 Pod
     
  4. 當 CPU 平均使用率低於 70%
     → 可以減少 Pod
     
  5. 記憶體同理

  謝謝！」
```

---

## 🎬 今年雙 11（有了 HPA）

```
00:00 - 活動開始！

00:01 - 流量開始上升
        order-service CPU: 50%
        Pod 數量: 2
        HPA: 「還好，繼續觀察」

00:05 - 流量持續上升  
        order-service CPU: 75%
        HPA: 「超過 70% 了！擴展到 3 個」
        Pod 數量: 2 → 3
        
00:08 - 流量更大了
        order-service CPU: 80%
        HPA: 「還是不夠，擴展到 4 個」
        Pod 數量: 3 → 4

00:10 - 流量爆發！
        order-service CPU: 85%
        HPA: 「繼續擴展到 6 個」
        Pod 數量: 4 → 6
        
00:15 - 流量持續高峰
        order-service CPU: 65%（因為 Pod 變多了）
        Pod 數量: 6
        HPA: 「穩定了，保持 6 個」

00:30 - 流量開始下降
        order-service CPU: 40%
        HPA: 「流量變小，縮減到 4 個」
        Pod 數量: 6 → 4

01:00 - 流量恢復正常
        order-service CPU: 30%
        HPA: 「縮減到最小值 2 個」
        Pod 數量: 4 → 2
```

**小明這次雙 11 睡得很安穩！**

---

## 📊 視覺化 HPA 運作

```
流量
 │
 │                     ╭────────────╮
 │                    ╱              ╲
 │                   ╱                ╲
 │                  ╱                  ╲
 │    ╭────────────╯                    ╲
 │   ╱                                   ╲
 │  ╱                                     ╲
 └─────────────────────────────────────────────▶ 時間
   00:00        00:15        00:30        01:00

Pod 數量
 │
 │     6 ─────────────────────╮
 │     5                      │
 │     4 ────╮               ╰──╮
 │     3 ─╮ │                   ╰──╮
 │     2 ─╯ ╰─────────────────────╰────
 │
 └─────────────────────────────────────────────▶ 時間
   00:00        00:15        00:30        01:00

   流量上升時自動擴展，流量下降時自動縮減
```

---

## ⚙️ 擴展行為控制

你還可以控制擴展的「速度」：

```yaml
spec:
  behavior:
    # 擴展時的行為
    scaleUp:
      stabilizationWindowSeconds: 60   # 等待 60 秒確認需要擴展
      policies:
      - type: Percent
        value: 100                     # 每次最多擴展 100%
        periodSeconds: 60
      - type: Pods
        value: 4                       # 或每次最多加 4 個
        periodSeconds: 60
      selectPolicy: Max                # 選擇擴展較多的策略
        
    # 縮減時的行為  
    scaleDown:
      stabilizationWindowSeconds: 300  # 等待 5 分鐘確認可以縮減
      policies:
      - type: Percent
        value: 50                      # 每次最多縮減 50%
        periodSeconds: 60
```

**為什麼擴展要快、縮減要慢？**

```
擴展：流量來了！趕快加人手，不然客戶等太久會走
     → 快速反應

縮減：流量好像變小了...但會不會只是暫時的？
     → 謹慎縮減，避免流量回升時措手不及
```

---

## 🧪 實際測試 HPA

用這個腳本測試 HPA：

```bash
# scripts/practice-hpa.sh

# 1. 先看現在的狀態
kubectl get hpa -n microservices

NAME                  REFERENCE                  TARGETS   MINPODS   MAXPODS   REPLICAS
order-service-hpa     Deployment/order-service   25%/70%   2         10        2

# 2. 產生壓力（用另一個終端機）
kubectl run load-test --rm -i --tty --image=busybox -- /bin/sh -c "
  while true; do 
    wget -q -O- http://order-service.microservices:8003/orders
    sleep 0.01
  done
"

# 3. 觀察 HPA 自動擴展
watch kubectl get hpa,pods -n microservices

# 你會看到 Pod 數量慢慢增加！
```

---

## 📏 Metrics Server：HPA 的眼睛

HPA 需要知道 CPU 和記憶體使用率，這個資訊來自 Metrics Server：

```
┌─────────────────────────────────────────────────────────────────┐
│                    Metrics Server 架構                          │
├─────────────────────────────────────────────────────────────────┤
│                                                                  │
│   ┌─────────┐         ┌─────────────────┐                       │
│   │   HPA   │ ──────▶ │  Metrics Server │ ← 提供即時資源數據   │
│   └─────────┘ 查詢    └────────┬────────┘                       │
│                                │                                 │
│                                │ 每 15 秒收集                   │
│                                │                                 │
│         ┌──────────────────────┼──────────────────────┐         │
│         │                      │                      │         │
│         ▼                      ▼                      ▼         │
│   ┌───────────┐         ┌───────────┐         ┌───────────┐    │
│   │   Node 1  │         │   Node 2  │         │   Node 3  │    │
│   │  kubelet  │         │  kubelet  │         │  kubelet  │    │
│   │  cAdvisor │         │  cAdvisor │         │  cAdvisor │    │
│   └───────────┘         └───────────┘         └───────────┘    │
│                                                                  │
│   每個 Node 上的 kubelet 都有 cAdvisor 收集容器資源使用資訊    │
│                                                                  │
└─────────────────────────────────────────────────────────────────┘
```

確認 Metrics Server 有在運作：

```bash
kubectl top pods -n microservices

NAME                               CPU(cores)   MEMORY(bytes)
order-service-xxx-abc              15m          64Mi
order-service-xxx-def              12m          58Mi
product-service-xxx-ghi            8m           45Mi
user-service-xxx-jkl               10m          52Mi
```

---

## 🎯 HPA 最佳實踐

```
┌─────────────────────────────────────────────────────────────────┐
│                    HPA 設定建議                                  │
├─────────────────────────────────────────────────────────────────┤
│                                                                  │
│  1️⃣  設定合理的 requests/limits                                │
│     HPA 是根據 requests 來計算使用率的                         │
│     沒有設 requests → HPA 無法正常工作                         │
│                                                                  │
│     containers:                                                 │
│     - name: order-service                                       │
│       resources:                                                │
│         requests:                                               │
│           cpu: 100m      # 最少需要 0.1 CPU                    │
│           memory: 128Mi  # 最少需要 128MB 記憶體               │
│         limits:                                                 │
│           cpu: 500m      # 最多用 0.5 CPU                      │
│           memory: 512Mi  # 最多用 512MB 記憶體                 │
│                                                                  │
│  2️⃣  設定合理的擴展範圍                                        │
│     minReplicas: 至少 2（高可用）                               │
│     maxReplicas: 根據預算和資源設定上限                        │
│                                                                  │
│  3️⃣  擴展閾值不要太敏感                                        │
│     太低（如 30%）→ 會頻繁擴縮                                 │
│     太高（如 90%）→ 來不及擴展                                 │
│     建議：60-80%                                                │
│                                                                  │
│  4️⃣  搭配 PodDisruptionBudget                                  │
│     確保縮減時不會影響服務（下一章會講）                       │
│                                                                  │
└─────────────────────────────────────────────────────────────────┘
```

---

## 🔄 VPA vs HPA

除了 HPA（水平擴展），還有 VPA（垂直擴展）：

```
┌─────────────────────────────────────────────────────────────────┐
│               HPA vs VPA                                         │
├─────────────────────────────────────────────────────────────────┤
│                                                                  │
│   HPA（水平擴展）                VPA（垂直擴展）                │
│   ─────────────                  ─────────────                   │
│                                                                  │
│   增加更多 Pod                   增加單個 Pod 的資源            │
│                                                                  │
│   ┌───┐ ┌───┐ ┌───┐            ┌──────────┐                    │
│   │Pod│ │Pod│ │Pod│            │   Pod    │                    │
│   └───┘ └───┘ └───┘            │ (更大)   │                    │
│      3 個小 Pod                 └──────────┘                    │
│                                    1 個大 Pod                    │
│                                                                  │
│   優點：                         優點：                         │
│   • 高可用（多個實例）          • 簡單（不需要改架構）          │
│   • 無縫擴展                     • 適合無法水平擴展的應用       │
│                                                                  │
│   缺點：                         缺點：                         │
│   • 需要應用程式支援            • 需要重啟 Pod                  │
│   • 狀態管理複雜                 • 有資源上限                   │
│                                                                  │
│   適用：無狀態服務               適用：資料庫、單體應用         │
│   （我們的微服務）               （不建議用於微服務）           │
│                                                                  │
└─────────────────────────────────────────────────────────────────┘
```

---

## 🎯 本章重點回顧

| 概念 | 說明 |
|------|------|
| **HPA** | Horizontal Pod Autoscaler，水平自動擴展 |
| **Metrics Server** | 提供 CPU/記憶體即時數據給 HPA |
| **minReplicas** | 最少 Pod 數量，確保高可用 |
| **maxReplicas** | 最多 Pod 數量，控制成本 |
| **targetUtilization** | 目標使用率，超過就擴展 |

**HPA 的價值：**

```
沒有 HPA：流量暴增 → 手動擴展 → 來不及 → 服務掛掉 → 損失客戶
有了 HPA：流量暴增 → 自動擴展 → 系統穩定 → 客戶開心 → 你也開心
```

---

## 📚 下一章預告

HPA 解決了「自動擴展」的問題。

但還有一個問題：**更新版本時，怎麼確保服務不中斷？**

下一章，我們來看「滾動更新」和「藍綠部署」！

---

← [上一章：監控與可觀測性](./03-production-monitoring.md) | [下一章：滾動更新與發布策略](./05-rolling-update.md) →

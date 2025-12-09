# 09 - 監控告警 Prometheus/Grafana

## 📚 本章學習目標

完成本章後，你將能夠：
- 理解 Prometheus 的架構和工作原理
- 使用 PromQL 查詢指標
- 在 Grafana 中建立 Dashboard
- 配置告警規則

---

## 💡 為什麼需要監控？

```
沒有監控的情況：

用戶：「網站好慢！」
你：「讓我看看...」（打開各種日誌）
10 分鐘後...
你：「找到了，是 CPU 滿載」
用戶：「已經影響業務 10 分鐘了！」

有監控的情況：

告警：「CPU > 80% 超過 5 分鐘」
你：「收到，查看 Dashboard」
30 秒後...
你：「已擴容，問題解決」
用戶：（完全沒感覺到問題）
```

### 🎯 監控的四個層面

```
┌─────────────────────────────────────────────────────────────┐
│                    可觀測性三支柱                            │
├─────────────────────────────────────────────────────────────┤
│                                                              │
│    Metrics（指標）      Logs（日誌）      Traces（追蹤）      │
│    ────────────────    ────────────     ────────────        │
│    Prometheus          Loki/ELK         Jaeger              │
│    Grafana             Kibana           Zipkin              │
│                                                              │
│    「發生了什麼」       「為什麼發生」    「在哪裡發生」       │
│    CPU 80%             錯誤訊息          請求路徑            │
│    QPS 1000            Stack trace       服務調用鏈          │
│                                                              │
└─────────────────────────────────────────────────────────────┘
```

---

## 📐 Prometheus 架構

```
┌─────────────────────────────────────────────────────────────────┐
│                     Prometheus 生態系統                          │
├─────────────────────────────────────────────────────────────────┤
│                                                                  │
│   ┌───────────────────┐                                         │
│   │  Prometheus       │◀─────── Pull Metrics ──────┐            │
│   │  Server           │                             │            │
│   │                   │         ┌───────────────────┼──────────┐│
│   │  ┌─────────────┐  │         │                   │          ││
│   │  │ TSDB        │  │    ┌────┴────┐  ┌────┴────┐ │          ││
│   │  │ (時序資料庫) │  │    │ Node    │  │ App     │ │  ┌─────┐││
│   │  └─────────────┘  │    │ Exporter│  │ /metrics│ │  │ Pod │││
│   │                   │    └─────────┘  └─────────┘ │  └─────┘││
│   │  ┌─────────────┐  │                             │          ││
│   │  │ Alert Rules │  │    Kubernetes Cluster       │          ││
│   │  └──────┬──────┘  │         └───────────────────┴──────────┘│
│   └─────────┼─────────┘                                         │
│             │                                                    │
│             ▼                                                    │
│   ┌─────────────────┐    ┌─────────────────┐                    │
│   │  AlertManager   │───▶│ Slack/PagerDuty │                    │
│   └─────────────────┘    └─────────────────┘                    │
│                                                                  │
│             ▲                                                    │
│             │ Query                                              │
│   ┌─────────┴─────────┐                                         │
│   │     Grafana       │                                         │
│   │   (視覺化)         │                                         │
│   └───────────────────┘                                         │
│                                                                  │
└─────────────────────────────────────────────────────────────────┘
```

### 💡 關鍵概念

| 概念 | 說明 |
|------|------|
| **Pull Model** | Prometheus 主動拉取指標，而不是應用程式推送 |
| **Exporter** | 將應用程式指標轉換為 Prometheus 格式 |
| **TSDB** | 時序資料庫，專門儲存時間序列資料 |
| **PromQL** | Prometheus 查詢語言 |

---

## 🔧 動手練習

### 練習 1：訪問 Prometheus

```bash
# 確認 Prometheus 運行中
kubectl get pods -n monitoring | grep prometheus

# 訪問 UI
open http://prometheus.local
```

### 練習 2：基本 PromQL 查詢

在 Prometheus UI 的 Expression 框中輸入：

```promql
# 1. 查看所有指標
up

# 2. 查看 CPU 使用率
sum(rate(container_cpu_usage_seconds_total{namespace="microservices"}[5m])) by (pod)

# 3. 查看記憶體使用
sum(container_memory_working_set_bytes{namespace="microservices"}) by (pod)

# 4. 查看 Pod 狀態
kube_pod_status_phase{namespace="microservices"}
```

### 練習 3：常用 PromQL 範例

```promql
# === CPU 相關 ===

# 每個 Pod 的 CPU 使用率（百分比）
sum(rate(container_cpu_usage_seconds_total{namespace="microservices"}[5m])) by (pod) * 100

# namespace 總 CPU 使用
sum(rate(container_cpu_usage_seconds_total{namespace="microservices"}[5m]))


# === 記憶體相關 ===

# 每個 Pod 的記憶體使用（MB）
sum(container_memory_working_set_bytes{namespace="microservices"}) by (pod) / 1024 / 1024

# 記憶體使用率
sum(container_memory_working_set_bytes{namespace="microservices"}) by (pod) 
/ 
sum(container_spec_memory_limit_bytes{namespace="microservices"}) by (pod) 
* 100


# === HTTP 請求 ===

# 請求率（QPS）
sum(rate(http_requests_total{namespace="microservices"}[5m])) by (service)

# 錯誤率
sum(rate(http_requests_total{status=~"5.."}[5m])) 
/ 
sum(rate(http_requests_total[5m])) 
* 100

# P99 延遲
histogram_quantile(0.99, sum(rate(http_request_duration_seconds_bucket[5m])) by (le))


# === K8s 狀態 ===

# Pod 重啟次數
sum(kube_pod_container_status_restarts_total{namespace="microservices"}) by (pod)

# 不健康的 Pod
kube_pod_status_phase{phase!="Running", namespace="microservices"}

# Deployment 副本狀態
kube_deployment_status_replicas_available{namespace="microservices"}
```

---

## 📊 Grafana Dashboard

### 練習 4：訪問 Grafana

```bash
# 訪問 Grafana
open http://grafana.local

# 登入資訊
# Username: admin
# Password: admin123
```

### 練習 5：探索預設 Dashboard

1. 左側選單 → Dashboards
2. 找到以下 Dashboard：
   - **Kubernetes / Compute Resources / Cluster**
   - **Kubernetes / Compute Resources / Namespace (Pods)**
   - **Kubernetes / Compute Resources / Node (Pods)**

### 練習 6：建立自訂 Dashboard

1. 左側選單 → Dashboards → New → New Dashboard
2. Add visualization
3. 選擇 Prometheus 資料源
4. 輸入查詢

#### 範例 Panel：Pod CPU 使用率

```promql
# Query
sum(rate(container_cpu_usage_seconds_total{namespace="microservices", container!=""}[5m])) by (pod) * 100

# Legend
{{pod}}
```

#### 範例 Panel：記憶體使用

```promql
# Query
sum(container_memory_working_set_bytes{namespace="microservices", container!=""}) by (pod) / 1024 / 1024

# Legend
{{pod}}

# Unit: MB
```

---

## 🔔 告警配置

### AlertManager 架構

```
Prometheus                    AlertManager                    通知渠道
    │                              │                              │
    │   alert rules 觸發            │                              │
    ├──────────────────────────────▶│                              │
    │                              │   分組 / 抑制 / 靜默           │
    │                              │                              │
    │                              ├──────────────────────────────▶│ Slack
    │                              ├──────────────────────────────▶│ Email
    │                              └──────────────────────────────▶│ PagerDuty
```

### 練習 7：查看告警規則

```bash
# 訪問 AlertManager
open http://alertmanager.local

# 查看 Prometheus 中的告警規則
open http://prometheus.local/alerts
```

### 告警規則範例

```yaml
# 在 Prometheus 配置中
groups:
  - name: microservices
    rules:
      # 告警 1：Pod 頻繁重啟
      - alert: PodRestartingTooMuch
        expr: increase(kube_pod_container_status_restarts_total{namespace="microservices"}[1h]) > 3
        for: 5m
        labels:
          severity: warning
        annotations:
          summary: "Pod {{ $labels.pod }} 頻繁重啟"
          description: "過去 1 小時重啟超過 3 次"
      
      # 告警 2：CPU 使用過高
      - alert: HighCPUUsage
        expr: |
          sum(rate(container_cpu_usage_seconds_total{namespace="microservices"}[5m])) by (pod) 
          / 
          sum(container_spec_cpu_quota{namespace="microservices"}/container_spec_cpu_period{namespace="microservices"}) by (pod) 
          > 0.8
        for: 10m
        labels:
          severity: warning
        annotations:
          summary: "Pod {{ $labels.pod }} CPU 使用率過高"
          description: "CPU 使用率超過 80% 持續 10 分鐘"
      
      # 告警 3：服務不可用
      - alert: ServiceDown
        expr: up{job=~".*-service"} == 0
        for: 1m
        labels:
          severity: critical
        annotations:
          summary: "服務 {{ $labels.job }} 不可用"
          description: "服務已停止回應"
```

---

## 📌 ServiceMonitor - 自動發現監控目標

### 什麼是 ServiceMonitor？

```yaml
# k8s/monitoring/servicemonitor.yaml
apiVersion: monitoring.coreos.com/v1
kind: ServiceMonitor
metadata:
  name: user-service-monitor
  namespace: monitoring
spec:
  # 選擇要監控的 Service
  selector:
    matchLabels:
      app: user-service
  
  # 指定要監控的 namespace
  namespaceSelector:
    matchNames:
      - microservices
  
  # 監控端點配置
  endpoints:
    - port: http
      path: /metrics
      interval: 30s
```

### 💡 工作原理

```
1. ServiceMonitor 定義「監控規則」
2. Prometheus Operator 讀取 ServiceMonitor
3. 自動更新 Prometheus 的 scrape 配置
4. Prometheus 開始抓取指標

不需要手動修改 Prometheus 配置！
```

---

## 🎯 生產環境必備 Dashboard

### 1. 服務概覽 Dashboard

包含：
- 請求率（QPS）
- 錯誤率
- P99/P95/P50 延遲
- 服務可用性

### 2. 資源使用 Dashboard

包含：
- CPU 使用率
- 記憶體使用率
- 網路 I/O
- 磁碟 I/O

### 3. K8s 叢集 Dashboard

包含：
- Node 狀態
- Pod 狀態
- Deployment 狀態
- PVC 使用率

---

## 🔍 實用技巧

### 1. 在 Grafana 中使用變數

```
# 建立變數讓 Dashboard 更靈活

1. Dashboard Settings → Variables
2. Add variable:
   Name: namespace
   Type: Query
   Query: label_values(kube_pod_info, namespace)

3. 在 Panel 中使用:
   container_cpu_usage_seconds_total{namespace="$namespace"}
```

### 2. 使用 Recording Rules 優化查詢

```yaml
# 預計算常用查詢，提升效能
groups:
  - name: recording_rules
    rules:
      - record: namespace:container_cpu_usage:sum_rate5m
        expr: sum(rate(container_cpu_usage_seconds_total[5m])) by (namespace)
```

---

## ⚠️ 常見問題

### 問題 1：Prometheus 沒有收集到指標

```bash
# 檢查 targets
open http://prometheus.local/targets

# 常見原因：
# 1. Pod 沒有暴露 /metrics 端點
# 2. ServiceMonitor 配置錯誤
# 3. namespace 不匹配
```

### 問題 2：Grafana 無法連接 Prometheus

```bash
# 檢查資料源配置
# URL 應該是: http://prometheus-kube-prometheus-prometheus.monitoring:9090
```

---

## ✅ 本章檢查清單

- [ ] 能訪問 Prometheus 和 Grafana
- [ ] 能執行基本的 PromQL 查詢
- [ ] 能建立自訂 Dashboard
- [ ] 理解 ServiceMonitor 的作用
- [ ] 知道如何配置告警規則

---

## 📚 延伸閱讀

- 下一章：[10-日誌系統 Loki](./10-logging-loki.md)
- 相關配置：`k8s/monitoring/`
- Prometheus 官方文檔：https://prometheus.io/docs/
- Grafana 官方文檔：https://grafana.com/docs/

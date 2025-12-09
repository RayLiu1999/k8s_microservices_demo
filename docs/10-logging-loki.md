# 10 - 日誌系統 Loki

## 📚 本章學習目標

完成本章後，你將能夠：
- 理解 Loki 的架構和優勢
- 使用 LogQL 查詢日誌
- 在 Grafana 中分析日誌
- 設定日誌告警

---

## 💡 為什麼選擇 Loki？

### Loki vs ELK 比較

```
┌─────────────────────────────────────────────────────────────┐
│                    日誌系統比較                              │
├────────────────────────┬────────────────────────────────────┤
│         ELK            │             Loki                   │
├────────────────────────┼────────────────────────────────────┤
│                        │                                     │
│  Elasticsearch         │  Loki                               │
│  ↓                     │  ↓                                  │
│  全文索引               │  只索引 labels                      │
│  (資源消耗大)           │  (資源消耗小)                       │
│                        │                                     │
│  Logstash/Filebeat     │  Promtail                           │
│  ↓                     │  ↓                                  │
│  複雜的 pipeline       │  簡單的配置                          │
│                        │                                     │
│  Kibana                │  Grafana                            │
│  ↓                     │  ↓                                  │
│  獨立的 UI             │  與 Metrics 整合                     │
│                        │                                     │
├────────────────────────┼────────────────────────────────────┤
│  ✗ 資源消耗高           │  ✓ 資源消耗低                       │
│  ✗ 配置複雜             │  ✓ 配置簡單                         │
│  ✓ 強大的全文搜尋       │  ✗ 有限的全文搜尋                   │
│  ✗ 獨立的 UI           │  ✓ 與 Grafana 整合                  │
│                        │                                     │
│  適合：大型企業         │  適合：中小型、K8s 環境              │
│                        │                                     │
└────────────────────────┴────────────────────────────────────┘
```

### 🎯 Loki 的核心理念

> **"Like Prometheus, but for logs"**
> 
> Loki 只索引 **labels**（如 pod、namespace），不索引日誌內容。
> 查詢時先用 labels 篩選，再對內容進行過濾。

---

## 📐 Loki 架構

```
┌─────────────────────────────────────────────────────────────────┐
│                       Loki 架構                                  │
├─────────────────────────────────────────────────────────────────┤
│                                                                  │
│   Kubernetes Nodes                                               │
│   ┌──────────────────────────────────────────────────────┐      │
│   │                                                       │      │
│   │  ┌─────────┐  ┌─────────┐  ┌─────────┐               │      │
│   │  │  Pod A  │  │  Pod B  │  │  Pod C  │               │      │
│   │  │  stdout │  │  stdout │  │  stdout │               │      │
│   │  └────┬────┘  └────┬────┘  └────┬────┘               │      │
│   │       │            │            │                     │      │
│   │       └────────────┼────────────┘                     │      │
│   │                    │                                  │      │
│   │              ┌─────┴─────┐                            │      │
│   │              │ Promtail  │  ← DaemonSet               │      │
│   │              │ (收集器)   │    每個 Node 一個           │      │
│   │              └─────┬─────┘                            │      │
│   │                    │                                  │      │
│   └────────────────────┼──────────────────────────────────┘      │
│                        │                                         │
│                        │ Push logs                               │
│                        ▼                                         │
│                 ┌─────────────┐                                  │
│                 │    Loki     │                                  │
│                 │   Server    │                                  │
│                 │             │                                  │
│                 │ ┌─────────┐ │                                  │
│                 │ │ Index   │ │  ← 只索引 labels                 │
│                 │ └─────────┘ │                                  │
│                 │ ┌─────────┐ │                                  │
│                 │ │ Chunks  │ │  ← 壓縮的日誌資料                 │
│                 │ └─────────┘ │                                  │
│                 └──────┬──────┘                                  │
│                        │                                         │
│                        │ Query                                   │
│                        ▼                                         │
│                 ┌─────────────┐                                  │
│                 │   Grafana   │                                  │
│                 │             │                                  │
│                 │  Explore    │                                  │
│                 │  Dashboard  │                                  │
│                 └─────────────┘                                  │
│                                                                  │
└─────────────────────────────────────────────────────────────────┘
```

---

## 🔧 動手練習

### 練習 1：訪問 Loki（透過 Grafana）

```bash
# 開啟 Grafana
open http://grafana.local

# 1. 登入（admin / admin123）
# 2. 左側選單 → Explore
# 3. 上方選擇資料源 → Loki
```

### 練習 2：基本 LogQL 查詢

在 Grafana Explore 中輸入：

```logql
# 1. 查看特定 namespace 的所有日誌
{namespace="microservices"}

# 2. 查看特定 Pod 的日誌
{namespace="microservices", pod=~"user-service.*"}

# 3. 查看特定容器的日誌
{namespace="microservices", container="user-service"}
```

---

## 📝 LogQL 語法詳解

### 基本語法

```logql
{label1="value1", label2="value2"} |= "search string"
 ───────────────────────────────   ────────────────────
         Label Selector              Log Pipeline
```

### Label Selectors（標籤選擇器）

```logql
# 精確匹配
{namespace="microservices"}

# 正則匹配
{pod=~"user-service.*"}

# 不等於
{namespace!="kube-system"}

# 正則不匹配
{pod!~".*test.*"}
```

### Log Pipeline（日誌管道）

```logql
# 包含特定字串
{namespace="microservices"} |= "error"

# 不包含
{namespace="microservices"} != "debug"

# 正則匹配
{namespace="microservices"} |~ "error|warning"

# 正則不匹配
{namespace="microservices"} !~ "health.*check"
```

### 進階 Pipeline

```logql
# JSON 解析
{namespace="microservices"} | json

# 提取欄位後過濾
{namespace="microservices"} | json | level="error"

# 提取欄位並顯示
{namespace="microservices"} | json | line_format "{{.level}}: {{.message}}"

# 統計每個 level 的日誌數量
sum by (level) (count_over_time({namespace="microservices"} | json [5m]))
```

---

## 🔍 實用查詢範例

### 練習 3：常用查詢

```logql
# === 錯誤日誌 ===

# 所有錯誤
{namespace="microservices"} |= "error"

# 排除特定錯誤
{namespace="microservices"} |= "error" != "expected error"

# JSON 格式的錯誤日誌
{namespace="microservices"} | json | level="error"


# === 請求日誌 ===

# HTTP 500 錯誤
{namespace="microservices"} |~ "status[=:].*5[0-9]{2}"

# 特定 API 的請求
{namespace="microservices"} |= "/api/users"

# 慢請求（假設日誌中有 duration）
{namespace="microservices"} | json | duration > 1000


# === 時間範圍 ===

# 最近 1 小時
{namespace="microservices"} |= "error"
# 在 Grafana 中選擇時間範圍：Last 1 hour

# 統計每分鐘的錯誤數
sum(count_over_time({namespace="microservices"} |= "error" [1m]))


# === 聚合查詢 ===

# 每個 Pod 的日誌數量
sum by (pod) (count_over_time({namespace="microservices"}[5m]))

# 錯誤率（每分鐘）
sum(rate({namespace="microservices"} |= "error" [1m]))
```

---

## 📊 在 Grafana 中建立日誌 Dashboard

### 練習 4：建立日誌 Panel

1. **建立新 Dashboard**
   - Dashboards → New → New Dashboard
   - Add visualization

2. **選擇 Loki 資料源**

3. **配置 Panel**

```
Panel 1: 日誌流
──────────────────
Type: Logs
Query: {namespace="microservices"}

Panel 2: 錯誤統計
──────────────────
Type: Time series
Query: sum(count_over_time({namespace="microservices"} |= "error" [1m]))

Panel 3: 按 Pod 分組的日誌量
──────────────────
Type: Bar chart
Query: sum by (pod) (count_over_time({namespace="microservices"}[5m]))
```

---

## 🔗 Logs + Metrics 關聯

### 從 Metrics 跳轉到 Logs

```
在 Grafana 中，你可以：

1. 在 Metrics Dashboard 中看到 CPU 飆高
2. 點擊 Pod 名稱
3. 跳轉到該 Pod 的日誌
4. 分析問題原因

這就是為什麼 Loki + Grafana 比 ELK 更適合 K8s 環境！
```

### 配置方式

在 Grafana Dashboard 中：

1. Panel → Edit
2. 右側 → Data links
3. Add link:
   - Title: View Logs
   - URL: `/explore?left={"datasource":"Loki","queries":[{"expr":"{pod=\"${__field.labels.pod}\"}"}]}`

---

## 🔔 日誌告警

### 基於日誌的告警規則

```yaml
# 在 Grafana 中配置告警

# 規則 1：錯誤日誌過多
Alert: HighErrorRate
Condition: sum(count_over_time({namespace="microservices"} |= "error" [5m])) > 10
For: 5m
Message: "過去 5 分鐘錯誤日誌超過 10 條"

# 規則 2：特定錯誤出現
Alert: CriticalError
Condition: count_over_time({namespace="microservices"} |= "CRITICAL" [1m]) > 0
For: 0m
Message: "發現 CRITICAL 級別錯誤"

# 規則 3：服務無日誌輸出（可能掛了）
Alert: NoLogs
Condition: absent_over_time({namespace="microservices", pod=~"user-service.*"}[5m])
For: 5m
Message: "user-service 5 分鐘沒有日誌輸出"
```

---

## 📌 Promtail 配置

### 自動標籤

```yaml
# Promtail 會自動添加 Kubernetes labels

# 自動添加的 labels:
# - namespace
# - pod
# - container
# - node
# - stream (stdout/stderr)
```

### 自訂 Pipeline

```yaml
# k8s/logging/loki-values.yaml 中的 promtail 配置
promtail:
  config:
    snippets:
      pipelineStages:
        # 解析 JSON 日誌
        - json:
            expressions:
              level: level
              message: message
        
        # 添加 level label
        - labels:
            level:
        
        # 解析多行日誌（如 stack trace）
        - multiline:
            firstline: '^\d{4}-\d{2}-\d{2}'
            max_wait_time: 3s
```

---

## 🎯 生產環境最佳實踐

### 1. 日誌格式標準化

```python
# 應用程式使用 JSON 格式輸出日誌
import json
import logging

class JsonFormatter(logging.Formatter):
    def format(self, record):
        return json.dumps({
            "timestamp": self.formatTime(record),
            "level": record.levelname,
            "message": record.getMessage(),
            "service": "user-service",
            "trace_id": getattr(record, 'trace_id', None)
        })
```

### 2. 設定日誌保留期

```yaml
# Loki 配置
loki:
  config:
    limits_config:
      retention_period: 168h  # 7 天
```

### 3. 避免日誌爆炸

```yaml
# 設定速率限制
limits_config:
  ingestion_rate_mb: 10
  ingestion_burst_size_mb: 20
```

---

## ⚠️ 常見問題

### 問題 1：查詢太慢

```logql
# ❌ 不好：掃描所有日誌
{} |= "error"

# ✅ 好：先用 labels 篩選
{namespace="microservices", pod=~"user-service.*"} |= "error"
```

### 問題 2：日誌太多

```bash
# 檢查日誌量
# 在 Grafana 中執行：
sum(count_over_time({}[1h])) by (namespace)

# 找出日誌最多的 Pod
topk(10, sum by (pod) (count_over_time({}[1h])))
```

### 問題 3：看不到日誌

```bash
# 檢查 Promtail 狀態
kubectl get pods -n logging | grep promtail

# 查看 Promtail 日誌
kubectl logs -n logging -l app=promtail

# 檢查 Loki 狀態
kubectl get pods -n logging | grep loki
```

---

## ✅ 本章檢查清單

- [ ] 能訪問 Grafana Explore 查看日誌
- [ ] 能使用基本的 LogQL 查詢
- [ ] 能使用 label selector 篩選日誌
- [ ] 能使用 log pipeline 過濾內容
- [ ] 能建立基於日誌的 Dashboard

---

## 📚 延伸閱讀

- 下一章：[11-GitOps 與 ArgoCD](./11-gitops-argocd.md)
- 相關配置：`k8s/logging/`
- Loki 官方文檔：https://grafana.com/docs/loki/
- LogQL 參考：https://grafana.com/docs/loki/latest/logql/

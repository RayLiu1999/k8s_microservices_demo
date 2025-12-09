# 🚀 OrbStack 生產級 K8s 練習 Roadmap

這份文件提供完整的 OrbStack Kubernetes 生產級環境練習指南，涵蓋業界實際使用的所有核心功能。

## 📋 目錄

1. [環境準備](#1-環境準備)
2. [階段一：基礎部署與服務](#階段一基礎部署與服務)
3. [階段二：監控與可觀測性](#階段二監控與可觀測性)
4. [階段三：GitOps 與 CI/CD](#階段三gitops-與-cicd)
5. [階段四：生產級配置](#階段四生產級配置)
6. [階段五：故障排除與維運](#階段五故障排除與維運)
7. [常用命令速查表](#常用命令速查表)
8. [練習檢查清單](#練習檢查清單)

---

## 1. 環境準備

### 1.1 安裝 OrbStack

```bash
# 從官網下載或使用 Homebrew
brew install --cask orbstack

# 啟動後確認 Kubernetes 已啟用
kubectl cluster-info
kubectl get nodes
```

### 1.2 安裝必要工具

```bash
# Helm - K8s 套件管理器
brew install helm

# k9s - 終端 UI 管理工具
brew install derailed/k9s/k9s

# kubectx/kubens - 快速切換 context/namespace
brew install kubectx
```

### 1.3 一鍵安裝生產級堆疊

```bash
# 設定腳本執行權限
chmod +x scripts/*.sh

# 執行安裝（會安裝 Prometheus、Grafana、Loki、ArgoCD）
./scripts/setup-production-stack.sh
```

### 1.4 設定 /etc/hosts

```bash
# 如果安裝腳本沒有自動設定，手動添加
sudo tee -a /etc/hosts << EOF
127.0.0.1 microservices.local
127.0.0.1 grafana.local
127.0.0.1 prometheus.local
127.0.0.1 alertmanager.local
127.0.0.1 argocd.local
EOF
```

---

## 階段一：基礎部署與服務

### 🎯 學習目標
- 理解 Deployment、Service、ConfigMap
- 掌握 kubectl 基本操作
- 理解 Pod 生命週期

### 練習 1.1：部署微服務

```bash
# 建構 Docker 映像
./scripts/build-images.sh

# 部署到 K8s
./scripts/deploy.sh

# 查看部署狀態
kubectl get all -n microservices
```

### 練習 1.2：探索 Pod

```bash
# 列出所有 Pod
kubectl get pods -n microservices -o wide

# 查看 Pod 詳細資訊
kubectl describe pod <pod-name> -n microservices

# 進入 Pod 內部
kubectl exec -it <pod-name> -n microservices -- /bin/sh

# 查看 Pod 日誌
kubectl logs <pod-name> -n microservices -f

# 查看之前容器的日誌（crash 時有用）
kubectl logs <pod-name> -n microservices --previous
```

### 練習 1.3：Service 與服務發現

```bash
# 查看 Services
kubectl get svc -n microservices

# Port Forward 測試
kubectl port-forward svc/user-service 8001:8001 -n microservices

# 在另一個終端測試
curl http://localhost:8001/health
curl http://localhost:8001/users
```

### 練習 1.4：ConfigMap 操作

```bash
# 查看 ConfigMap
kubectl get configmap -n microservices
kubectl describe configmap microservices-config -n microservices

# 編輯 ConfigMap
kubectl edit configmap microservices-config -n microservices

# 重啟 Pod 來套用新設定
kubectl rollout restart deployment -n microservices
```

---

## 階段二：監控與可觀測性

### 🎯 學習目標
- 使用 Prometheus 收集指標
- 使用 Grafana 視覺化
- 使用 Loki 查看日誌

### 練習 2.1：Grafana 入門

1. 開啟 http://grafana.local
2. 登入 (admin / admin123)
3. 探索預設 Dashboard：
   - Kubernetes / Compute Resources / Cluster
   - Kubernetes / Compute Resources / Namespace (Pods)

### 練習 2.2：Prometheus 查詢

1. 開啟 http://prometheus.local
2. 在查詢框輸入：

```promql
# 查看 Pod CPU 使用率
sum(rate(container_cpu_usage_seconds_total{namespace="microservices"}[5m])) by (pod)

# 查看 Pod 記憶體使用
sum(container_memory_working_set_bytes{namespace="microservices"}) by (pod)

# HTTP 請求率
sum(rate(http_requests_total{namespace="microservices"}[5m])) by (service)

# 錯誤率
sum(rate(http_requests_total{status=~"5.."}[5m])) / sum(rate(http_requests_total[5m]))
```

### 練習 2.3：使用 Loki 查看日誌

1. 在 Grafana 左側選單點 "Explore"
2. 選擇 "Loki" 資料源
3. 查詢範例：

```logql
# 查看特定 namespace 的日誌
{namespace="microservices"}

# 查看特定 Pod 的日誌
{namespace="microservices", pod=~"user-service.*"}

# 搜尋錯誤日誌
{namespace="microservices"} |= "error"

# JSON 解析
{namespace="microservices"} | json | level="error"
```

### 練習 2.4：建立自訂 Dashboard

1. Grafana → Create → Dashboard
2. Add visualization
3. 選擇 Prometheus 資料源
4. 常用指標：
   - `kube_pod_status_phase` - Pod 狀態
   - `kube_deployment_status_replicas_available` - 可用副本數
   - `container_cpu_usage_seconds_total` - CPU 使用

---

## 階段三：GitOps 與 CI/CD

### 🎯 學習目標
- 理解 GitOps 概念
- 使用 ArgoCD 管理部署
- 體驗 Git-driven 部署

### 練習 3.1：ArgoCD 入門

```bash
# 獲取 ArgoCD 密碼
kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath="{.data.password}" | base64 -d

# 開啟 ArgoCD UI
open http://argocd.local
```

### 練習 3.2：使用 ArgoCD CLI

```bash
# 安裝 CLI
brew install argocd

# 登入
argocd login argocd.local --insecure

# 列出應用程式
argocd app list

# 同步應用程式
argocd app sync microservices

# 查看應用程式狀態
argocd app get microservices
```

### 練習 3.3：體驗 GitOps 流程

1. 修改 `k8s/deployments/user-service.yaml` 中的 replicas
2. 提交到 Git
3. 在 ArgoCD UI 觀察同步狀態
4. 點擊 "Sync" 套用變更

---

## 階段四：生產級配置

### 🎯 學習目標
- 配置 HPA 自動擴展
- 設定 PDB 保護服務
- 配置 Resource Quota

### 練習 4.1：HPA 自動擴展

```bash
# 部署 HPA
kubectl apply -f k8s/hpa/autoscaling.yaml

# 查看 HPA 狀態
kubectl get hpa -n microservices

# 使用練習腳本
./scripts/practice-hpa.sh
```

### 練習 4.2：滾動更新與回滾

```bash
# 使用練習腳本
./scripts/practice-rollout.sh

# 或手動操作：

# 觸發滾動更新
kubectl rollout restart deployment/user-service -n microservices

# 查看更新狀態
kubectl rollout status deployment/user-service -n microservices

# 查看歷史
kubectl rollout history deployment/user-service -n microservices

# 回滾
kubectl rollout undo deployment/user-service -n microservices
```

### 練習 4.3：PDB 測試

```bash
# 部署 PDB
kubectl apply -f k8s/pdb/pdb.yaml

# 查看 PDB 狀態
kubectl get pdb -n microservices

# 嘗試 drain node（會被 PDB 阻止）
kubectl drain <node-name> --ignore-daemonsets --delete-emptydir-data
```

### 練習 4.4：Resource Quota

```bash
# 部署 Quota
kubectl apply -f k8s/pdb/resource-quota.yaml

# 查看配額使用情況
kubectl describe quota -n microservices

# 嘗試超過配額（會被拒絕）
kubectl run test --image=nginx --requests='cpu=10' -n microservices
```

---

## 階段五：故障排除與維運

### 🎯 學習目標
- 診斷 Pod 問題
- 處理常見故障
- 學會日常維運操作

### 練習 5.1：常見問題診斷

```bash
# Pod 卡在 Pending
kubectl describe pod <pod-name> -n microservices
# 常見原因：資源不足、PVC 問題、Node 選擇器

# Pod CrashLoopBackOff
kubectl logs <pod-name> -n microservices --previous
# 常見原因：啟動失敗、健康檢查失敗

# Pod ImagePullBackOff
kubectl describe pod <pod-name> -n microservices
# 常見原因：映像不存在、權限問題
```

### 練習 5.2：模擬故障

```bash
# 模擬 Pod 被殺
kubectl delete pod <pod-name> -n microservices

# 觀察 Deployment 自動重建
kubectl get pods -n microservices -w

# 模擬資源耗盡
kubectl set resources deployment/user-service -n microservices --limits=memory=10Mi

# 觀察 OOMKilled
kubectl get events -n microservices --sort-by='.lastTimestamp'
```

### 練習 5.3：使用 k9s

```bash
# 啟動 k9s
k9s

# 常用快捷鍵：
# : 輸入資源類型 (pods, deploy, svc)
# / 搜尋
# l 查看日誌
# s 進入 shell
# d describe
# y yaml
# ctrl+k 刪除
```

---

## 常用命令速查表

### 基本操作

| 命令 | 說明 |
|------|------|
| `kubectl get all -n <ns>` | 查看所有資源 |
| `kubectl describe <type> <name>` | 詳細資訊 |
| `kubectl logs <pod> -f` | 查看日誌 |
| `kubectl exec -it <pod> -- /bin/sh` | 進入容器 |
| `kubectl port-forward svc/<name> <port>` | Port Forward |

### Deployment 操作

| 命令 | 說明 |
|------|------|
| `kubectl rollout restart deploy/<name>` | 重啟 |
| `kubectl rollout status deploy/<name>` | 更新狀態 |
| `kubectl rollout history deploy/<name>` | 歷史版本 |
| `kubectl rollout undo deploy/<name>` | 回滾 |
| `kubectl scale deploy/<name> --replicas=N` | 擴展 |

### 除錯命令

| 命令 | 說明 |
|------|------|
| `kubectl get events --sort-by='.lastTimestamp'` | 事件 |
| `kubectl top pods` | 資源使用 |
| `kubectl describe node` | Node 狀態 |
| `kubectl get pods -o wide` | Pod 位置 |

---

## 練習檢查清單

### ✅ 階段一：基礎

- [ ] 成功部署微服務
- [ ] 能使用 kubectl 查看資源
- [ ] 能進入 Pod 除錯
- [ ] 理解 Service 的作用

### ✅ 階段二：監控

- [ ] 登入 Grafana
- [ ] 執行 Prometheus 查詢
- [ ] 使用 Loki 查看日誌
- [ ] 建立自訂 Dashboard

### ✅ 階段三：GitOps

- [ ] 登入 ArgoCD
- [ ] 理解同步狀態
- [ ] 執行應用程式同步
- [ ] 體驗 Git-driven 部署

### ✅ 階段四：生產級配置

- [ ] HPA 自動擴展測試
- [ ] 執行滾動更新
- [ ] 成功回滾
- [ ] 理解 PDB 的作用

### ✅ 階段五：維運

- [ ] 診斷 Pending Pod
- [ ] 處理 CrashLoopBackOff
- [ ] 使用 k9s 管理
- [ ] 查看 cluster 事件

---

## 🎓 完成後你將掌握

1. **K8s 核心概念**：Pod、Deployment、Service、ConfigMap
2. **監控觀測**：Prometheus、Grafana、Loki
3. **GitOps**：ArgoCD、Git-driven 部署
4. **生產配置**：HPA、PDB、Resource Quota
5. **維運技能**：故障診斷、滾動更新、回滾
6. **工具使用**：kubectl、k9s、Helm

這些技能與真實生產環境 90% 相同，可以直接應用到 AWS EKS、GCP GKE、Azure AKS！

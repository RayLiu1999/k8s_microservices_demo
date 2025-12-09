# 📋 附錄 A1 - 命令速查表

這是日常操作 Kubernetes 時最常用的命令整理。

---

## 🔧 kubectl 基礎命令

### 資源查詢

```bash
# 列出資源
kubectl get pods                         # 所有 Pod
kubectl get pods -n <namespace>          # 指定 namespace
kubectl get pods -o wide                 # 顯示更多欄位
kubectl get pods -o yaml                 # YAML 格式輸出
kubectl get pods --all-namespaces        # 所有 namespace
kubectl get pods -w                      # 即時監控
kubectl get all                          # 所有資源類型

# 詳細資訊
kubectl describe pod <pod-name>
kubectl describe deployment <deploy-name>
kubectl describe node <node-name>

# 資源使用
kubectl top pods
kubectl top nodes
```

### 日誌和除錯

```bash
# 查看日誌
kubectl logs <pod-name>                  # 當前日誌
kubectl logs <pod-name> -f               # 即時日誌
kubectl logs <pod-name> --previous       # 上次容器日誌
kubectl logs <pod-name> -c <container>   # 指定容器
kubectl logs -l app=nginx                # 按 label 過濾

# 進入容器
kubectl exec -it <pod-name> -- /bin/sh
kubectl exec -it <pod-name> -c <container> -- /bin/bash

# Port Forward
kubectl port-forward <pod-name> 8080:80
kubectl port-forward svc/<svc-name> 8080:80
```

### 資源操作

```bash
# 創建資源
kubectl apply -f <file.yaml>
kubectl create -f <file.yaml>

# 刪除資源
kubectl delete pod <pod-name>
kubectl delete -f <file.yaml>
kubectl delete pods --all

# 編輯資源
kubectl edit deployment <deploy-name>

# 擴展
kubectl scale deployment <name> --replicas=3
```

### Deployment 操作

```bash
# 滾動更新
kubectl rollout restart deployment/<name>
kubectl rollout status deployment/<name>
kubectl rollout history deployment/<name>

# 回滾
kubectl rollout undo deployment/<name>
kubectl rollout undo deployment/<name> --to-revision=<n>

# 更新映像
kubectl set image deployment/<name> <container>=<image>
```

---

## 🎛️ Helm 命令

```bash
# 倉庫管理
helm repo add <name> <url>
helm repo update
helm repo list

# 搜尋
helm search repo <keyword>
helm search hub <keyword>

# 安裝
helm install <release> <chart>
helm install <release> <chart> -f values.yaml
helm install <release> <chart> -n <namespace>

# 升級
helm upgrade <release> <chart>
helm upgrade <release> <chart> -f values.yaml

# 刪除
helm uninstall <release>

# 查看
helm list
helm list -n <namespace>
helm status <release>
helm get values <release>
```

---

## 🔄 ArgoCD 命令

```bash
# 登入
argocd login <server>
argocd login <server> --insecure

# 應用程式管理
argocd app list
argocd app get <app-name>
argocd app create <app-name> --repo <url> --path <path> --dest-server <server>

# 同步
argocd app sync <app-name>
argocd app sync <app-name> --prune

# 回滾
argocd app history <app-name>
argocd app rollback <app-name> <revision>

# 刪除
argocd app delete <app-name>
```

---

## 📊 監控相關

### Prometheus 查詢 (PromQL)

```promql
# CPU
sum(rate(container_cpu_usage_seconds_total{namespace="microservices"}[5m])) by (pod)

# Memory
sum(container_memory_working_set_bytes{namespace="microservices"}) by (pod)

# HTTP 請求率
sum(rate(http_requests_total[5m])) by (service)

# 錯誤率
sum(rate(http_requests_total{status=~"5.."}[5m])) / sum(rate(http_requests_total[5m]))

# Pod 狀態
kube_pod_status_phase{namespace="microservices"}

# 重啟次數
sum(kube_pod_container_status_restarts_total{namespace="microservices"}) by (pod)
```

### Loki 查詢 (LogQL)

```logql
# 基本查詢
{namespace="microservices"}
{namespace="microservices", pod=~"user-service.*"}

# 包含/不包含
{namespace="microservices"} |= "error"
{namespace="microservices"} != "debug"

# JSON 解析
{namespace="microservices"} | json
{namespace="microservices"} | json | level="error"

# 統計
sum(count_over_time({namespace="microservices"} |= "error" [5m]))
```

---

## 🖥️ k9s 快捷鍵

```
導航：
:        切換資源類型
/        搜尋/過濾
Enter    進入/查看
Esc      返回
?        幫助
ctrl+a   所有 namespace

Pod 操作：
l        查看日誌
s        進入 shell
d        describe
y        查看 YAML
e        編輯
ctrl+k   刪除

其他：
ctrl+d   刪除
ctrl+z   toggle 面板
```

---

## 🔍 快速診斷

```bash
# 非 Running 的 Pod
kubectl get pods -A --field-selector=status.phase!=Running

# 最近事件
kubectl get events --sort-by='.lastTimestamp' -A | tail -20

# Warning 事件
kubectl get events -A --field-selector type=Warning

# 節點問題
kubectl get nodes -o wide
kubectl describe nodes | grep -A 5 Conditions

# Endpoints 檢查
kubectl get endpoints -A

# 資源使用
kubectl top pods -A --sort-by=memory
kubectl top pods -A --sort-by=cpu
```

---

## 📁 常用 YAML 模板

### Deployment

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: my-app
spec:
  replicas: 2
  selector:
    matchLabels:
      app: my-app
  template:
    metadata:
      labels:
        app: my-app
    spec:
      containers:
        - name: my-app
          image: my-app:latest
          ports:
            - containerPort: 8080
          resources:
            requests:
              cpu: 100m
              memory: 128Mi
            limits:
              cpu: 500m
              memory: 512Mi
```

### Service

```yaml
apiVersion: v1
kind: Service
metadata:
  name: my-app
spec:
  selector:
    app: my-app
  ports:
    - port: 80
      targetPort: 8080
```

### ConfigMap

```yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: my-config
data:
  KEY1: value1
  KEY2: value2
```

### HPA

```yaml
apiVersion: autoscaling/v2
kind: HorizontalPodAutoscaler
metadata:
  name: my-app-hpa
spec:
  scaleTargetRef:
    apiVersion: apps/v1
    kind: Deployment
    name: my-app
  minReplicas: 2
  maxReplicas: 10
  metrics:
    - type: Resource
      resource:
        name: cpu
        target:
          type: Utilization
          averageUtilization: 70
```

---

## 🔗 有用的別名

將以下內容添加到 `~/.zshrc` 或 `~/.bashrc`：

```bash
# kubectl 別名
alias k='kubectl'
alias kgp='kubectl get pods'
alias kgs='kubectl get svc'
alias kgd='kubectl get deployments'
alias kgn='kubectl get nodes'
alias kdp='kubectl describe pod'
alias kl='kubectl logs'
alias klf='kubectl logs -f'
alias kex='kubectl exec -it'
alias kaf='kubectl apply -f'
alias kdf='kubectl delete -f'

# namespace 切換
alias kn='kubectl config set-context --current --namespace'

# 常用 namespace
alias kms='kubectl -n microservices'
alias kmon='kubectl -n monitoring'

# 快速診斷
alias kpf='kubectl get pods --field-selector=status.phase!=Running'
alias kev='kubectl get events --sort-by=.lastTimestamp'
```

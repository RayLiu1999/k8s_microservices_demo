# 實戰部署和調試

## 完整部署流程

### Step 1: 準備環境

確認 Kubernetes 集群正在運行：
```bash
# 檢查集群狀態
kubectl cluster-info

# 檢查節點
kubectl get nodes

# 確認使用正確的 context
kubectl config current-context
```

### Step 2: 構建 Docker 映像

```bash
cd /path/to/k8s_microservices_demo

# 執行構建腳本
chmod +x scripts/*.sh
./scripts/build-images.sh
```

驗證映像已構建：
```bash
docker images | grep -E "user-service|product-service|order-service"
```

### Step 3: 部署到 Kubernetes

```bash
# 執行部署腳本
./scripts/deploy.sh

# 或者手動執行每個步驟：
kubectl apply -f k8s/base/namespace.yaml
kubectl apply -f k8s/configmaps/config.yaml
kubectl apply -f k8s/deployments/redis.yaml
kubectl apply -f k8s/services/redis.yaml
kubectl apply -f k8s/deployments/
kubectl apply -f k8s/services/
kubectl apply -f k8s/ingress/ingress.yaml
```

### Step 4: 驗證部署

```bash
# 查看所有資源
kubectl get all -n microservices

# 等待 Pod 就緒
kubectl wait --for=condition=ready pod -l app=user-service -n microservices --timeout=60s

# 查看 Pod 日誌
kubectl logs -l app=user-service -n microservices
```

### Step 5: 測試服務

```bash
# 使用測試腳本
./scripts/test-services.sh

# 或手動測試
curl http://localhost:30001/health
curl http://localhost:30002/products
curl http://localhost:30003/orders
```

## 調試技巧

### 1. 查看 Pod 狀態問題

```bash
# Pod 狀態不是 Running
kubectl describe pod <pod-name> -n microservices

# 常見問題：
# - ImagePullBackOff: 映像拉取失敗
# - CrashLoopBackOff: 應用啟動失敗
# - Pending: 資源不足或調度問題
```

### 2. 查看應用日誌

```bash
# 單個 Pod 日誌
kubectl logs <pod-name> -n microservices

# 實時跟蹤日誌
kubectl logs -f <pod-name> -n microservices

# 查看前一個容器的日誌（重啟後）
kubectl logs <pod-name> -n microservices --previous

# 所有相關 Pod 的日誌
kubectl logs -l app=user-service -n microservices
```

### 3. 進入容器調試

```bash
# 進入運行中的容器
kubectl exec -it <pod-name> -n microservices -- /bin/sh

# 執行命令
kubectl exec <pod-name> -n microservices -- curl localhost:8001/health

# 檢查網路連通性
kubectl exec <pod-name> -n microservices -- nslookup product-service
kubectl exec <pod-name> -n microservices -- curl http://product-service:8002/health
```

### 4. 使用 Port Forward 調試

```bash
# 轉發單個服務
kubectl port-forward svc/user-service 8001:8001 -n microservices

# 轉發 Pod
kubectl port-forward pod/<pod-name> 8001:8001 -n microservices

# 後台運行
kubectl port-forward svc/user-service 8001:8001 -n microservices &
```

### 5. 檢查資源使用

```bash
# 查看 Pod 資源使用（需要 metrics-server）
kubectl top pods -n microservices

# 查看 Node 資源使用
kubectl top nodes
```

## 常見問題排解

### Q1: Pod 一直處於 Pending 狀態

**可能原因：**
1. 資源不足
2. 節點選擇器不匹配
3. PersistentVolume 問題

**解決方法：**
```bash
kubectl describe pod <pod-name> -n microservices
# 查看 Events 部分

# 檢查節點資源
kubectl describe node
```

### Q2: ImagePullBackOff

**可能原因：**
1. 映像名稱錯誤
2. 映像不存在
3. 需要認證（私有 Registry）

**解決方法：**
```bash
# 確認映像存在
docker images | grep user-service

# 如果使用本地映像，設置 imagePullPolicy: Never
```

### Q3: CrashLoopBackOff

**可能原因：**
1. 應用啟動失敗
2. 配置錯誤
3. 依賴服務不可用

**解決方法：**
```bash
# 查看日誌
kubectl logs <pod-name> -n microservices

# 查看之前的日誌
kubectl logs <pod-name> -n microservices --previous
```

### Q4: Service 無法訪問

**可能原因：**
1. Selector 不匹配
2. 端口配置錯誤
3. Pod 不健康

**解決方法：**
```bash
# 檢查 Service
kubectl describe svc user-service -n microservices

# 檢查 Endpoints
kubectl get endpoints user-service -n microservices

# 確認 Pod 標籤匹配
kubectl get pods -l app=user-service -n microservices
```

### Q5: 服務間通信失敗

**可能原因：**
1. DNS 解析問題
2. 網路策略阻擋
3. 服務不可用

**解決方法：**
```bash
# 測試 DNS 解析
kubectl exec <pod-name> -n microservices -- nslookup product-service

# 測試連通性
kubectl exec <pod-name> -n microservices -- curl -v http://product-service:8002/health
```

## 滾動更新

### 更新映像

```bash
# 方法 1: 直接更新
kubectl set image deployment/user-service user-service=user-service:v2 -n microservices

# 方法 2: 修改 YAML 並應用
kubectl apply -f k8s/deployments/user-service.yaml

# 方法 3: 強制重啟（使用相同映像）
kubectl rollout restart deployment/user-service -n microservices
```

### 查看更新狀態

```bash
# 查看 rollout 狀態
kubectl rollout status deployment/user-service -n microservices

# 查看歷史
kubectl rollout history deployment/user-service -n microservices
```

### 回滾

```bash
# 回滾到上一版本
kubectl rollout undo deployment/user-service -n microservices

# 回滾到指定版本
kubectl rollout undo deployment/user-service --to-revision=2 -n microservices
```

## 清理資源

```bash
# 使用清理腳本
./scripts/cleanup.sh

# 或手動刪除
kubectl delete namespace microservices
```

## 實戰練習

### 練習 1: 完整部署流程
1. 構建映像
2. 部署到 K8s
3. 驗證所有服務正常
4. 創建一個訂單測試端到端流程

### 練習 2: 模擬故障
1. 刪除一個 Pod，觀察自動恢復
2. 縮減 Redis 副本到 0，觀察服務降級
3. 修改 ConfigMap，觀察配置更新

### 練習 3: 滾動更新
1. 修改服務代碼
2. 重新構建映像
3. 執行滾動更新
4. 驗證零停機更新

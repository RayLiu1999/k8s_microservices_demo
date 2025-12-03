# 🚀 K8s 微服務學習專案 - 電商訂單系統

這是一個用於學習 Kubernetes 和微服務架構的實戰專案。

## 📚 專案架構

```
┌─────────────────────────────────────────────────────────────┐
│                         Kubernetes Cluster                   │
│  ┌─────────────┐   ┌─────────────┐   ┌─────────────┐        │
│  │   User      │   │   Product   │   │   Order     │        │
│  │   Service   │   │   Service   │   │   Service   │        │
│  │   :8001     │   │   :8002     │   │   :8003     │        │
│  └──────┬──────┘   └──────┬──────┘   └──────┬──────┘        │
│         │                 │                 │                │
│         └─────────────────┼─────────────────┘                │
│                           │                                  │
│                    ┌──────┴──────┐                          │
│                    │   Redis     │                          │
│                    │   (Cache)   │                          │
│                    └─────────────┘                          │
└─────────────────────────────────────────────────────────────┘
```

## 🎯 學習目標

### 微服務概念
- **服務拆分**: 每個服務負責單一業務領域
- **服務通信**: 透過 HTTP REST API 進行服務間通信
- **服務發現**: 使用 K8s Service 進行服務發現
- **配置管理**: 使用 ConfigMap 和 Secret 管理配置

### Kubernetes 核心概念
- **Pod**: 最小部署單位
- **Deployment**: 管理 Pod 的副本和更新策略
- **Service**: 服務發現和負載均衡
- **ConfigMap/Secret**: 配置和敏感資訊管理
- **Ingress**: 外部訪問入口
- **HPA**: 自動水平擴展

## 🛠 技術棧

- **Python 3.11+**
- **FastAPI**: 高性能 Web 框架
- **Redis**: 快取和訊息隊列
- **Docker**: 容器化
- **Kubernetes**: 容器編排

## 📁 專案結構

```
k8s_microservices_demo/
├── services/                 # 微服務程式碼
│   ├── user_service/        # 用戶服務
│   ├── product_service/     # 產品服務
│   └── order_service/       # 訂單服務
├── k8s/                     # Kubernetes 配置
│   ├── base/               # 基礎配置
│   ├── deployments/        # 部署配置
│   ├── services/           # 服務配置
│   └── configmaps/         # 配置映射
├── docker/                  # Dockerfile
├── scripts/                 # 輔助腳本
└── docs/                    # 學習文檔
```

## 🚀 快速開始

### 1. 確認 Kubernetes 環境
```bash
kubectl cluster-info
kubectl get nodes
```

### 2. 建構 Docker 映像
```bash
./scripts/build-images.sh
```

### 3. 部署到 Kubernetes
```bash
./scripts/deploy.sh
```

### 4. 測試服務
```bash
./scripts/test-services.sh
```

## 📖 學習路徑

1. **第一階段**: 了解微服務基礎 → 查看 `docs/01-microservices-basics.md`
2. **第二階段**: 學習 Docker 容器化 → 查看 `docs/02-docker-basics.md`
3. **第三階段**: 掌握 K8s 核心概念 → 查看 `docs/03-kubernetes-basics.md`
4. **第四階段**: 實戰部署和調試 → 查看 `docs/04-deployment-practice.md`
5. **第五階段**: 進階主題（HPA、監控等）→ 查看 `docs/05-advanced-topics.md`

## 🔧 常用命令速查

```bash
# 查看 Pod 狀態
kubectl get pods -n microservices

# 查看服務
kubectl get svc -n microservices

# 查看 Pod 日誌
kubectl logs -f <pod-name> -n microservices

# 進入 Pod 內部
kubectl exec -it <pod-name> -n microservices -- /bin/sh

# 擴展副本數
kubectl scale deployment user-service --replicas=3 -n microservices

# 查看部署狀態
kubectl rollout status deployment/user-service -n microservices
```

## 📝 License

MIT License - 僅供學習使用

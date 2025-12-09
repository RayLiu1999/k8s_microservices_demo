# 08 - Ingress 流量管理

## 📚 本章學習目標

完成本章後，你將能夠：
- 理解 Ingress 的作用和架構
- 配置基於路徑和域名的路由
- 理解 Ingress Controller 的角色
- 配置 TLS/HTTPS

---

## 💡 什麼是 Ingress？

**Ingress** 是 Kubernetes 中管理外部訪問的 API 物件，提供：
- HTTP/HTTPS 路由
- 負載均衡
- SSL 終止
- 基於域名的虛擬主機

```
外部流量進入 Kubernetes 的方式比較：

方式 1: NodePort
──────────────────────────────────────────────
外部 → Node:30001 → Service → Pod
外部 → Node:30002 → Service → Pod
問題：每個服務需要不同的端口，難以管理

方式 2: LoadBalancer
──────────────────────────────────────────────
外部 → LB1 → Service A → Pod
外部 → LB2 → Service B → Pod
問題：每個服務需要一個 LoadBalancer，成本高

方式 3: Ingress ✅ 推薦
──────────────────────────────────────────────
                    ┌─→ Service A → Pod
外部 → Ingress ─────┼─→ Service B → Pod
       (單一入口)    └─→ Service C → Pod
優點：單一入口，路由靈活，成本低
```

### 🎯 面試重點

> **Q: Ingress 和 Service 有什麼區別？**
> 
> - **Service**: L4 負載均衡（IP + Port），在 cluster 內部
> - **Ingress**: L7 負載均衡（HTTP/HTTPS），從外部進入 cluster
> 
> **Q: 為什麼需要 Ingress Controller？**
> 
> Ingress 只是「規則」，Ingress Controller 是「執行規則的人」。
> 常見的 Controller：NGINX、Traefik、AWS ALB、Istio

---

## 📐 架構圖

```
                                    Kubernetes Cluster
                                    ┌────────────────────────────────────────┐
                                    │                                        │
                                    │  ┌──────────────────────────────────┐  │
                   ┌───────────────▶│  │    Ingress Controller            │  │
                   │                │  │    (NGINX / Traefik)              │  │
                   │                │  └────────────┬─────────────────────┘  │
用戶 ─── DNS ──────┤                │               │                        │
 │                 │                │    ┌──────────┴──────────┐            │
 │    app.example.com               │    │   Ingress Rules     │            │
 │    api.example.com               │    │                     │            │
                   │                │    │ /users  → user-svc  │            │
                   │                │    │ /orders → order-svc │            │
                   │                │    └──────────┬──────────┘            │
                   │                │               │                        │
                   │                │    ┌──────────┴──────────┐            │
                   └───────────────▶│    │                     │            │
                                    │    │  ┌─────┐  ┌─────┐   │            │
                                    │    │  │ Pod │  │ Pod │   │            │
                                    │    │  └─────┘  └─────┘   │            │
                                    │    └─────────────────────┘            │
                                    │                                        │
                                    └────────────────────────────────────────┘
```

---

## 📌 Ingress 配置詳解

### 基本配置

```yaml
# k8s/ingress/ingress.yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: microservices-ingress
  namespace: microservices
  annotations:
    # 根據使用的 Ingress Controller 設定
    traefik.ingress.kubernetes.io/router.entrypoints: web
spec:
  # 指定 Ingress Controller
  ingressClassName: traefik    # OrbStack 預設使用 traefik
  
  rules:
    # 基於域名的路由
    - host: microservices.local
      http:
        paths:
          # 基於路徑的路由
          - path: /users
            pathType: Prefix
            backend:
              service:
                name: user-service
                port:
                  number: 8001
          
          - path: /products
            pathType: Prefix
            backend:
              service:
                name: product-service
                port:
                  number: 8002
          
          - path: /orders
            pathType: Prefix
            backend:
              service:
                name: order-service
                port:
                  number: 8003
```

### 💡 pathType 說明

| 類型 | 說明 | 範例 |
|------|------|------|
| `Prefix` | 前綴匹配 | `/users` 匹配 `/users`, `/users/123` |
| `Exact` | 精確匹配 | `/users` 只匹配 `/users` |
| `ImplementationSpecific` | 由 Controller 決定 | 依賴具體實現 |

---

## 🔧 動手練習

### 練習 1：設定本地 hosts

```bash
# 添加到 /etc/hosts
sudo tee -a /etc/hosts << EOF
127.0.0.1 microservices.local
EOF

# 確認設定
cat /etc/hosts | grep microservices
```

### 練習 2：部署 Ingress

```bash
# 確認 Ingress Controller 運行中
kubectl get pods -n kube-system | grep -E "traefik|ingress"

# 部署 Ingress
kubectl apply -f k8s/ingress/ingress.yaml

# 查看 Ingress
kubectl get ingress -n microservices

# 查看詳細資訊
kubectl describe ingress microservices-ingress -n microservices
```

### 練習 3：測試路由

```bash
# 測試不同路徑
curl http://microservices.local/users
curl http://microservices.local/products
curl http://microservices.local/orders

# 使用 -v 查看詳細請求
curl -v http://microservices.local/users/health
```

---

## 🌐 多域名配置

### 不同域名路由到不同服務

```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: multi-domain-ingress
spec:
  ingressClassName: traefik
  rules:
    # 域名 1
    - host: api.example.com
      http:
        paths:
          - path: /
            pathType: Prefix
            backend:
              service:
                name: api-service
                port:
                  number: 8080
    
    # 域名 2
    - host: admin.example.com
      http:
        paths:
          - path: /
            pathType: Prefix
            backend:
              service:
                name: admin-service
                port:
                  number: 8081
```

---

## 🔒 TLS/HTTPS 配置

### 創建 TLS Secret

```bash
# 生成自簽名證書（本地測試用）
openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
  -keyout tls.key -out tls.crt \
  -subj "/CN=microservices.local"

# 創建 Secret
kubectl create secret tls microservices-tls \
  --cert=tls.crt --key=tls.key \
  -n microservices
```

### Ingress TLS 配置

```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: microservices-ingress-tls
  namespace: microservices
  annotations:
    traefik.ingress.kubernetes.io/router.entrypoints: websecure
    traefik.ingress.kubernetes.io/router.tls: "true"
spec:
  ingressClassName: traefik
  
  # TLS 配置
  tls:
    - hosts:
        - microservices.local
      secretName: microservices-tls
  
  rules:
    - host: microservices.local
      http:
        paths:
          - path: /
            pathType: Prefix
            backend:
              service:
                name: user-service
                port:
                  number: 8001
```

---

## ⚙️ 常用 Annotations

### NGINX Ingress Controller

```yaml
metadata:
  annotations:
    # 重寫路徑
    nginx.ingress.kubernetes.io/rewrite-target: /
    
    # 請求體大小限制
    nginx.ingress.kubernetes.io/proxy-body-size: "50m"
    
    # 超時設定
    nginx.ingress.kubernetes.io/proxy-read-timeout: "60"
    nginx.ingress.kubernetes.io/proxy-send-timeout: "60"
    
    # 限流
    nginx.ingress.kubernetes.io/limit-rps: "100"
    
    # 強制 HTTPS
    nginx.ingress.kubernetes.io/force-ssl-redirect: "true"
```

### Traefik (OrbStack 預設)

```yaml
metadata:
  annotations:
    # 入口點
    traefik.ingress.kubernetes.io/router.entrypoints: web,websecure
    
    # 中間件
    traefik.ingress.kubernetes.io/router.middlewares: default-ratelimit@kubernetescrd
    
    # TLS
    traefik.ingress.kubernetes.io/router.tls: "true"
```

---

## 📊 路徑重寫

### 問題場景

```
用戶請求：/api/users
實際後端期望：/users

需要重寫路徑！
```

### NGINX 解決方案

```yaml
metadata:
  annotations:
    nginx.ingress.kubernetes.io/rewrite-target: /$2
spec:
  rules:
    - host: example.com
      http:
        paths:
          - path: /api(/|$)(.*)
            pathType: Prefix
            backend:
              service:
                name: backend
                port:
                  number: 80
```

### Traefik 解決方案

```yaml
# 需要創建 Middleware
apiVersion: traefik.containo.us/v1alpha1
kind: Middleware
metadata:
  name: strip-prefix
spec:
  stripPrefix:
    prefixes:
      - /api

---
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  annotations:
    traefik.ingress.kubernetes.io/router.middlewares: default-strip-prefix@kubernetescrd
```

---

## 🎯 生產環境最佳實踐

### 1. 使用多個 Ingress Controller

```
┌─────────────────────────────────────────────────────────────┐
│                      Ingress 架構                           │
├─────────────────────────────────────────────────────────────┤
│                                                              │
│   外部流量                         內部流量                   │
│      │                                │                      │
│      ▼                                ▼                      │
│  ┌──────────┐                    ┌──────────┐               │
│  │ NGINX    │                    │ Traefik  │               │
│  │ Ingress  │                    │ Ingress  │               │
│  │ Class:   │                    │ Class:   │               │
│  │ external │                    │ internal │               │
│  └──────────┘                    └──────────┘               │
│       │                               │                      │
│       ▼                               ▼                      │
│   公開 API                        內部微服務                  │
│                                                              │
└─────────────────────────────────────────────────────────────┘
```

### 2. 配置健康檢查

```yaml
metadata:
  annotations:
    nginx.ingress.kubernetes.io/healthcheck-path: /health
```

### 3. 設定合理的超時

```yaml
metadata:
  annotations:
    nginx.ingress.kubernetes.io/proxy-connect-timeout: "10"
    nginx.ingress.kubernetes.io/proxy-read-timeout: "60"
```

### 4. 啟用訪問日誌

```yaml
metadata:
  annotations:
    nginx.ingress.kubernetes.io/enable-access-log: "true"
```

---

## ⚠️ 常見問題

### 問題 1：404 Not Found

```bash
# 檢查 Ingress 規則
kubectl describe ingress <name> -n <namespace>

# 檢查後端 Service 是否存在
kubectl get svc -n <namespace>

# 檢查 endpoints
kubectl get endpoints -n <namespace>
```

### 問題 2：502 Bad Gateway

```bash
# 後端 Pod 不健康
kubectl get pods -n <namespace>

# 檢查 Pod 日誌
kubectl logs <pod-name> -n <namespace>
```

### 問題 3：Ingress Controller 沒有 IP

```bash
# 檢查 Ingress Controller 狀態
kubectl get pods -n kube-system | grep ingress

# 查看 Controller 日誌
kubectl logs -n kube-system -l app.kubernetes.io/name=ingress-nginx
```

---

## ✅ 本章檢查清單

- [ ] 理解 Ingress 的作用
- [ ] 能配置基於路徑的路由
- [ ] 能配置基於域名的路由
- [ ] 理解 Ingress Controller 的角色
- [ ] 知道如何配置 TLS

---

## 📚 延伸閱讀

- 下一章：[09-監控告警 Prometheus/Grafana](./09-monitoring-alerting.md)
- 相關配置：`k8s/ingress/`

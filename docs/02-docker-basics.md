# Docker 容器化基礎

## 為什麼需要 Docker？

在微服務架構中，Docker 解決了以下問題：
1. **環境一致性**：開發、測試、生產環境一致
2. **依賴隔離**：每個服務有自己的依賴
3. **快速部署**：秒級啟動
4. **資源效率**：比虛擬機更輕量

## Docker 核心概念

### Image（映像）
- 只讀的模板
- 包含應用程式和所有依賴
- 可以分層

### Container（容器）
- 映像的運行實例
- 隔離的運行環境
- 可以啟動、停止、刪除

### Dockerfile
定義如何構建映像的指令文件。

## Dockerfile 最佳實踐

### 基本結構
```dockerfile
# 1. 選擇基礎映像
FROM python:3.11-slim

# 2. 設定工作目錄
WORKDIR /app

# 3. 複製依賴文件（利用快取）
COPY requirements.txt .

# 4. 安裝依賴
RUN pip install --no-cache-dir -r requirements.txt

# 5. 複製應用程式碼
COPY . .

# 6. 暴露端口
EXPOSE 8000

# 7. 定義啟動命令
CMD ["python", "app.py"]
```

### 多階段構建（Multi-stage Build）
減少最終映像大小：

```dockerfile
# 階段 1：構建
FROM python:3.11 as builder
WORKDIR /app
COPY requirements.txt .
RUN pip install --user -r requirements.txt

# 階段 2：運行
FROM python:3.11-slim
COPY --from=builder /root/.local /root/.local
COPY app.py .
CMD ["python", "app.py"]
```

### 安全性最佳實踐

```dockerfile
# 1. 使用非 root 用戶
RUN useradd -r appuser
USER appuser

# 2. 固定基礎映像版本
FROM python:3.11.7-slim  # 不要用 latest

# 3. 不安裝不必要的套件
RUN pip install --no-cache-dir -r requirements.txt
```

## 常用 Docker 命令

### 映像操作
```bash
# 構建映像
docker build -t my-app:v1 .

# 列出映像
docker images

# 刪除映像
docker rmi my-app:v1

# 推送到 Registry
docker push myregistry/my-app:v1
```

### 容器操作
```bash
# 運行容器
docker run -d -p 8080:8000 --name my-container my-app:v1

# 列出運行中的容器
docker ps

# 列出所有容器
docker ps -a

# 停止容器
docker stop my-container

# 刪除容器
docker rm my-container

# 查看日誌
docker logs -f my-container

# 進入容器
docker exec -it my-container /bin/sh
```

### 網路操作
```bash
# 創建網路
docker network create my-network

# 容器加入網路
docker run --network my-network my-app:v1
```

## Docker Compose（本地開發）

`docker-compose.yml` 用於本地開發和測試：

```yaml
version: '3.8'

services:
  user-service:
    build: ./services/user_service
    ports:
      - "8001:8001"
    environment:
      - REDIS_HOST=redis
    depends_on:
      - redis

  product-service:
    build: ./services/product_service
    ports:
      - "8002:8002"
    environment:
      - REDIS_HOST=redis
    depends_on:
      - redis

  order-service:
    build: ./services/order_service
    ports:
      - "8003:8003"
    environment:
      - REDIS_HOST=redis
      - USER_SERVICE_URL=http://user-service:8001
      - PRODUCT_SERVICE_URL=http://product-service:8002
    depends_on:
      - user-service
      - product-service
      - redis

  redis:
    image: redis:7-alpine
    ports:
      - "6379:6379"
```

```bash
# 啟動所有服務
docker-compose up -d

# 查看日誌
docker-compose logs -f

# 停止所有服務
docker-compose down
```

## 實戰練習

### 練習 1：構建微服務映像
```bash
cd k8s_microservices_demo
./scripts/build-images.sh
```

查看構建的映像：
```bash
docker images | grep service
```

### 練習 2：測試單個服務
```bash
# 運行 Redis
docker run -d --name redis -p 6379:6379 redis:7-alpine

# 運行 User Service
docker run -d --name user-service \
  -p 8001:8001 \
  -e REDIS_HOST=host.docker.internal \
  user-service:latest

# 測試 API
curl http://localhost:8001/health
```

### 練習 3：理解映像層
```bash
# 查看映像層
docker history user-service:latest

# 查看映像詳情
docker inspect user-service:latest
```

### 練習 4：優化映像大小
比較不同基礎映像的大小：
- `python:3.11` (~1GB)
- `python:3.11-slim` (~150MB)
- `python:3.11-alpine` (~50MB)

## 注意事項

1. **不要在映像中存儲敏感資訊**
   - 使用環境變數或 Secret 管理

2. **保持映像小巧**
   - 使用 `.dockerignore`
   - 使用多階段構建
   - 選擇合適的基礎映像

3. **標籤管理**
   - 不要只用 `latest`
   - 使用語義化版本：`v1.2.3`
   - 或使用 Git commit SHA

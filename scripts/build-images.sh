#!/bin/bash
# ============================================================
# 建構 Docker 映像腳本
# ============================================================

set -e

# 顏色輸出
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo -e "${GREEN}🐳 Building Docker images for microservices...${NC}"

# 獲取腳本所在目錄
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"

# 服務列表
SERVICES=("user_service" "product_service" "order_service")

for service in "${SERVICES[@]}"; do
    SERVICE_DIR="$PROJECT_ROOT/services/$service"
    IMAGE_NAME="${service//_/-}"  # 將下劃線替換為連字號
    
    if [ -d "$SERVICE_DIR" ]; then
        echo -e "${YELLOW}📦 Building $IMAGE_NAME...${NC}"
        docker build -t "$IMAGE_NAME:latest" "$SERVICE_DIR"
        echo -e "${GREEN}✅ $IMAGE_NAME built successfully${NC}"
    else
        echo -e "${RED}❌ Directory not found: $SERVICE_DIR${NC}"
    fi
done

echo ""
echo -e "${GREEN}🎉 All images built successfully!${NC}"
echo ""
echo "Built images:"
docker images | grep -E "user-service|product-service|order-service" | head -10

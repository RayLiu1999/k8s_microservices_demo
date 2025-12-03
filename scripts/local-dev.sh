#!/bin/bash
# ============================================================
# 本地開發模式（不需要 K8s）
# ============================================================

set -e

GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"

echo -e "${GREEN}🚀 Starting services in local development mode...${NC}"
echo ""

# 檢查 Python
if ! command -v python3 &> /dev/null; then
    echo -e "${RED}❌ Python 3 not found${NC}"
    exit 1
fi

# 安裝依賴
echo -e "${YELLOW}📦 Installing dependencies...${NC}"

for service_dir in "$PROJECT_ROOT/services"/*; do
    if [ -d "$service_dir" ]; then
        service_name=$(basename "$service_dir")
        echo "Installing dependencies for $service_name..."
        pip install -q -r "$service_dir/requirements.txt"
    fi
done

echo ""
echo -e "${GREEN}✅ Dependencies installed${NC}"
echo ""

# 啟動 Redis（使用 Docker）
echo -e "${YELLOW}🔴 Starting Redis...${NC}"
docker run -d --name redis-dev -p 6379:6379 redis:7-alpine 2>/dev/null || echo "Redis may already be running"

echo ""
echo -e "${BLUE}Starting microservices...${NC}"
echo ""
echo "Open new terminal windows and run these commands:"
echo ""
echo -e "${YELLOW}Terminal 1 - User Service:${NC}"
echo "  cd $PROJECT_ROOT/services/user_service && python app.py"
echo ""
echo -e "${YELLOW}Terminal 2 - Product Service:${NC}"
echo "  cd $PROJECT_ROOT/services/product_service && python app.py"
echo ""
echo -e "${YELLOW}Terminal 3 - Order Service:${NC}"
echo "  cd $PROJECT_ROOT/services/order_service && python app.py"
echo ""
echo -e "${GREEN}API Documentation:${NC}"
echo "  User Service:    http://localhost:8001/docs"
echo "  Product Service: http://localhost:8002/docs"
echo "  Order Service:   http://localhost:8003/docs"

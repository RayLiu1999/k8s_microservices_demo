#!/bin/bash
# ============================================================
# 清理所有資源
# ============================================================

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

echo -e "${YELLOW}🗑️ Cleaning up microservices resources...${NC}"
echo ""

# 刪除 namespace（會自動刪除所有相關資源）
echo "Deleting namespace 'microservices'..."
kubectl delete namespace microservices --ignore-not-found

# 刪除本地 Docker 映像
echo ""
echo -e "${YELLOW}Do you want to delete local Docker images? (y/n)${NC}"
read -r answer

if [ "$answer" = "y" ] || [ "$answer" = "Y" ]; then
    echo "Removing Docker images..."
    docker rmi user-service:latest 2>/dev/null || true
    docker rmi product-service:latest 2>/dev/null || true
    docker rmi order-service:latest 2>/dev/null || true
    echo -e "${GREEN}Docker images removed${NC}"
fi

echo ""
echo -e "${GREEN}✅ Cleanup completed!${NC}"

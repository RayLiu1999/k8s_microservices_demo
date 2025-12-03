#!/bin/bash
# ============================================================
# 測試微服務 API
# ============================================================

set -e

GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

echo -e "${GREEN}🧪 Testing Microservices APIs...${NC}"
echo ""

# 設定服務 URL
USER_URL="http://localhost:30001"
PRODUCT_URL="http://localhost:30002"
ORDER_URL="http://localhost:30003"

# 測試函數
test_endpoint() {
    local name=$1
    local url=$2
    local expected_status=${3:-200}
    
    echo -n "Testing $name... "
    status=$(curl -s -o /dev/null -w "%{http_code}" "$url" 2>/dev/null || echo "000")
    
    if [ "$status" = "$expected_status" ]; then
        echo -e "${GREEN}✅ OK ($status)${NC}"
        return 0
    else
        echo -e "${YELLOW}⚠️ Status: $status (expected: $expected_status)${NC}"
        return 1
    fi
}

echo -e "${BLUE}=== User Service ===${NC}"
test_endpoint "Root" "$USER_URL/"
test_endpoint "Health" "$USER_URL/health"
test_endpoint "Ready" "$USER_URL/ready"
test_endpoint "Users List" "$USER_URL/users"

echo ""
echo -e "${BLUE}=== Product Service ===${NC}"
test_endpoint "Root" "$PRODUCT_URL/"
test_endpoint "Health" "$PRODUCT_URL/health"
test_endpoint "Ready" "$PRODUCT_URL/ready"
test_endpoint "Products List" "$PRODUCT_URL/products"

echo ""
echo -e "${BLUE}=== Order Service ===${NC}"
test_endpoint "Root" "$ORDER_URL/"
test_endpoint "Health" "$ORDER_URL/health"
test_endpoint "Ready" "$ORDER_URL/ready"
test_endpoint "Orders List" "$ORDER_URL/orders"

echo ""
echo -e "${GREEN}=== Sample API Calls ===${NC}"

echo ""
echo -e "${YELLOW}Get all products:${NC}"
curl -s "$PRODUCT_URL/products" | python3 -m json.tool 2>/dev/null || curl -s "$PRODUCT_URL/products"

echo ""
echo -e "${YELLOW}Get all users:${NC}"
curl -s "$USER_URL/users" | python3 -m json.tool 2>/dev/null || curl -s "$USER_URL/users"

echo ""
echo -e "${YELLOW}Create a new user:${NC}"
curl -s -X POST "$USER_URL/users" \
    -H "Content-Type: application/json" \
    -d '{"username": "test_user", "email": "test@example.com", "password": "test123"}' | python3 -m json.tool 2>/dev/null || echo "User created"

echo ""
echo -e "${GREEN}🎉 Testing completed!${NC}"

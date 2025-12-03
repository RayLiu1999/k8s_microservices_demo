#!/bin/bash
# ============================================================
# 部署到 Kubernetes 腳本
# ============================================================

set -e

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
K8S_DIR="$PROJECT_ROOT/k8s"

echo -e "${GREEN}🚀 Deploying microservices to Kubernetes...${NC}"
echo ""

# 檢查 kubectl
if ! command -v kubectl &> /dev/null; then
    echo -e "${RED}❌ kubectl not found. Please install kubectl first.${NC}"
    exit 1
fi

# 檢查集群連接
echo -e "${YELLOW}📡 Checking Kubernetes cluster...${NC}"
if ! kubectl cluster-info &> /dev/null; then
    echo -e "${RED}❌ Cannot connect to Kubernetes cluster.${NC}"
    echo "Please make sure your cluster is running."
    exit 1
fi

echo -e "${GREEN}✅ Connected to Kubernetes cluster${NC}"
echo ""

# Step 1: 創建 Namespace
echo -e "${BLUE}Step 1: Creating namespace...${NC}"
kubectl apply -f "$K8S_DIR/base/namespace.yaml"

# Step 2: 創建 ConfigMap
echo -e "${BLUE}Step 2: Creating ConfigMap...${NC}"
kubectl apply -f "$K8S_DIR/configmaps/config.yaml"

# Step 3: 部署 Redis
echo -e "${BLUE}Step 3: Deploying Redis...${NC}"
kubectl apply -f "$K8S_DIR/deployments/redis.yaml"
kubectl apply -f "$K8S_DIR/services/redis.yaml"

# Step 4: 部署微服務
echo -e "${BLUE}Step 4: Deploying microservices...${NC}"
kubectl apply -f "$K8S_DIR/deployments/user-service.yaml"
kubectl apply -f "$K8S_DIR/deployments/product-service.yaml"
kubectl apply -f "$K8S_DIR/deployments/order-service.yaml"

# Step 5: 創建 Services
echo -e "${BLUE}Step 5: Creating Services...${NC}"
kubectl apply -f "$K8S_DIR/services/user-service.yaml"
kubectl apply -f "$K8S_DIR/services/product-service.yaml"
kubectl apply -f "$K8S_DIR/services/order-service.yaml"

# Step 6: 創建 Ingress 和 NodePort（可選）
echo -e "${BLUE}Step 6: Creating Ingress and NodePort services...${NC}"
kubectl apply -f "$K8S_DIR/ingress/ingress.yaml"

echo ""
echo -e "${GREEN}🎉 Deployment completed!${NC}"
echo ""

# 等待 Pod 就緒
echo -e "${YELLOW}⏳ Waiting for pods to be ready...${NC}"
kubectl wait --for=condition=ready pod -l app=user-service -n microservices --timeout=120s 2>/dev/null || true
kubectl wait --for=condition=ready pod -l app=product-service -n microservices --timeout=120s 2>/dev/null || true
kubectl wait --for=condition=ready pod -l app=order-service -n microservices --timeout=120s 2>/dev/null || true

echo ""
echo -e "${GREEN}📊 Current status:${NC}"
echo ""
kubectl get all -n microservices

echo ""
echo -e "${BLUE}🔗 Access URLs:${NC}"
echo "  User Service:    http://localhost:30001"
echo "  Product Service: http://localhost:30002"
echo "  Order Service:   http://localhost:30003"
echo ""
echo "Or use port-forward:"
echo "  kubectl port-forward svc/user-service 8001:8001 -n microservices"

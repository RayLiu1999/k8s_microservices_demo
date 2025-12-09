#!/bin/bash
# ============================================================
# OrbStack 生產級 K8s 環境安裝腳本
# ============================================================
#
# 這個腳本會安裝：
# 1. Metrics Server (HPA 必需)
# 2. Prometheus + Grafana (監控)
# 3. Loki + Promtail (日誌)
# 4. ArgoCD (GitOps)
#
# 使用方式：
#   chmod +x scripts/setup-production-stack.sh
#   ./scripts/setup-production-stack.sh
#
# ============================================================

set -e

# 顏色輸出
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m'

# 獲取腳本所在目錄
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"

echo -e "${CYAN}"
echo "╔════════════════════════════════════════════════════════════╗"
echo "║     🚀 OrbStack 生產級 K8s 環境安裝                        ║"
echo "╚════════════════════════════════════════════════════════════╝"
echo -e "${NC}"

# 檢查 OrbStack/kubectl
check_prerequisites() {
    echo -e "${BLUE}📋 檢查前置條件...${NC}"
    
    if ! command -v kubectl &> /dev/null; then
        echo -e "${RED}❌ kubectl 未安裝${NC}"
        exit 1
    fi
    
    if ! command -v helm &> /dev/null; then
        echo -e "${YELLOW}⚠️  helm 未安裝，正在安裝...${NC}"
        brew install helm
    fi
    
    # 檢查 K8s 連線
    if ! kubectl cluster-info &> /dev/null; then
        echo -e "${RED}❌ 無法連接到 Kubernetes cluster${NC}"
        echo -e "${YELLOW}請確認 OrbStack 已啟動並啟用 Kubernetes${NC}"
        exit 1
    fi
    
    echo -e "${GREEN}✅ 前置條件檢查通過${NC}"
}

# 添加 Helm repos
setup_helm_repos() {
    echo ""
    echo -e "${BLUE}📦 設定 Helm repositories...${NC}"
    
    helm repo add prometheus-community https://prometheus-community.github.io/helm-charts 2>/dev/null || true
    helm repo add grafana https://grafana.github.io/helm-charts 2>/dev/null || true
    helm repo add argo https://argoproj.github.io/argo-helm 2>/dev/null || true
    helm repo update
    
    echo -e "${GREEN}✅ Helm repositories 設定完成${NC}"
}

# 安裝 Metrics Server
install_metrics_server() {
    echo ""
    echo -e "${BLUE}📊 安裝 Metrics Server (HPA 必需)...${NC}"
    
    # 檢查是否已安裝
    if kubectl get deployment metrics-server -n kube-system &> /dev/null; then
        echo -e "${YELLOW}⏭️  Metrics Server 已安裝，跳過${NC}"
        return
    fi
    
    kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml
    
    # OrbStack 可能需要添加 --kubelet-insecure-tls
    kubectl patch deployment metrics-server -n kube-system --type='json' -p='[
      {"op": "add", "path": "/spec/template/spec/containers/0/args/-", "value": "--kubelet-insecure-tls"}
    ]' 2>/dev/null || true
    
    echo -e "${GREEN}✅ Metrics Server 安裝完成${NC}"
}

# 安裝 Prometheus Stack
install_prometheus() {
    echo ""
    echo -e "${BLUE}📈 安裝 Prometheus + Grafana...${NC}"
    
    # 創建 namespace
    kubectl create namespace monitoring 2>/dev/null || true
    
    # 檢查是否已安裝
    if helm status prometheus -n monitoring &> /dev/null; then
        echo -e "${YELLOW}⏭️  Prometheus 已安裝，升級中...${NC}"
        helm upgrade prometheus prometheus-community/kube-prometheus-stack \
            -n monitoring \
            -f "$PROJECT_ROOT/k8s/monitoring/prometheus-values.yaml" \
            --wait --timeout 5m
    else
        helm install prometheus prometheus-community/kube-prometheus-stack \
            -n monitoring \
            -f "$PROJECT_ROOT/k8s/monitoring/prometheus-values.yaml" \
            --wait --timeout 5m
    fi
    
    echo -e "${GREEN}✅ Prometheus + Grafana 安裝完成${NC}"
    echo -e "${CYAN}   📊 Grafana: http://grafana.local (admin/admin123)${NC}"
    echo -e "${CYAN}   📈 Prometheus: http://prometheus.local${NC}"
    echo -e "${CYAN}   🔔 AlertManager: http://alertmanager.local${NC}"
}

# 安裝 Loki
install_loki() {
    echo ""
    echo -e "${BLUE}📝 安裝 Loki (日誌系統)...${NC}"
    
    # 創建 namespace
    kubectl create namespace logging 2>/dev/null || true
    
    # 檢查是否已安裝
    if helm status loki -n logging &> /dev/null; then
        echo -e "${YELLOW}⏭️  Loki 已安裝，升級中...${NC}"
        helm upgrade loki grafana/loki-stack \
            -n logging \
            -f "$PROJECT_ROOT/k8s/logging/loki-values.yaml" \
            --wait --timeout 5m
    else
        helm install loki grafana/loki-stack \
            -n logging \
            -f "$PROJECT_ROOT/k8s/logging/loki-values.yaml" \
            --wait --timeout 5m
    fi
    
    echo -e "${GREEN}✅ Loki 安裝完成${NC}"
    echo -e "${CYAN}   📝 Loki 會自動整合到 Grafana${NC}"
}

# 安裝 ArgoCD
install_argocd() {
    echo ""
    echo -e "${BLUE}🔄 安裝 ArgoCD (GitOps)...${NC}"
    
    # 創建 namespace
    kubectl create namespace argocd 2>/dev/null || true
    
    # 檢查是否已安裝
    if helm status argocd -n argocd &> /dev/null; then
        echo -e "${YELLOW}⏭️  ArgoCD 已安裝，升級中...${NC}"
        helm upgrade argocd argo/argo-cd \
            -n argocd \
            --set server.insecure=true \
            --set server.ingress.enabled=true \
            --set server.ingress.ingressClassName=traefik \
            --set server.ingress.hosts[0]=argocd.local \
            --wait --timeout 5m
    else
        helm install argocd argo/argo-cd \
            -n argocd \
            --set server.insecure=true \
            --set server.ingress.enabled=true \
            --set server.ingress.ingressClassName=traefik \
            --set server.ingress.hosts[0]=argocd.local \
            --wait --timeout 5m
    fi
    
    # 獲取初始密碼
    ARGOCD_PASSWORD=$(kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath="{.data.password}" 2>/dev/null | base64 -d || echo "請手動獲取")
    
    echo -e "${GREEN}✅ ArgoCD 安裝完成${NC}"
    echo -e "${CYAN}   🔄 ArgoCD: http://argocd.local${NC}"
    echo -e "${CYAN}   👤 Username: admin${NC}"
    echo -e "${CYAN}   🔑 Password: $ARGOCD_PASSWORD${NC}"
}

# 設定 /etc/hosts
setup_hosts() {
    echo ""
    echo -e "${BLUE}🌐 設定本地 hosts...${NC}"
    
    HOSTS_ENTRIES="
# K8s Microservices Demo (OrbStack)
127.0.0.1 microservices.local
127.0.0.1 grafana.local
127.0.0.1 prometheus.local
127.0.0.1 alertmanager.local
127.0.0.1 argocd.local
127.0.0.1 jaeger.local
"

    # 檢查是否已存在
    if grep -q "microservices.local" /etc/hosts; then
        echo -e "${YELLOW}⏭️  hosts 已設定${NC}"
    else
        echo -e "${YELLOW}需要 sudo 權限來修改 /etc/hosts${NC}"
        echo "$HOSTS_ENTRIES" | sudo tee -a /etc/hosts > /dev/null
        echo -e "${GREEN}✅ hosts 設定完成${NC}"
    fi
}

# 安裝 k9s (可選)
install_k9s() {
    echo ""
    echo -e "${BLUE}🖥️  檢查 k9s...${NC}"
    
    if command -v k9s &> /dev/null; then
        echo -e "${YELLOW}⏭️  k9s 已安裝${NC}"
    else
        echo -e "${YELLOW}正在安裝 k9s...${NC}"
        brew install derailed/k9s/k9s
        echo -e "${GREEN}✅ k9s 安裝完成${NC}"
    fi
}

# 顯示總結
show_summary() {
    echo ""
    echo -e "${CYAN}"
    echo "╔════════════════════════════════════════════════════════════╗"
    echo "║                    🎉 安裝完成！                            ║"
    echo "╠════════════════════════════════════════════════════════════╣"
    echo "║  🌐 URLs (請確認已設定 /etc/hosts)                         ║"
    echo "║  ─────────────────────────────────────────────────────────  ║"
    echo "║  📊 Grafana:      http://grafana.local                     ║"
    echo "║  📈 Prometheus:   http://prometheus.local                  ║"
    echo "║  🔔 AlertManager: http://alertmanager.local                ║"
    echo "║  🔄 ArgoCD:       http://argocd.local                      ║"
    echo "║  🚀 App:          http://microservices.local               ║"
    echo "╠════════════════════════════════════════════════════════════╣"
    echo "║  📋 下一步                                                  ║"
    echo "║  ─────────────────────────────────────────────────────────  ║"
    echo "║  1. ./scripts/build-images.sh    # 建構映像                ║"
    echo "║  2. ./scripts/deploy.sh          # 部署微服務              ║"
    echo "║  3. k9s                           # 使用 k9s 管理          ║"
    echo "╚════════════════════════════════════════════════════════════╝"
    echo -e "${NC}"
}

# 主流程
main() {
    check_prerequisites
    setup_helm_repos
    install_metrics_server
    install_prometheus
    install_loki
    install_argocd
    setup_hosts
    install_k9s
    show_summary
}

# 執行
main "$@"

#!/bin/bash
# ============================================================
# 流量壓測腳本 - 測試 HPA 自動擴展
# ============================================================
#
# 這個腳本幫助你：
# 1. 對服務發送大量請求
# 2. 觀察 HPA 自動擴展
# 3. 觀察縮容過程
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

NAMESPACE="microservices"

show_menu() {
    echo -e "${CYAN}"
    echo "╔════════════════════════════════════════════════════════════╗"
    echo "║           📊 HPA 壓力測試                                  ║"
    echo "╠════════════════════════════════════════════════════════════╣"
    echo "║  1) 查看當前 HPA 狀態                                      ║"
    echo "║  2) 查看 Pod 資源使用率                                    ║"
    echo "║  3) 開始輕度壓測 (10 併發)                                 ║"
    echo "║  4) 開始中度壓測 (50 併發)                                 ║"
    echo "║  5) 開始重度壓測 (100 併發)                                ║"
    echo "║  6) 持續監控 HPA 變化                                      ║"
    echo "║  7) 停止所有壓測                                           ║"
    echo "║  8) 離開                                                   ║"
    echo "╚════════════════════════════════════════════════════════════╝"
    echo -e "${NC}"
}

# 檢查工具
check_tools() {
    # 檢查 curl
    if ! command -v curl &> /dev/null; then
        echo -e "${RED}❌ curl 未安裝${NC}"
        exit 1
    fi
    
    # 檢查 ab (Apache Benchmark) 或建議安裝
    if ! command -v ab &> /dev/null; then
        echo -e "${YELLOW}⚠️  ab (Apache Benchmark) 未安裝${NC}"
        echo -e "${CYAN}可以使用以下命令安裝:${NC}"
        echo "brew install httpd"
        echo ""
        echo -e "${CYAN}或者我們使用 curl 來進行壓測${NC}"
    fi
}

# 1. 查看 HPA 狀態
show_hpa_status() {
    echo -e "${BLUE}📊 HPA 狀態:${NC}"
    kubectl get hpa -n $NAMESPACE
    echo ""
    echo -e "${BLUE}詳細資訊:${NC}"
    kubectl describe hpa -n $NAMESPACE | head -60
}

# 2. 查看資源使用率
show_resource_usage() {
    echo -e "${BLUE}📊 Pod 資源使用率:${NC}"
    
    if kubectl top pods -n $NAMESPACE 2>/dev/null; then
        echo ""
    else
        echo -e "${YELLOW}⚠️  Metrics Server 可能未就緒${NC}"
        echo -e "${CYAN}請確認 metrics-server 正在運行:${NC}"
        echo "kubectl get pods -n kube-system | grep metrics-server"
    fi
    
    echo ""
    echo -e "${BLUE}📊 Node 資源使用率:${NC}"
    kubectl top nodes 2>/dev/null || echo -e "${YELLOW}Metrics 暫時無法取得${NC}"
}

# 獲取服務 URL
get_service_url() {
    local service=$1
    local port
    
    case $service in
        user-service) port=8001 ;;
        product-service) port=8002 ;;
        order-service) port=8003 ;;
    esac
    
    echo "http://127.0.0.1:$port"
}

# 使用 curl 進行壓測
run_curl_load() {
    local url=$1
    local concurrency=$2
    local requests=$3
    
    echo -e "${YELLOW}🔥 開始壓測: $concurrency 併發, 共 $requests 請求${NC}"
    echo -e "${CYAN}目標: $url${NC}"
    echo ""
    
    # 使用 xargs 並行執行 curl
    seq 1 $requests | xargs -P $concurrency -I {} curl -s -o /dev/null -w "." "$url/health" 2>/dev/null
    echo ""
    echo -e "${GREEN}✅ 壓測完成${NC}"
}

# 持續壓測（背景）
run_continuous_load() {
    local service=$1
    local concurrency=$2
    local port
    
    case $service in
        user-service) port=8001 ;;
        product-service) port=8002 ;;
        order-service) port=8003 ;;
    esac
    
    echo -e "${YELLOW}需要先啟動 port-forward${NC}"
    echo -e "${CYAN}請在另一個終端執行:${NC}"
    echo "kubectl port-forward svc/$service $port:$port -n $NAMESPACE"
    echo ""
    read -p "port-forward 準備好後按 Enter 繼續..."
    
    local url="http://127.0.0.1:$port"
    
    echo -e "${YELLOW}🔥 開始持續壓測 (Ctrl+C 停止)${NC}"
    echo ""
    
    while true; do
        for i in $(seq 1 $concurrency); do
            curl -s -o /dev/null "$url/health" &
        done
        wait
        sleep 0.1
    done
}

# 3-5. 開始壓測
start_load_test() {
    local concurrency=$1
    
    echo "選擇要壓測的服務:"
    echo "1) user-service (port 8001)"
    echo "2) product-service (port 8002)"
    echo "3) order-service (port 8003)"
    read -p "請選擇 (1-3): " choice
    
    local service
    case $choice in
        1) service="user-service" ;;
        2) service="product-service" ;;
        3) service="order-service" ;;
        *) service="user-service" ;;
    esac
    
    run_continuous_load $service $concurrency
}

# 6. 持續監控 HPA
watch_hpa() {
    echo -e "${BLUE}📊 持續監控 HPA (Ctrl+C 停止)${NC}"
    echo ""
    watch -n 2 "kubectl get hpa -n $NAMESPACE && echo '' && kubectl get pods -n $NAMESPACE"
}

# 7. 停止壓測
stop_load() {
    echo -e "${YELLOW}🛑 停止所有壓測進程...${NC}"
    pkill -f "curl.*health" 2>/dev/null || true
    echo -e "${GREEN}✅ 已停止${NC}"
}

# 主迴圈
main() {
    check_tools
    
    while true; do
        show_menu
        read -p "請選擇 (1-8): " choice
        echo ""
        
        case $choice in
            1) show_hpa_status ;;
            2) show_resource_usage ;;
            3) start_load_test 10 ;;
            4) start_load_test 50 ;;
            5) start_load_test 100 ;;
            6) watch_hpa ;;
            7) stop_load ;;
            8) echo -e "${GREEN}👋 再見！${NC}"; exit 0 ;;
            *) echo -e "${RED}無效選擇${NC}" ;;
        esac
        
        echo ""
        read -p "按 Enter 繼續..."
    done
}

main

#!/bin/bash
# ============================================================
# 滾動更新與回滾練習腳本
# ============================================================
#
# 這個腳本幫助你練習：
# 1. 滾動更新 (Rolling Update)
# 2. 查看更新狀態
# 3. 回滾 (Rollback)
# 4. 查看歷史版本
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
    echo "║           🔄 滾動更新與回滾練習                            ║"
    echo "╠════════════════════════════════════════════════════════════╣"
    echo "║  1) 查看當前部署狀態                                       ║"
    echo "║  2) 觸發滾動更新 (restart)                                 ║"
    echo "║  3) 查看 rollout 狀態                                      ║"
    echo "║  4) 查看部署歷史                                           ║"
    echo "║  5) 回滾到上一版本                                         ║"
    echo "║  6) 回滾到指定版本                                         ║"
    echo "║  7) 模擬失敗部署 (練習回滾)                                ║"
    echo "║  8) 暫停/恢復 rollout                                      ║"
    echo "║  9) 離開                                                   ║"
    echo "╚════════════════════════════════════════════════════════════╝"
    echo -e "${NC}"
}

select_deployment() {
    echo -e "${YELLOW}選擇要操作的 Deployment:${NC}"
    echo "1) user-service"
    echo "2) product-service"
    echo "3) order-service"
    echo "4) 全部"
    read -p "請選擇 (1-4): " choice
    
    case $choice in
        1) echo "user-service" ;;
        2) echo "product-service" ;;
        3) echo "order-service" ;;
        4) echo "all" ;;
        *) echo "user-service" ;;
    esac
}

# 1. 查看當前部署狀態
show_status() {
    echo -e "${BLUE}📊 當前部署狀態:${NC}"
    echo ""
    kubectl get deployments -n $NAMESPACE -o wide
    echo ""
    echo -e "${BLUE}📦 Pod 狀態:${NC}"
    kubectl get pods -n $NAMESPACE -o wide
    echo ""
    echo -e "${BLUE}🔄 ReplicaSet 狀態:${NC}"
    kubectl get rs -n $NAMESPACE
}

# 2. 觸發滾動更新
trigger_rollout() {
    DEPLOYMENT=$(select_deployment)
    
    if [ "$DEPLOYMENT" == "all" ]; then
        echo -e "${YELLOW}🔄 重啟所有 deployments...${NC}"
        kubectl rollout restart deployment -n $NAMESPACE
    else
        echo -e "${YELLOW}🔄 重啟 $DEPLOYMENT...${NC}"
        kubectl rollout restart deployment/$DEPLOYMENT -n $NAMESPACE
    fi
    
    echo -e "${GREEN}✅ 滾動更新已觸發${NC}"
    echo ""
    echo -e "${CYAN}使用以下命令查看進度:${NC}"
    echo "kubectl rollout status deployment/$DEPLOYMENT -n $NAMESPACE"
}

# 3. 查看 rollout 狀態
show_rollout_status() {
    DEPLOYMENT=$(select_deployment)
    
    if [ "$DEPLOYMENT" == "all" ]; then
        for d in user-service product-service order-service; do
            echo -e "${BLUE}📊 $d:${NC}"
            kubectl rollout status deployment/$d -n $NAMESPACE --timeout=10s || true
            echo ""
        done
    else
        echo -e "${BLUE}📊 $DEPLOYMENT rollout 狀態:${NC}"
        kubectl rollout status deployment/$DEPLOYMENT -n $NAMESPACE
    fi
}

# 4. 查看部署歷史
show_history() {
    DEPLOYMENT=$(select_deployment)
    
    if [ "$DEPLOYMENT" == "all" ]; then
        for d in user-service product-service order-service; do
            echo -e "${BLUE}📜 $d 歷史:${NC}"
            kubectl rollout history deployment/$d -n $NAMESPACE
            echo ""
        done
    else
        echo -e "${BLUE}📜 $DEPLOYMENT 部署歷史:${NC}"
        kubectl rollout history deployment/$DEPLOYMENT -n $NAMESPACE
        echo ""
        echo -e "${CYAN}查看特定版本詳情:${NC}"
        echo "kubectl rollout history deployment/$DEPLOYMENT -n $NAMESPACE --revision=N"
    fi
}

# 5. 回滾到上一版本
rollback_previous() {
    DEPLOYMENT=$(select_deployment)
    
    if [ "$DEPLOYMENT" == "all" ]; then
        echo -e "${YELLOW}⏪ 回滾所有 deployments...${NC}"
        for d in user-service product-service order-service; do
            kubectl rollout undo deployment/$d -n $NAMESPACE
        done
    else
        echo -e "${YELLOW}⏪ 回滾 $DEPLOYMENT...${NC}"
        kubectl rollout undo deployment/$DEPLOYMENT -n $NAMESPACE
    fi
    
    echo -e "${GREEN}✅ 回滾完成${NC}"
}

# 6. 回滾到指定版本
rollback_to_revision() {
    DEPLOYMENT=$(select_deployment)
    
    if [ "$DEPLOYMENT" == "all" ]; then
        echo -e "${RED}❌ 請選擇單一 deployment 來指定版本${NC}"
        return
    fi
    
    echo -e "${BLUE}📜 $DEPLOYMENT 歷史:${NC}"
    kubectl rollout history deployment/$DEPLOYMENT -n $NAMESPACE
    echo ""
    read -p "請輸入要回滾的版本號 (revision): " revision
    
    echo -e "${YELLOW}⏪ 回滾 $DEPLOYMENT 到版本 $revision...${NC}"
    kubectl rollout undo deployment/$DEPLOYMENT -n $NAMESPACE --to-revision=$revision
    echo -e "${GREEN}✅ 回滾完成${NC}"
}

# 7. 模擬失敗部署
simulate_failure() {
    DEPLOYMENT=$(select_deployment)
    
    if [ "$DEPLOYMENT" == "all" ]; then
        DEPLOYMENT="user-service"
    fi
    
    echo -e "${RED}⚠️  警告: 這會暫時讓 $DEPLOYMENT 無法啟動${NC}"
    read -p "確定要繼續嗎? (y/n): " confirm
    
    if [ "$confirm" != "y" ]; then
        echo "已取消"
        return
    fi
    
    echo -e "${YELLOW}🔧 將 $DEPLOYMENT 的 image 改成不存在的版本...${NC}"
    kubectl set image deployment/$DEPLOYMENT $DEPLOYMENT=$DEPLOYMENT:broken-version -n $NAMESPACE
    
    echo ""
    echo -e "${CYAN}觀察失敗的 rollout:${NC}"
    echo "kubectl rollout status deployment/$DEPLOYMENT -n $NAMESPACE"
    echo "kubectl get pods -n $NAMESPACE -w"
    echo ""
    echo -e "${CYAN}使用以下命令回滾:${NC}"
    echo "kubectl rollout undo deployment/$DEPLOYMENT -n $NAMESPACE"
}

# 8. 暫停/恢復 rollout
pause_resume() {
    DEPLOYMENT=$(select_deployment)
    
    if [ "$DEPLOYMENT" == "all" ]; then
        DEPLOYMENT="user-service"
    fi
    
    echo "1) 暫停 rollout"
    echo "2) 恢復 rollout"
    read -p "請選擇: " action
    
    case $action in
        1)
            echo -e "${YELLOW}⏸️  暫停 $DEPLOYMENT...${NC}"
            kubectl rollout pause deployment/$DEPLOYMENT -n $NAMESPACE
            echo -e "${GREEN}✅ 已暫停${NC}"
            ;;
        2)
            echo -e "${YELLOW}▶️  恢復 $DEPLOYMENT...${NC}"
            kubectl rollout resume deployment/$DEPLOYMENT -n $NAMESPACE
            echo -e "${GREEN}✅ 已恢復${NC}"
            ;;
        *)
            echo "無效選擇"
            ;;
    esac
}

# 主迴圈
main() {
    while true; do
        show_menu
        read -p "請選擇 (1-9): " choice
        echo ""
        
        case $choice in
            1) show_status ;;
            2) trigger_rollout ;;
            3) show_rollout_status ;;
            4) show_history ;;
            5) rollback_previous ;;
            6) rollback_to_revision ;;
            7) simulate_failure ;;
            8) pause_resume ;;
            9) echo -e "${GREEN}👋 再見！${NC}"; exit 0 ;;
            *) echo -e "${RED}無效選擇${NC}" ;;
        esac
        
        echo ""
        read -p "按 Enter 繼續..."
    done
}

main

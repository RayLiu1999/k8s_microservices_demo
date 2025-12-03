"""
Order Service - 訂單微服務

這個服務負責：
- 訂單創建和管理
- 訂單狀態追蹤
- 與其他服務整合（User、Product）

業界實踐重點：
1. 訂單服務是核心服務，需要高可用
2. 創建訂單需要調用多個服務（分散式事務）
3. 使用 Saga 模式處理失敗情況
4. 訂單狀態機管理
"""

import os
import uuid
from datetime import datetime
from typing import Optional, List
from enum import Enum

from fastapi import FastAPI, HTTPException, status
from pydantic import BaseModel, Field
import httpx
import redis

# ============================================================
# 應用程式配置
# ============================================================

app = FastAPI(
    title="Order Service",
    description="訂單管理微服務",
    version="1.0.0"
)

SERVICE_NAME = os.getenv("SERVICE_NAME", "order-service")
SERVICE_PORT = int(os.getenv("SERVICE_PORT", "8003"))
REDIS_HOST = os.getenv("REDIS_HOST", "localhost")
REDIS_PORT = int(os.getenv("REDIS_PORT", "6379"))

# 其他服務的 URL（在 K8s 中通過 Service 名稱訪問）
USER_SERVICE_URL = os.getenv("USER_SERVICE_URL", "http://user-service:8001")
PRODUCT_SERVICE_URL = os.getenv("PRODUCT_SERVICE_URL", "http://product-service:8002")

# ============================================================
# 資料模型
# ============================================================

class OrderStatus(str, Enum):
    """
    訂單狀態（狀態機）
    
    業界常見的訂單狀態流程：
    PENDING -> CONFIRMED -> PROCESSING -> SHIPPED -> DELIVERED
                        -> CANCELLED
    """
    PENDING = "pending"          # 待確認
    CONFIRMED = "confirmed"      # 已確認
    PROCESSING = "processing"    # 處理中
    SHIPPED = "shipped"          # 已發貨
    DELIVERED = "delivered"      # 已送達
    CANCELLED = "cancelled"      # 已取消

class OrderItem(BaseModel):
    """訂單項目"""
    product_id: str
    quantity: int = Field(..., gt=0)
    price: Optional[float] = None  # 從 Product Service 獲取

class OrderCreate(BaseModel):
    """訂單創建請求"""
    user_id: str
    items: List[OrderItem]
    shipping_address: str = Field(..., min_length=10)

class OrderResponse(BaseModel):
    """訂單響應"""
    id: str
    user_id: str
    items: List[dict]
    total_amount: float
    status: str
    shipping_address: str
    created_at: str
    updated_at: str

class OrderStatusUpdate(BaseModel):
    """訂單狀態更新"""
    status: OrderStatus

class HealthResponse(BaseModel):
    """健康檢查響應"""
    status: str
    service: str
    timestamp: str
    orders_count: int
    dependencies: dict

# ============================================================
# 模擬資料庫
# ============================================================

orders_db: dict[str, dict] = {
    "order-001": {
        "id": "order-001",
        "user_id": "user-001",
        "items": [
            {"product_id": "prod-001", "quantity": 1, "price": 1999.99},
            {"product_id": "prod-003", "quantity": 2, "price": 29.99}
        ],
        "total_amount": 2059.97,
        "status": "confirmed",
        "shipping_address": "台北市信義區信義路五段7號",
        "created_at": "2024-01-15T10:30:00Z",
        "updated_at": "2024-01-15T10:35:00Z"
    }
}

# ============================================================
# Redis 連接
# ============================================================

def get_redis_client() -> Optional[redis.Redis]:
    """獲取 Redis 連接"""
    try:
        client = redis.Redis(
            host=REDIS_HOST,
            port=REDIS_PORT,
            decode_responses=True,
            socket_timeout=2
        )
        client.ping()
        return client
    except Exception:
        return None

# ============================================================
# 服務間通信
# ============================================================

async def verify_user(user_id: str) -> bool:
    """驗證用戶是否存在"""
    try:
        async with httpx.AsyncClient(timeout=5.0) as client:
            response = await client.get(f"{USER_SERVICE_URL}/users/{user_id}")
            return response.status_code == 200
    except httpx.RequestError:
        return False

async def get_product_info(product_id: str) -> Optional[dict]:
    """獲取產品資訊"""
    try:
        async with httpx.AsyncClient(timeout=5.0) as client:
            response = await client.get(f"{PRODUCT_SERVICE_URL}/products/{product_id}")
            if response.status_code == 200:
                return response.json()
    except httpx.RequestError:
        pass
    return None

async def update_product_stock(product_id: str, quantity: int) -> bool:
    """更新產品庫存"""
    try:
        async with httpx.AsyncClient(timeout=5.0) as client:
            response = await client.post(
                f"{PRODUCT_SERVICE_URL}/products/{product_id}/stock",
                json={"quantity": -quantity}  # 負數表示減少
            )
            return response.status_code == 200
    except httpx.RequestError:
        return False

async def check_dependencies() -> dict:
    """檢查依賴服務狀態"""
    results = {"user_service": False, "product_service": False, "redis": False}
    
    try:
        async with httpx.AsyncClient(timeout=2.0) as client:
            # 檢查 User Service
            try:
                response = await client.get(f"{USER_SERVICE_URL}/health")
                results["user_service"] = response.status_code == 200
            except:
                pass
            
            # 檢查 Product Service
            try:
                response = await client.get(f"{PRODUCT_SERVICE_URL}/health")
                results["product_service"] = response.status_code == 200
            except:
                pass
    except:
        pass
    
    # 檢查 Redis
    results["redis"] = get_redis_client() is not None
    
    return results

# ============================================================
# API 端點
# ============================================================

@app.get("/", tags=["Root"])
async def root():
    """服務根端點"""
    return {
        "service": SERVICE_NAME,
        "message": "Welcome to Order Service",
        "docs": "/docs"
    }

@app.get("/health", response_model=HealthResponse, tags=["Health"])
async def health_check():
    """健康檢查端點"""
    dependencies = await check_dependencies()
    
    return HealthResponse(
        status="healthy",
        service=SERVICE_NAME,
        timestamp=datetime.utcnow().isoformat(),
        orders_count=len(orders_db),
        dependencies=dependencies
    )

@app.get("/ready", tags=["Health"])
async def readiness_check():
    """就緒檢查端點"""
    return {"status": "ready"}

@app.post("/orders", response_model=OrderResponse, status_code=status.HTTP_201_CREATED, tags=["Orders"])
async def create_order(order: OrderCreate):
    """
    創建訂單
    
    這是一個複雜的操作，涉及多個微服務：
    1. 驗證用戶存在（User Service）
    2. 驗證產品存在且有庫存（Product Service）
    3. 計算總金額
    4. 扣減庫存（Product Service）
    5. 創建訂單
    
    業界實踐：使用 Saga 模式處理分散式事務
    """
    
    # Step 1: 驗證用戶（調用 User Service）
    user_valid = await verify_user(order.user_id)
    if not user_valid:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"User {order.user_id} not found or User Service unavailable"
        )
    
    # Step 2: 驗證產品並獲取價格
    order_items = []
    total_amount = 0.0
    
    for item in order.items:
        product = await get_product_info(item.product_id)
        if not product:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail=f"Product {item.product_id} not found"
            )
        
        if product["stock"] < item.quantity:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail=f"Insufficient stock for product {item.product_id}"
            )
        
        item_price = product["price"]
        order_items.append({
            "product_id": item.product_id,
            "product_name": product["name"],
            "quantity": item.quantity,
            "price": item_price,
            "subtotal": item_price * item.quantity
        })
        total_amount += item_price * item.quantity
    
    # Step 3: 扣減庫存（這裡應該使用 Saga 來處理回滾）
    for item in order.items:
        success = await update_product_stock(item.product_id, item.quantity)
        if not success:
            # 在實際專案中，這裡需要回滾之前的庫存變更
            raise HTTPException(
                status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                detail=f"Failed to update stock for product {item.product_id}"
            )
    
    # Step 4: 創建訂單
    order_id = f"order-{uuid.uuid4().hex[:8]}"
    now = datetime.utcnow().isoformat()
    
    new_order = {
        "id": order_id,
        "user_id": order.user_id,
        "items": order_items,
        "total_amount": round(total_amount, 2),
        "status": OrderStatus.PENDING.value,
        "shipping_address": order.shipping_address,
        "created_at": now,
        "updated_at": now
    }
    
    orders_db[order_id] = new_order
    
    # 發送訂單創建事件
    redis_client = get_redis_client()
    if redis_client:
        redis_client.publish("order_events", f"order_created:{order_id}")
    
    return OrderResponse(**new_order)

@app.get("/orders", response_model=List[OrderResponse], tags=["Orders"])
async def list_orders(
    user_id: Optional[str] = None,
    status: Optional[OrderStatus] = None
):
    """獲取訂單列表"""
    orders = list(orders_db.values())
    
    if user_id:
        orders = [o for o in orders if o["user_id"] == user_id]
    
    if status:
        orders = [o for o in orders if o["status"] == status.value]
    
    return [OrderResponse(**o) for o in orders]

@app.get("/orders/{order_id}", response_model=OrderResponse, tags=["Orders"])
async def get_order(order_id: str):
    """獲取特定訂單"""
    if order_id not in orders_db:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"Order {order_id} not found"
        )
    
    return OrderResponse(**orders_db[order_id])

@app.get("/orders/user/{user_id}", response_model=List[OrderResponse], tags=["Orders"])
async def get_user_orders(user_id: str):
    """
    獲取用戶的所有訂單
    
    這個端點會被 User Service 調用
    """
    orders = [o for o in orders_db.values() if o["user_id"] == user_id]
    return [OrderResponse(**o) for o in orders]

@app.patch("/orders/{order_id}/status", response_model=OrderResponse, tags=["Orders"])
async def update_order_status(order_id: str, status_update: OrderStatusUpdate):
    """
    更新訂單狀態
    
    業界實踐：狀態機驗證
    - 只允許合法的狀態轉換
    - 記錄狀態變更歷史
    """
    if order_id not in orders_db:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"Order {order_id} not found"
        )
    
    order = orders_db[order_id]
    current_status = order["status"]
    new_status = status_update.status.value
    
    # 狀態轉換驗證
    valid_transitions = {
        "pending": ["confirmed", "cancelled"],
        "confirmed": ["processing", "cancelled"],
        "processing": ["shipped", "cancelled"],
        "shipped": ["delivered"],
        "delivered": [],
        "cancelled": []
    }
    
    if new_status not in valid_transitions.get(current_status, []):
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Invalid status transition from {current_status} to {new_status}"
        )
    
    order["status"] = new_status
    order["updated_at"] = datetime.utcnow().isoformat()
    
    # 發送狀態變更事件
    redis_client = get_redis_client()
    if redis_client:
        redis_client.publish("order_events", f"order_status_changed:{order_id}:{new_status}")
    
    return OrderResponse(**order)

@app.post("/orders/{order_id}/cancel", response_model=OrderResponse, tags=["Orders"])
async def cancel_order(order_id: str):
    """
    取消訂單
    
    需要回滾庫存（補償事務）
    """
    if order_id not in orders_db:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"Order {order_id} not found"
        )
    
    order = orders_db[order_id]
    
    if order["status"] in ["shipped", "delivered", "cancelled"]:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Cannot cancel order with status {order['status']}"
        )
    
    # 回滾庫存（補償事務）
    for item in order["items"]:
        # 增加庫存（正數）
        await update_product_stock(item["product_id"], -item["quantity"])
    
    order["status"] = OrderStatus.CANCELLED.value
    order["updated_at"] = datetime.utcnow().isoformat()
    
    return OrderResponse(**order)

# ============================================================
# 統計 API
# ============================================================

@app.get("/stats", tags=["Statistics"])
async def get_statistics():
    """獲取訂單統計"""
    total_orders = len(orders_db)
    total_revenue = sum(o["total_amount"] for o in orders_db.values())
    
    status_counts = {}
    for order in orders_db.values():
        status = order["status"]
        status_counts[status] = status_counts.get(status, 0) + 1
    
    return {
        "total_orders": total_orders,
        "total_revenue": round(total_revenue, 2),
        "orders_by_status": status_counts,
        "average_order_value": round(total_revenue / total_orders, 2) if total_orders > 0 else 0
    }

# ============================================================
# 啟動服務
# ============================================================

if __name__ == "__main__":
    import uvicorn
    print(f"🚀 Starting {SERVICE_NAME} on port {SERVICE_PORT}")
    uvicorn.run(app, host="0.0.0.0", port=SERVICE_PORT)

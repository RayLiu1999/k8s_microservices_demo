"""
Product Service - 產品微服務

這個服務負責：
- 產品目錄管理
- 庫存管理
- 產品搜索

業界實踐重點：
1. 產品服務通常是讀多寫少，適合使用快取
2. 庫存管理需要考慮併發（這裡簡化處理）
3. 產品資料可能需要 Elasticsearch 來支持搜索
"""

import os
import uuid
from datetime import datetime
from typing import Optional, List
from decimal import Decimal

from fastapi import FastAPI, HTTPException, status, Query
from pydantic import BaseModel, Field
import redis

# ============================================================
# 應用程式配置
# ============================================================

app = FastAPI(
    title="Product Service",
    description="產品管理微服務",
    version="1.0.0"
)

SERVICE_NAME = os.getenv("SERVICE_NAME", "product-service")
SERVICE_PORT = int(os.getenv("SERVICE_PORT", "8002"))
REDIS_HOST = os.getenv("REDIS_HOST", "localhost")
REDIS_PORT = int(os.getenv("REDIS_PORT", "6379"))

# ============================================================
# 資料模型
# ============================================================

class ProductCreate(BaseModel):
    """產品創建請求"""
    name: str = Field(..., min_length=1, max_length=200)
    description: str = Field(default="")
    price: float = Field(..., gt=0)
    stock: int = Field(..., ge=0)
    category: str = Field(default="general")

class ProductUpdate(BaseModel):
    """產品更新請求"""
    name: Optional[str] = None
    description: Optional[str] = None
    price: Optional[float] = None
    stock: Optional[int] = None
    category: Optional[str] = None

class ProductResponse(BaseModel):
    """產品響應"""
    id: str
    name: str
    description: str
    price: float
    stock: int
    category: str
    created_at: str
    updated_at: str
    is_available: bool

class StockUpdate(BaseModel):
    """庫存更新請求"""
    quantity: int  # 正數增加，負數減少

class HealthResponse(BaseModel):
    """健康檢查響應"""
    status: str
    service: str
    timestamp: str
    products_count: int
    redis_connected: bool

# ============================================================
# 模擬資料庫
# ============================================================

products_db: dict[str, dict] = {
    "prod-001": {
        "id": "prod-001",
        "name": "MacBook Pro 14",
        "description": "Apple M3 Pro 晶片，18GB 記憶體",
        "price": 1999.99,
        "stock": 50,
        "category": "electronics",
        "created_at": "2024-01-01T00:00:00Z",
        "updated_at": "2024-01-01T00:00:00Z",
        "is_available": True
    },
    "prod-002": {
        "id": "prod-002",
        "name": "iPhone 15 Pro",
        "description": "A17 Pro 晶片，256GB",
        "price": 999.99,
        "stock": 100,
        "category": "electronics",
        "created_at": "2024-01-01T00:00:00Z",
        "updated_at": "2024-01-01T00:00:00Z",
        "is_available": True
    },
    "prod-003": {
        "id": "prod-003",
        "name": "Python 程式設計入門",
        "description": "從零開始學 Python",
        "price": 29.99,
        "stock": 200,
        "category": "books",
        "created_at": "2024-01-01T00:00:00Z",
        "updated_at": "2024-01-01T00:00:00Z",
        "is_available": True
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

def cache_product(product_id: str, product_data: dict):
    """快取產品資料（業界常見做法）"""
    redis_client = get_redis_client()
    if redis_client:
        import json
        redis_client.setex(
            f"product:{product_id}",
            300,  # 5 分鐘過期
            json.dumps(product_data)
        )

def get_cached_product(product_id: str) -> Optional[dict]:
    """從快取獲取產品"""
    redis_client = get_redis_client()
    if redis_client:
        import json
        cached = redis_client.get(f"product:{product_id}")
        if cached:
            return json.loads(cached)
    return None

# ============================================================
# API 端點
# ============================================================

@app.get("/", tags=["Root"])
async def root():
    """服務根端點"""
    return {
        "service": SERVICE_NAME,
        "message": "Welcome to Product Service",
        "docs": "/docs"
    }

@app.get("/health", response_model=HealthResponse, tags=["Health"])
async def health_check():
    """健康檢查端點"""
    return HealthResponse(
        status="healthy",
        service=SERVICE_NAME,
        timestamp=datetime.utcnow().isoformat(),
        products_count=len(products_db),
        redis_connected=get_redis_client() is not None
    )

@app.get("/ready", tags=["Health"])
async def readiness_check():
    """就緒檢查端點"""
    return {"status": "ready"}

@app.post("/products", response_model=ProductResponse, status_code=status.HTTP_201_CREATED, tags=["Products"])
async def create_product(product: ProductCreate):
    """創建新產品"""
    product_id = f"prod-{uuid.uuid4().hex[:8]}"
    now = datetime.utcnow().isoformat()
    
    new_product = {
        "id": product_id,
        "name": product.name,
        "description": product.description,
        "price": product.price,
        "stock": product.stock,
        "category": product.category,
        "created_at": now,
        "updated_at": now,
        "is_available": product.stock > 0
    }
    
    products_db[product_id] = new_product
    cache_product(product_id, new_product)
    
    return ProductResponse(**new_product)

@app.get("/products", response_model=List[ProductResponse], tags=["Products"])
async def list_products(
    category: Optional[str] = Query(None, description="按類別篩選"),
    min_price: Optional[float] = Query(None, ge=0, description="最低價格"),
    max_price: Optional[float] = Query(None, ge=0, description="最高價格"),
    in_stock: Optional[bool] = Query(None, description="只顯示有庫存的產品")
):
    """
    獲取產品列表
    
    支持多種過濾條件，這是 API 設計的最佳實踐
    """
    products = list(products_db.values())
    
    if category:
        products = [p for p in products if p["category"] == category]
    
    if min_price is not None:
        products = [p for p in products if p["price"] >= min_price]
    
    if max_price is not None:
        products = [p for p in products if p["price"] <= max_price]
    
    if in_stock is not None:
        if in_stock:
            products = [p for p in products if p["stock"] > 0]
        else:
            products = [p for p in products if p["stock"] == 0]
    
    return [ProductResponse(**p) for p in products]

@app.get("/products/{product_id}", response_model=ProductResponse, tags=["Products"])
async def get_product(product_id: str):
    """
    獲取特定產品
    
    這個端點會被 Order Service 調用來驗證產品
    """
    # 先檢查快取
    cached = get_cached_product(product_id)
    if cached:
        return ProductResponse(**cached)
    
    if product_id not in products_db:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"Product {product_id} not found"
        )
    
    product = products_db[product_id]
    cache_product(product_id, product)
    
    return ProductResponse(**product)

@app.patch("/products/{product_id}", response_model=ProductResponse, tags=["Products"])
async def update_product(product_id: str, update: ProductUpdate):
    """更新產品資訊"""
    if product_id not in products_db:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"Product {product_id} not found"
        )
    
    product = products_db[product_id]
    update_data = update.model_dump(exclude_unset=True)
    
    for field, value in update_data.items():
        product[field] = value
    
    product["updated_at"] = datetime.utcnow().isoformat()
    product["is_available"] = product["stock"] > 0
    
    # 清除快取
    redis_client = get_redis_client()
    if redis_client:
        redis_client.delete(f"product:{product_id}")
    
    return ProductResponse(**product)

@app.post("/products/{product_id}/stock", response_model=ProductResponse, tags=["Inventory"])
async def update_stock(product_id: str, stock_update: StockUpdate):
    """
    更新庫存
    
    這個端點會被 Order Service 調用來扣減庫存
    
    業界實踐：
    - 應該使用分散式鎖來處理併發
    - 或使用資料庫的樂觀鎖/悲觀鎖
    - 考慮使用訊息隊列來非同步處理
    """
    if product_id not in products_db:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"Product {product_id} not found"
        )
    
    product = products_db[product_id]
    new_stock = product["stock"] + stock_update.quantity
    
    if new_stock < 0:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Insufficient stock. Available: {product['stock']}, Requested: {-stock_update.quantity}"
        )
    
    product["stock"] = new_stock
    product["updated_at"] = datetime.utcnow().isoformat()
    product["is_available"] = new_stock > 0
    
    # 發送庫存變更事件
    redis_client = get_redis_client()
    if redis_client:
        redis_client.publish("inventory_events", f"stock_updated:{product_id}:{new_stock}")
        redis_client.delete(f"product:{product_id}")
    
    return ProductResponse(**product)

@app.delete("/products/{product_id}", status_code=status.HTTP_204_NO_CONTENT, tags=["Products"])
async def delete_product(product_id: str):
    """刪除產品"""
    if product_id not in products_db:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"Product {product_id} not found"
        )
    
    del products_db[product_id]
    
    redis_client = get_redis_client()
    if redis_client:
        redis_client.delete(f"product:{product_id}")

@app.get("/categories", tags=["Categories"])
async def list_categories():
    """獲取所有產品類別"""
    categories = set(p["category"] for p in products_db.values())
    return {"categories": sorted(list(categories))}

# ============================================================
# 內部 API（供其他微服務調用）
# ============================================================

@app.post("/internal/validate-products", tags=["Internal"])
async def validate_products(product_ids: List[str]):
    """
    驗證產品是否存在且有庫存
    
    這是內部 API，供 Order Service 在創建訂單時調用
    """
    results = {}
    for product_id in product_ids:
        if product_id in products_db:
            product = products_db[product_id]
            results[product_id] = {
                "exists": True,
                "in_stock": product["stock"] > 0,
                "price": product["price"],
                "stock": product["stock"]
            }
        else:
            results[product_id] = {
                "exists": False,
                "in_stock": False,
                "price": 0,
                "stock": 0
            }
    
    return results

# ============================================================
# 啟動服務
# ============================================================

if __name__ == "__main__":
    import uvicorn
    print(f"🚀 Starting {SERVICE_NAME} on port {SERVICE_PORT}")
    uvicorn.run(app, host="0.0.0.0", port=SERVICE_PORT)

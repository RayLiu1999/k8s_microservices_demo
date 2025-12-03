"""
User Service - 用戶微服務

這個服務負責：
- 用戶註冊和登入
- 用戶資訊管理
- 用戶認證

業界實踐重點：
1. 每個微服務有自己獨立的資料庫（這裡用記憶體模擬）
2. 服務之間通過 API 通信，不直接共享資料庫
3. 使用健康檢查端點讓 K8s 監控服務狀態
"""

import os
import uuid
from datetime import datetime
from typing import Optional

from fastapi import FastAPI, HTTPException, status
from pydantic import BaseModel, EmailStr
import httpx
import redis

# ============================================================
# 應用程式配置
# ============================================================

app = FastAPI(
    title="User Service",
    description="用戶管理微服務",
    version="1.0.0"
)

# 從環境變數讀取配置（K8s ConfigMap/Secret 注入）
SERVICE_NAME = os.getenv("SERVICE_NAME", "user-service")
SERVICE_PORT = int(os.getenv("SERVICE_PORT", "8001"))
REDIS_HOST = os.getenv("REDIS_HOST", "localhost")
REDIS_PORT = int(os.getenv("REDIS_PORT", "6379"))
DEBUG = os.getenv("DEBUG", "false").lower() == "true"

# ============================================================
# 資料模型（Pydantic Models）
# ============================================================

class UserCreate(BaseModel):
    """用戶創建請求"""
    username: str
    email: str
    password: str

class UserResponse(BaseModel):
    """用戶響應"""
    id: str
    username: str
    email: str
    created_at: str
    is_active: bool

class UserLogin(BaseModel):
    """用戶登入請求"""
    username: str
    password: str

class HealthResponse(BaseModel):
    """健康檢查響應"""
    status: str
    service: str
    timestamp: str
    version: str
    redis_connected: bool

# ============================================================
# 模擬資料庫（實際專案會使用 PostgreSQL 等）
# ============================================================

# 記憶體資料庫（模擬）
users_db: dict[str, dict] = {
    "user-001": {
        "id": "user-001",
        "username": "demo_user",
        "email": "demo@example.com",
        "password": "hashed_password_123",  # 實際應該用 bcrypt
        "created_at": "2024-01-01T00:00:00Z",
        "is_active": True
    }
}

# ============================================================
# Redis 連接（用於快取和服務間通信）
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
    except Exception as e:
        print(f"⚠️ Redis 連接失敗: {e}")
        return None

# ============================================================
# API 端點
# ============================================================

@app.get("/", tags=["Root"])
async def root():
    """服務根端點"""
    return {
        "service": SERVICE_NAME,
        "message": "Welcome to User Service",
        "docs": "/docs"
    }

@app.get("/health", response_model=HealthResponse, tags=["Health"])
async def health_check():
    """
    健康檢查端點
    
    K8s 會定期調用這個端點來確認服務是否健康：
    - livenessProbe: 檢查服務是否活著
    - readinessProbe: 檢查服務是否準備好接收流量
    """
    redis_client = get_redis_client()
    
    return HealthResponse(
        status="healthy",
        service=SERVICE_NAME,
        timestamp=datetime.utcnow().isoformat(),
        version="1.0.0",
        redis_connected=redis_client is not None
    )

@app.get("/ready", tags=["Health"])
async def readiness_check():
    """
    就緒檢查端點
    
    用於 K8s readinessProbe，確認服務已準備好接收請求
    """
    return {"status": "ready"}

@app.post("/users", response_model=UserResponse, status_code=status.HTTP_201_CREATED, tags=["Users"])
async def create_user(user: UserCreate):
    """
    創建新用戶
    
    業界實踐：
    - 密碼應該使用 bcrypt 加密
    - 應該檢查 email 是否已存在
    - 可能需要發送驗證郵件
    """
    # 檢查用戶名是否已存在
    for existing_user in users_db.values():
        if existing_user["username"] == user.username:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Username already exists"
            )
    
    user_id = f"user-{uuid.uuid4().hex[:8]}"
    new_user = {
        "id": user_id,
        "username": user.username,
        "email": user.email,
        "password": f"hashed_{user.password}",  # 實際應該用 bcrypt
        "created_at": datetime.utcnow().isoformat(),
        "is_active": True
    }
    
    users_db[user_id] = new_user
    
    # 發送事件到 Redis（事件驅動架構）
    redis_client = get_redis_client()
    if redis_client:
        redis_client.publish("user_events", f"user_created:{user_id}")
    
    return UserResponse(**{k: v for k, v in new_user.items() if k != "password"})

@app.get("/users", response_model=list[UserResponse], tags=["Users"])
async def list_users():
    """獲取所有用戶列表"""
    return [
        UserResponse(**{k: v for k, v in user.items() if k != "password"})
        for user in users_db.values()
    ]

@app.get("/users/{user_id}", response_model=UserResponse, tags=["Users"])
async def get_user(user_id: str):
    """
    獲取特定用戶
    
    這個端點會被其他微服務調用（如 Order Service）
    """
    if user_id not in users_db:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"User {user_id} not found"
        )
    
    user = users_db[user_id]
    return UserResponse(**{k: v for k, v in user.items() if k != "password"})

@app.post("/users/login", tags=["Auth"])
async def login(credentials: UserLogin):
    """
    用戶登入
    
    業界實踐：
    - 返回 JWT Token
    - 記錄登入日誌
    - 可能需要雙因素認證
    """
    for user in users_db.values():
        if user["username"] == credentials.username:
            # 簡化的密碼驗證（實際應該用 bcrypt）
            if user["password"] == f"hashed_{credentials.password}":
                return {
                    "message": "Login successful",
                    "user_id": user["id"],
                    "token": f"fake_jwt_token_{user['id']}"  # 實際應該用 JWT
                }
    
    raise HTTPException(
        status_code=status.HTTP_401_UNAUTHORIZED,
        detail="Invalid credentials"
    )

@app.delete("/users/{user_id}", status_code=status.HTTP_204_NO_CONTENT, tags=["Users"])
async def delete_user(user_id: str):
    """刪除用戶"""
    if user_id not in users_db:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"User {user_id} not found"
        )
    
    del users_db[user_id]
    
    # 發送用戶刪除事件
    redis_client = get_redis_client()
    if redis_client:
        redis_client.publish("user_events", f"user_deleted:{user_id}")

# ============================================================
# 服務間通信示例
# ============================================================

@app.get("/users/{user_id}/orders", tags=["Integration"])
async def get_user_orders(user_id: str):
    """
    獲取用戶的訂單（調用 Order Service）
    
    這展示了微服務之間如何通信：
    - 使用 K8s Service DNS: http://order-service:8003
    - 在 K8s 中，服務可以通過服務名稱直接訪問
    """
    if user_id not in users_db:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"User {user_id} not found"
        )
    
    # 調用 Order Service
    order_service_url = os.getenv("ORDER_SERVICE_URL", "http://order-service:8003")
    
    try:
        async with httpx.AsyncClient(timeout=5.0) as client:
            response = await client.get(f"{order_service_url}/orders/user/{user_id}")
            if response.status_code == 200:
                return response.json()
            else:
                return {"orders": [], "message": "No orders found"}
    except httpx.RequestError as e:
        # 服務不可用時的降級處理
        return {
            "orders": [],
            "message": f"Order service unavailable: {str(e)}",
            "fallback": True
        }

# ============================================================
# 啟動服務
# ============================================================

if __name__ == "__main__":
    import uvicorn
    print(f"🚀 Starting {SERVICE_NAME} on port {SERVICE_PORT}")
    uvicorn.run(app, host="0.0.0.0", port=SERVICE_PORT)

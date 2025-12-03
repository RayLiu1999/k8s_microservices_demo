# 微服務基礎概念

## 什麼是微服務？

微服務是一種軟體架構風格，將應用程式拆分為一組小型、獨立的服務，每個服務：
- 運行在自己的進程中
- 圍繞特定業務能力構建
- 可以獨立部署
- 通過輕量級協議（通常是 HTTP）通信

## 單體架構 vs 微服務架構

### 單體架構（Monolithic）
```
┌─────────────────────────────────────┐
│           單體應用程式                │
│  ┌─────────────────────────────┐    │
│  │      用戶模組                 │    │
│  ├─────────────────────────────┤    │
│  │      產品模組                 │    │
│  ├─────────────────────────────┤    │
│  │      訂單模組                 │    │
│  ├─────────────────────────────┤    │
│  │      共用資料庫               │    │
│  └─────────────────────────────┘    │
└─────────────────────────────────────┘
```

**優點：**
- 開發簡單
- 部署簡單
- 測試容易

**缺點：**
- 難以擴展
- 技術棧綁定
- 更新風險大
- 團隊協作困難

### 微服務架構
```
┌────────────┐  ┌────────────┐  ┌────────────┐
│ User       │  │ Product    │  │ Order      │
│ Service    │  │ Service    │  │ Service    │
│            │  │            │  │            │
│ ┌────────┐ │  │ ┌────────┐ │  │ ┌────────┐ │
│ │User DB │ │  │ │Prod DB │ │  │ │Order DB│ │
│ └────────┘ │  │ └────────┘ │  │ └────────┘ │
└────────────┘  └────────────┘  └────────────┘
       │               │               │
       └───────────────┼───────────────┘
                       │
                 API Gateway
```

**優點：**
- 獨立部署
- 技術多樣性
- 容錯性
- 可擴展性

**缺點：**
- 分散式系統複雜性
- 網路延遲
- 資料一致性挑戰
- 運維複雜

## 微服務設計原則

### 1. 單一職責原則（SRP）
每個服務只做一件事，並且做好。

```python
# ❌ 不好的設計：一個服務做太多事
class MegaService:
    def create_user(self): pass
    def process_order(self): pass
    def send_email(self): pass
    def generate_report(self): pass

# ✅ 好的設計：每個服務職責明確
class UserService:
    def create_user(self): pass
    def get_user(self): pass

class OrderService:
    def create_order(self): pass
    def get_order(self): pass
```

### 2. 服務自治
每個服務擁有自己的資料存儲，不直接存取其他服務的資料庫。

```python
# ❌ 不好：直接存取其他服務的資料庫
def create_order(user_id, product_id):
    # 直接查詢 User 資料庫
    user = user_db.query(user_id)  # 違反服務邊界!
    
# ✅ 好：通過 API 獲取資料
async def create_order(user_id, product_id):
    # 調用 User Service API
    user = await http_client.get(f"{USER_SERVICE}/users/{user_id}")
```

### 3. 去中心化數據管理
每個服務管理自己的數據。

### 4. 設計失敗
微服務必須為失敗而設計：
- 服務降級（Graceful Degradation）
- 斷路器模式（Circuit Breaker）
- 重試機制
- 超時設定

```python
# 服務降級示例
async def get_user_with_orders(user_id: str):
    user = await get_user(user_id)
    
    try:
        orders = await get_user_orders(user_id, timeout=5.0)
    except ServiceUnavailableError:
        # 降級：返回空訂單列表，而不是報錯
        orders = []
        
    return {"user": user, "orders": orders}
```

## 服務間通信

### 同步通信（HTTP/REST）
```
User Service ──HTTP GET──> Product Service
              <───JSON────
```

**優點：**
- 簡單直觀
- 易於調試

**缺點：**
- 服務耦合
- 級聯故障風險

### 異步通信（Message Queue）
```
Order Service ──Message──> [Queue] ──> Notification Service
                                   ──> Inventory Service
```

**優點：**
- 服務解耦
- 提高可用性
- 流量削峰

**缺點：**
- 複雜度增加
- 最終一致性

## 本專案的微服務

### User Service（用戶服務）
- 用戶註冊/登入
- 用戶資訊管理
- 端口：8001

### Product Service（產品服務）
- 產品目錄管理
- 庫存管理
- 端口：8002

### Order Service（訂單服務）
- 訂單創建和管理
- 調用其他服務完成業務
- 端口：8003

## 實戰練習

### 練習 1：理解服務邊界
查看 `services/order_service/app.py` 中的 `create_order` 函數，觀察它如何：
1. 調用 User Service 驗證用戶
2. 調用 Product Service 驗證產品和庫存
3. 創建訂單

### 練習 2：服務發現
在 K8s 中，服務可以通過 Service 名稱直接訪問：
```python
USER_SERVICE_URL = "http://user-service:8001"
```

這是因為 K8s 的 DNS 服務自動解析服務名稱。

### 練習 3：觀察服務通信
1. 部署服務到 K8s
2. 使用 `kubectl logs` 觀察服務日誌
3. 創建一個訂單，觀察服務間的調用流程

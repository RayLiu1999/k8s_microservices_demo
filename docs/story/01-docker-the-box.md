# 🐳 第一章：Docker - 把服務裝進箱子

> 上一章，小明把快樂購拆成了三個微服務。
> 但他發現：部署這三個服務到不同伺服器，簡直是惡夢！
> 這一章，我們來看 Docker 如何解決這個問題。

---

## 😫 小明的痛苦

小明要把服務部署到三台伺服器：

```
伺服器 A（Ubuntu）：
$ apt install python3.11
$ pip install fastapi uvicorn redis...
錯誤：版本衝突！

伺服器 B（CentOS）：
$ yum install python3
$ pip install fastapi
錯誤：找不到套件！

伺服器 C（Amazon Linux）：
$ 又是不同的安裝方式...
```

每台伺服器的作業系統不同、設定不同、Python 版本不同...

小明花了三天還沒搞定。

---

## 💡 Docker 的概念：貨櫃運輸

想像一下國際貨運：

```
以前的運輸（沒有貨櫃）：
┌──────────────────────────────────────────────────────────────┐
│  🍎 蘋果要冷藏     🛋️ 沙發要防水     📺 電視要防震         │
│                                                               │
│  每種貨物都要特別處理，船公司頭很痛                           │
└──────────────────────────────────────────────────────────────┘

現在的運輸（有貨櫃）：
┌──────────────────────────────────────────────────────────────┐
│  ┌─────────┐   ┌─────────┐   ┌─────────┐                    │
│  │ 🍎 冷藏 │   │ 🛋️ 防水 │   │ 📺 防震 │   ← 標準化貨櫃     │
│  │  貨櫃   │   │  貨櫃   │   │  貨櫃   │                    │
│  └─────────┘   └─────────┘   └─────────┘                    │
│                                                               │
│  船只要能裝貨櫃就好！貨櫃裡面怎麼處理是出貨方的事             │
└──────────────────────────────────────────────────────────────┘
```

**Docker 就是軟體界的貨櫃系統！**

---

## 📦 Docker 的核心概念

```
┌─────────────────────────────────────────────────────────────────┐
│                        Docker 世界觀                            │
├─────────────────────────────────────────────────────────────────┤
│                                                                  │
│   Dockerfile          Image              Container              │
│   (設計圖)            (貨櫃模板)          (實際貨櫃)             │
│                                                                  │
│   ┌─────────┐        ┌─────────┐        ┌─────────┐            │
│   │  📝     │  建造   │  📦     │  啟動   │  🚢     │            │
│   │ 安裝步驟 │ ─────▶ │ 打包好的 │ ─────▶ │ 運行中的 │            │
│   │ 環境設定 │        │  應用   │        │  服務   │            │
│   └─────────┘        └─────────┘        └─────────┘            │
│                            │                                    │
│                            │ 可以複製無數個                      │
│                            ▼                                    │
│                      ┌─────────┐                                │
│                      │  🚢     │                                │
│                      │Container│                                │
│                      └─────────┘                                │
│                                                                  │
└─────────────────────────────────────────────────────────────────┘
```

用生活例子來比喻：

| Docker 術語 | 生活比喻 | 說明 |
|------------|---------|------|
| **Dockerfile** | 食譜 | 告訴你怎麼做這道菜 |
| **Image** | 冷凍食品 | 做好的菜，冷凍保存，隨時可以加熱 |
| **Container** | 上桌的菜 | 正在被吃的那盤菜 |

---

## 📝 看看我們的 Dockerfile

打開 `services/user_service/Dockerfile`：

```dockerfile
# 第一步：選擇基底
# 就像做菜要先選鍋子，我們選擇 Python 3.11 的環境
FROM python:3.11-slim

# 第二步：設定工作目錄
# 告訴 Docker：接下來的操作都在 /app 資料夾進行
WORKDIR /app

# 第三步：複製食材
# 先複製 requirements.txt（需要安裝的套件清單）
COPY requirements.txt .

# 第四步：安裝相依套件
# 就像備料，把需要的食材都準備好
RUN pip install --no-cache-dir -r requirements.txt

# 第五步：複製程式碼
# 把主廚的食譜（我們的程式碼）複製進來
COPY app.py .

# 第六步：設定對外開放的埠
# 告訴大家：這道菜要從 8001 號窗口出餐
EXPOSE 8001

# 第七步：啟動指令
# 開始營業！運行我們的服務
CMD ["uvicorn", "app:app", "--host", "0.0.0.0", "--port", "8001"]
```

每一行都有特定用途，就像食譜的每個步驟：

```
FROM     → 選鍋子（基底環境）
WORKDIR  → 選擇料理台位置
COPY     → 把食材放到料理台
RUN      → 執行準備動作（安裝套件）
EXPOSE   → 標示出餐口
CMD      → 開始烹飪！
```

---

## 🏭 建立 Image（打包成冷凍食品）

小明執行這個指令：

```bash
docker build -t user-service:v1 .
```

這句話的意思是：

```
docker build        ← 請 Docker 建立 Image
-t user-service:v1  ← 取名叫 user-service，版本是 v1
.                   ← Dockerfile 在當前目錄
```

Docker 會按照 Dockerfile 的步驟，一步一步建立 Image：

```
Step 1/7 : FROM python:3.11-slim
 ✓ 下載 Python 3.11 環境

Step 2/7 : WORKDIR /app
 ✓ 建立工作目錄

Step 3/7 : COPY requirements.txt .
 ✓ 複製套件清單

Step 4/7 : RUN pip install...
 ✓ 安裝 FastAPI, Redis 等套件

Step 5/7 : COPY app.py .
 ✓ 複製程式碼

Step 6/7 : EXPOSE 8001
 ✓ 標記開放埠

Step 7/7 : CMD [...]
 ✓ 設定啟動指令

Successfully built abc123
Successfully tagged user-service:v1
```

現在，`user-service:v1` 這個 Image 就像冷凍水餃，隨時可以下鍋！

---

## 🚀 啟動 Container（開始運行）

```bash
docker run -d -p 8001:8001 user-service:v1
```

這句話的意思是：

```
docker run           ← 啟動一個 Container
-d                   ← 在背景運行（不佔用終端機）
-p 8001:8001         ← 把電腦的 8001 埠對應到 Container 的 8001 埠
user-service:v1      ← 使用這個 Image
```

現在打開瀏覽器，訪問 `http://localhost:8001`，你的服務就在運行了！

---

## 🎭 Docker 的神奇之處

現在，無論在哪台電腦：

```
Mac：    docker run user-service:v1  ← 一樣的指令
Windows：docker run user-service:v1  ← 一樣的指令
Linux：  docker run user-service:v1  ← 一樣的指令
雲端：   docker run user-service:v1  ← 一樣的指令
```

**全部都能運行！因為環境都包在 Image 裡面了。**

這就像冷凍水餃：
- 不管你在家裡、公司、還是露營
- 只要有鍋子和火（Docker 引擎）
- 水餃吃起來都一樣

---

## 🎼 Docker Compose：管理多個服務

小明現在有三個服務，每次都要打三個指令太麻煩了。

Docker Compose 可以一次管理所有服務！

打開專案根目錄的 `docker-compose.yml`：

```yaml
version: '3.8'

services:
  # 用戶服務
  user-service:
    build: ./services/user_service  # 用這個目錄的 Dockerfile 建立
    ports:
      - "8001:8001"                  # 對外開放 8001 埠
    environment:                      # 環境變數
      - REDIS_HOST=redis
    depends_on:                       # 要先啟動 redis
      - redis

  # 商品服務
  product-service:
    build: ./services/product_service
    ports:
      - "8002:8002"
    depends_on:
      - redis

  # 訂單服務  
  order-service:
    build: ./services/order_service
    ports:
      - "8003:8003"
    depends_on:
      - user-service
      - product-service

  # Redis 資料庫
  redis:
    image: redis:7-alpine           # 直接用官方 Image
    ports:
      - "6379:6379"
```

現在，只要一個指令：

```bash
docker-compose up -d
```

**四個服務全部啟動！**

```
Creating network "microservices_default"
Creating redis          ... done
Creating user-service   ... done
Creating product-service ... done
Creating order-service  ... done
```

---

## 🌐 服務之間怎麼溝通？

在 Docker Compose 裡，服務可以用**名字**互相呼叫：

```
┌─────────────────────────────────────────────────────────────┐
│                   Docker 內部網路                            │
│                                                              │
│   ┌──────────────┐      http://user-service:8001            │
│   │ order-service │ ─────────────────────────────────────▶   │
│   └──────────────┘                                          │
│          │                  ┌──────────────┐                │
│          │                  │ user-service │                │
│          │                  └──────────────┘                │
│          │                                                   │
│          │          http://product-service:8002             │
│          └─────────────────────────────────────────────▶    │
│                             ┌────────────────┐              │
│                             │ product-service │              │
│                             └────────────────┘              │
│                                                              │
└─────────────────────────────────────────────────────────────┘
```

在程式碼中，我們這樣設定：

```python
# order_service/app.py
USER_SERVICE_URL = os.getenv("USER_SERVICE_URL", "http://user-service:8001")
```

Docker Compose 會自動處理內部 DNS，讓 `user-service` 這個名字可以被解析！

---

## 🗂️ 專案中的 Docker 相關檔案

```
k8s_microservices_demo/
│
├── docker-compose.yml          ← 一鍵啟動所有服務
│
├── docker/
│   └── Dockerfile.base         ← 共用的基底 Image（優化用）
│
└── services/
    ├── user_service/
    │   └── Dockerfile          ← User Service 的打包設計圖
    │
    ├── product_service/
    │   └── Dockerfile          ← Product Service 的打包設計圖
    │
    └── order_service/
        └── Dockerfile          ← Order Service 的打包設計圖
```

---

## ❓ 但是，新的問題又來了...

Docker 解決了「環境不一致」的問題，但小明發現：

```
問題 1：雙11訂單暴增，我需要啟動 10 個 order-service，怎麼辦？
問題 2：某個 Container 掛了，誰來自動重啟它？
問題 3：我有 100 台伺服器，怎麼決定 Container 要放在哪一台？
問題 4：服務更新時，怎麼做到「零停機」？
問題 5：怎麼監控這麼多 Container 的狀態？
```

Docker 就像是製造貨櫃的工廠，但你需要一個**港口管理系統**來調度這些貨櫃。

這個港口管理系統，就叫做 **Kubernetes**！

---

## 📚 下一章預告

在下一章，我們會講述：

> 小明的快樂購越來越紅，他需要一個「總指揮」來管理成百上千的 Container。
> Kubernetes 將成為他的救星！

---

## 🎯 本章重點回顧

| 概念 | 比喻 | 用途 |
|------|------|------|
| **Dockerfile** | 食譜 | 描述怎麼建立環境 |
| **Image** | 冷凍食品 | 打包好的應用，可以無限複製 |
| **Container** | 正在運行的菜 | Image 的運行實例 |
| **Docker Compose** | 套餐組合 | 一次管理多個服務 |

**Docker 解決的問題：**
- ✅ 環境不一致
- ✅ 部署複雜
- ✅ 相依套件衝突

**Docker 沒解決的問題：**
- ❌ 大規模調度
- ❌ 自動擴展
- ❌ 故障自癒
- ❌ 服務發現

這些，就是 Kubernetes 的工作！

---

← [上一章：微服務的誕生](./00-prologue.md) | [下一章：Kubernetes - 港口總指揮](./02-kubernetes-the-captain.md) →

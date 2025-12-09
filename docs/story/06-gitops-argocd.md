# 🚀 第六章：GitOps 與 ArgoCD

> 小明的團隊擴大了，現在有 5 個工程師。
> 但每次部署都要有人手動執行 kubectl 指令。
> 「如果有人按錯了怎麼辦？」
> 這一章，我們來看如何讓 Git 自動管理部署！

---

## 😰 手動部署的問題

```
週五下午 4:30，要部署新版本：

工程師 A：「我來部署 production」
工程師 A：kubectl apply -f deployment.yaml
工程師 A：「咦，怎麼用到 staging 的設定？」
工程師 A：「糟了，production 掛了！」

工程師 B：「我剛剛也部署了一些東西」
工程師 A：「什麼？你部署了什麼？」
工程師 B：「我忘了改什麼了...」

工程師 C：「現在 production 的設定是什麼？」
所有人：「不知道...」

週五晚上 10:00，終於修好...
```

**問題總結：**
1. ❌ 不知道誰部署了什麼
2. ❌ 不知道現在的設定是什麼
3. ❌ 沒有審核流程
4. ❌ 難以回溯

---

## 💡 GitOps 的核心思想

GitOps 的概念很簡單：

```
┌─────────────────────────────────────────────────────────────────┐
│                     GitOps 核心原則                              │
├─────────────────────────────────────────────────────────────────┤
│                                                                  │
│   「Git 是唯一的真理來源」                                      │
│   (Git as the Single Source of Truth)                           │
│                                                                  │
│                                                                  │
│   Git Repository              Kubernetes Cluster                │
│   (期望狀態)                  (實際狀態)                         │
│                                                                  │
│   ┌─────────────┐             ┌─────────────┐                  │
│   │             │   同步      │             │                  │
│   │ deployment: │ ─────────▶ │ 4 個 Pod   │                  │
│   │   replicas: │             │ 運行中      │                  │
│   │     4       │             │             │                  │
│   │             │             │             │                  │
│   └─────────────┘             └─────────────┘                  │
│                                                                  │
│   規則：                                                        │
│   1. 所有設定都存在 Git                                        │
│   2. 任何改變都要透過 Git（PR/MR）                             │
│   3. 自動化工具負責同步 Git → K8s                              │
│   4. 不允許直接手動改 K8s                                      │
│                                                                  │
└─────────────────────────────────────────────────────────────────┘
```

**用生活例子來比喻：**

```
傳統方式（手動部署）：
────────────────────
廚師想做什麼菜就做什麼菜
沒有菜單，客人不知道有什麼
其他廚師不知道今天有什麼菜

GitOps 方式：
────────────
菜單就是「真理」
廚師只能做菜單上的菜
改菜要先改菜單，經過主廚審核
任何人都可以看菜單知道有什麼菜
```

---

## 🔄 GitOps 工作流程

```
┌─────────────────────────────────────────────────────────────────┐
│                    GitOps 工作流程                               │
├─────────────────────────────────────────────────────────────────┤
│                                                                  │
│   開發者                                                        │
│     │                                                           │
│     │ 1. 修改 YAML                                              │
│     ▼                                                           │
│   ┌─────────────┐                                              │
│   │   Git PR    │ ← 2. 提交 Pull Request                       │
│   └──────┬──────┘                                              │
│          │                                                      │
│          │ 3. Code Review + 審核                                │
│          ▼                                                      │
│   ┌─────────────┐                                              │
│   │   合併到    │                                              │
│   │   main      │                                              │
│   └──────┬──────┘                                              │
│          │                                                      │
│          │ 4. ArgoCD 偵測到變更                                 │
│          ▼                                                      │
│   ┌─────────────┐                                              │
│   │   ArgoCD    │ ← 5. 自動同步到 K8s                          │
│   └──────┬──────┘                                              │
│          │                                                      │
│          ▼                                                      │
│   ┌─────────────┐                                              │
│   │ Kubernetes  │ ← 6. 新設定生效                              │
│   │   Cluster   │                                              │
│   └─────────────┘                                              │
│                                                                  │
│   整個過程：可追蹤、可審核、可回滾                             │
│                                                                  │
└─────────────────────────────────────────────────────────────────┘
```

---

## 🐙 ArgoCD 是什麼？

ArgoCD 是最流行的 GitOps 工具之一：

```
┌─────────────────────────────────────────────────────────────────┐
│                      ArgoCD 架構                                 │
├─────────────────────────────────────────────────────────────────┤
│                                                                  │
│                        ┌──────────────┐                         │
│                        │   ArgoCD     │                         │
│                        │   Server     │                         │
│                        └──────┬───────┘                         │
│                               │                                  │
│              ┌────────────────┼────────────────┐                │
│              │                │                │                │
│              ▼                ▼                ▼                │
│        ┌──────────┐    ┌──────────┐    ┌──────────┐            │
│        │ Repo     │    │ App      │    │ API      │            │
│        │ Server   │    │Controller│    │ Server   │            │
│        │          │    │          │    │          │            │
│        │ 監控 Git │    │ 同步到   │    │ UI/CLI   │            │
│        │ 變更     │    │ K8s      │    │ 介面     │            │
│        └──────────┘    └──────────┘    └──────────┘            │
│              │                │                                 │
│              ▼                ▼                                 │
│        ┌──────────┐    ┌──────────────────────────┐            │
│        │   Git    │    │     Kubernetes          │            │
│        │   Repo   │    │     Cluster             │            │
│        └──────────┘    └──────────────────────────┘            │
│                                                                  │
└─────────────────────────────────────────────────────────────────┘
```

**ArgoCD 的主要功能：**

| 功能 | 說明 |
|------|------|
| **自動同步** | 偵測 Git 變更，自動部署到 K8s |
| **狀態視覺化** | 用 UI 看到所有 App 的狀態 |
| **回滾** | 一鍵回滾到之前的版本 |
| **健康檢查** | 知道每個資源是否健康 |
| **多集群** | 管理多個 K8s 集群 |

---

## 📝 設定 ArgoCD Application

ArgoCD 用 `Application` 來定義要同步的專案：

```yaml
# k8s/argocd/application.yaml

apiVersion: argoproj.io/v1alpha1
kind: Application
metadata:
  name: microservices           # Application 名稱
  namespace: argocd
spec:
  project: default
  
  # 來源：從哪個 Git repo 讀取
  source:
    repoURL: https://github.com/your-username/k8s_microservices_demo.git
    targetRevision: main        # 使用 main 分支
    path: k8s                   # 讀取 k8s/ 資料夾
    
  # 目標：同步到哪個 K8s 集群
  destination:
    server: https://kubernetes.default.svc
    namespace: microservices
    
  # 同步策略
  syncPolicy:
    automated:                  # 自動同步
      prune: true              # 自動刪除多餘資源
      selfHeal: true           # 自動修復偏差
    syncOptions:
    - CreateNamespace=true     # 自動建立 namespace
```

**這段設定的意思是：**

```
「ArgoCD 先生，請幫我：

  1. 監控這個 Git repo 的 main 分支
  2. 讀取裡面 k8s/ 資料夾的 YAML
  3. 自動同步到 microservices namespace
  4. 如果 Git 和 K8s 不一樣，自動修正
  5. 如果 K8s 有多餘的東西，自動刪除

  謝謝！」
```

---

## 🖥️ ArgoCD UI 介面

打開 http://argocd.local，你會看到：

```
┌─────────────────────────────────────────────────────────────────┐
│                      ArgoCD Dashboard                           │
├─────────────────────────────────────────────────────────────────┤
│                                                                  │
│  Applications                                                   │
│  ─────────────                                                  │
│                                                                  │
│  ┌─────────────────────────────────────────────────────────────┐│
│  │  📦 microservices                           ✓ Synced        ││
│  │                                             ♥ Healthy       ││
│  │  Source: github.com/.../k8s_microservices_demo              ││
│  │  Path: k8s/                                                 ││
│  │  Target: microservices namespace                            ││
│  │                                                             ││
│  │  Resources:                                                 ││
│  │  ├── Deployment/user-service    ✓ Healthy   (2/2)          ││
│  │  ├── Deployment/product-service ✓ Healthy   (2/2)          ││
│  │  ├── Deployment/order-service   ✓ Healthy   (2/2)          ││
│  │  ├── Service/user-service       ✓ Synced                   ││
│  │  ├── Service/product-service    ✓ Synced                   ││
│  │  └── Service/order-service      ✓ Synced                   ││
│  │                                                             ││
│  │  [Sync] [Refresh] [Details] [Rollback]                      ││
│  └─────────────────────────────────────────────────────────────┘│
│                                                                  │
└─────────────────────────────────────────────────────────────────┘
```

**視覺化的資源樹：**

```
                    microservices (Application)
                              │
            ┌─────────────────┼─────────────────┐
            │                 │                 │
            ▼                 ▼                 ▼
      user-service      product-service    order-service
      (Deployment)       (Deployment)       (Deployment)
            │                 │                 │
            ▼                 ▼                 ▼
      ┌─────────┐       ┌─────────┐       ┌─────────┐
      │ ReplicaSet │     │ ReplicaSet │     │ ReplicaSet │
      └────┬────┘       └────┬────┘       └────┬────┘
           │                 │                 │
      ┌────┴────┐       ┌────┴────┐       ┌────┴────┐
      │    │    │       │    │    │       │    │    │
      ▼    ▼    ▼       ▼    ▼    ▼       ▼    ▼    ▼
    Pod  Pod  Pod     Pod  Pod  Pod     Pod  Pod  Pod
    
所有資源的狀態一目瞭然！
```

---

## 🔄 ArgoCD 的同步狀態

ArgoCD 會比較 Git 和 K8s 的狀態：

```
┌─────────────────────────────────────────────────────────────────┐
│                    同步狀態說明                                  │
├─────────────────────────────────────────────────────────────────┤
│                                                                  │
│   Synced（已同步）                                              │
│   ─────────────────                                             │
│   ┌─────────┐     ┌─────────┐                                  │
│   │  Git    │ === │   K8s   │                                  │
│   │replicas:│     │ 2 Pods  │    ✓ 一致                       │
│   │   2     │     │         │                                  │
│   └─────────┘     └─────────┘                                  │
│                                                                  │
│   OutOfSync（不同步）                                           │
│   ─────────────────                                             │
│   ┌─────────┐     ┌─────────┐                                  │
│   │  Git    │ !== │   K8s   │                                  │
│   │replicas:│     │ 2 Pods  │    ✗ 不一致                      │
│   │   3     │     │         │    需要同步！                    │
│   └─────────┘     └─────────┘                                  │
│                                                                  │
│   OutOfSync 的原因：                                            │
│   1. Git 有新的變更，還沒同步到 K8s                            │
│   2. 有人直接用 kubectl 改了 K8s（不應該！）                   │
│   3. 有資源需要被刪除                                          │
│                                                                  │
└─────────────────────────────────────────────────────────────────┘
```

---

## 🎬 GitOps 工作流程實例

**情境：小明要把 order-service 從 2 個 Pod 增加到 4 個**

```
傳統方式：
─────────
小明：「我要改 production」
小明：ssh production-server
小明：kubectl edit deployment order-service
小明：「改好了...吧？」
同事：「你改了什麼？」
小明：「呃...」


GitOps 方式：
─────────────

Step 1: 小明修改本地的 YAML
────────────────────────────
$ vim k8s/deployments/order-service.yaml
# 把 replicas: 2 改成 replicas: 4


Step 2: 提交 Pull Request
────────────────────────────
$ git add k8s/deployments/order-service.yaml
$ git commit -m "Scale order-service to 4 replicas for Black Friday"
$ git push origin feature/scale-order-service
→ 在 GitHub 開 PR


Step 3: Code Review
────────────────────────────
同事 A：「看起來合理，但 4 個夠嗎？」
小明：「我算過了，雙 11 流量大概需要 4 個」
同事 B：「Approved ✓」


Step 4: 合併 PR
────────────────────────────
PR 被合併到 main 分支


Step 5: ArgoCD 自動部署
────────────────────────────
ArgoCD：「偵測到 main 分支有變更」
ArgoCD：「同步中...」
ArgoCD：「order-service 從 2 個 Pod 變成 4 個」
ArgoCD：「同步完成！✓」


好處：
─────
✓ 有完整的審核流程
✓ 所有變更都有記錄
✓ 可以用 git log 看歷史
✓ 可以用 git revert 回滾
✓ 不需要手動執行 kubectl
```

---

## 🔙 用 Git 回滾

如果新版本有問題：

```bash
# 方法 1：在 ArgoCD UI 點 Rollback
# 直接在網頁上點擊，選擇之前的版本

# 方法 2：用 Git revert
git revert HEAD
git push origin main
# ArgoCD 會自動同步，回到之前的狀態

# 方法 3：用 ArgoCD CLI
argocd app rollback microservices
```

因為所有設定都在 Git，所以：

```
任何時間點的狀態 = Git 那個時間點的 commit

想回到一週前？ → git checkout 那個 commit
想知道誰改的？ → git blame
想比較差異？   → git diff
```

---

## 🗂️ 專案中的 ArgoCD 相關檔案

```
k8s/
└── argocd/
    ├── namespace.yaml       ← ArgoCD 的命名空間
    ├── application.yaml     ← 定義要同步的應用
    └── ingress.yaml         ← ArgoCD 的外部訪問設定
```

---

## 🛡️ GitOps 最佳實踐

```
┌─────────────────────────────────────────────────────────────────┐
│                    GitOps 最佳實踐                               │
├─────────────────────────────────────────────────────────────────┤
│                                                                  │
│  1️⃣  分離程式碼和設定                                          │
│     ┌────────────────┐    ┌────────────────┐                   │
│     │ App Repo       │    │ Config Repo    │                   │
│     │ (程式碼)       │    │ (K8s YAML)     │                   │
│     │                │    │                │                   │
│     │ src/           │    │ k8s/           │                   │
│     │ tests/         │    │ helm/          │                   │
│     │ Dockerfile     │    │                │                   │
│     └────────────────┘    └────────────────┘                   │
│                                                                  │
│  2️⃣  使用 Branch 區分環境                                      │
│     • main → production                                        │
│     • staging → staging                                        │
│     • develop → development                                    │
│                                                                  │
│  3️⃣  禁止直接 kubectl 修改                                     │
│     只有 ArgoCD 可以修改 K8s                                   │
│     工程師只能改 Git                                           │
│                                                                  │
│  4️⃣  強制 PR Review                                            │
│     所有 main 分支的改動都需要審核                             │
│                                                                  │
│  5️⃣  使用 Sealed Secrets                                       │
│     加密敏感資訊才能存在 Git                                   │
│                                                                  │
└─────────────────────────────────────────────────────────────────┘
```

---

## 📊 GitOps 的價值

```
沒有 GitOps：
─────────────
「Production 現在的設定是什麼？」→ 不知道
「誰改了這個設定？」          → 不知道
「為什麼要這樣改？」          → 不知道
「昨天的設定是什麼？」        → 不知道


有了 GitOps：
─────────────
「Production 現在的設定是什麼？」→ 看 main 分支
「誰改了這個設定？」          → git blame
「為什麼要這樣改？」          → 看 commit message 或 PR
「昨天的設定是什麼？」        → git log + checkout
```

---

## 🎯 本章重點回顧

| 概念 | 說明 |
|------|------|
| **GitOps** | 用 Git 作為唯一的真理來源 |
| **ArgoCD** | GitOps 工具，自動同步 Git → K8s |
| **Application** | ArgoCD 的資源，定義要同步什麼 |
| **Sync** | 讓 K8s 狀態符合 Git 的狀態 |
| **Self-Heal** | K8s 被手動修改時，自動修正回 Git 的狀態 |

**GitOps 的核心原則：**

```
1. 聲明式設定存在 Git
2. Git 是唯一的變更來源
3. 自動化同步
4. 自動化回滾
```

---

## 📚 下一章預告

我們已經建立了完整的生產環境：
- ✅ 微服務架構
- ✅ Docker 容器化
- ✅ Kubernetes 部署
- ✅ 監控告警
- ✅ 自動擴展
- ✅ 滾動更新
- ✅ GitOps 自動化

最後一章，我們來看**故障排除**：
當問題發生時，怎麼快速找到原因並解決？

---

← [上一章：滾動更新與發布策略](./05-rolling-update.md) | [下一章：故障排除實戰](./07-troubleshooting.md) →

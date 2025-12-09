# 11 - GitOps 與 ArgoCD

## 📚 本章學習目標

完成本章後，你將能夠：
- 理解 GitOps 的核心理念
- 使用 ArgoCD 管理應用程式部署
- 實現 Git 驅動的自動化部署
- 掌握同步策略和回滾操作

---

## 💡 什麼是 GitOps？

### 傳統部署 vs GitOps

```
┌─────────────────────────────────────────────────────────────────┐
│                      傳統部署方式                                │
├─────────────────────────────────────────────────────────────────┤
│                                                                  │
│   開發者                                                         │
│     │                                                            │
│     │ 1. 修改程式碼                                               │
│     ▼                                                            │
│   ┌─────┐    2. kubectl apply     ┌──────────────┐              │
│   │ Dev │ ───────────────────────▶│  K8s Cluster │              │
│   └─────┘                         └──────────────┘              │
│                                                                  │
│   問題：                                                         │
│   ❌ 誰做了什麼變更？不知道                                       │
│   ❌ 如何回滾？手動操作                                           │
│   ❌ 環境一致性？難以保證                                         │
│   ❌ 審計追蹤？沒有                                               │
│                                                                  │
└─────────────────────────────────────────────────────────────────┘

┌─────────────────────────────────────────────────────────────────┐
│                        GitOps 方式                               │
├─────────────────────────────────────────────────────────────────┤
│                                                                  │
│   開發者                                                         │
│     │                                                            │
│     │ 1. 修改配置                                                 │
│     ▼                                                            │
│   ┌─────┐     2. git push      ┌───────────┐                    │
│   │ Dev │ ────────────────────▶│    Git    │                    │
│   └─────┘                      │  (唯一的   │                    │
│                                │   真理)    │                    │
│                                └─────┬─────┘                    │
│                                      │                           │
│                                      │ 3. 自動同步               │
│                                      ▼                           │
│                              ┌───────────────┐                   │
│                              │    ArgoCD     │                   │
│                              │  (GitOps 引擎) │                   │
│                              └───────┬───────┘                   │
│                                      │                           │
│                                      │ 4. 套用變更               │
│                                      ▼                           │
│                              ┌──────────────┐                    │
│                              │  K8s Cluster │                    │
│                              └──────────────┘                    │
│                                                                  │
│   優點：                                                         │
│   ✅ Git 歷史 = 部署歷史                                         │
│   ✅ 回滾 = git revert                                           │
│   ✅ PR 審核 = 部署審核                                          │
│   ✅ 完整審計追蹤                                                │
│                                                                  │
└─────────────────────────────────────────────────────────────────┘
```

### 🎯 GitOps 核心原則

1. **聲明式配置** - 用 YAML 描述期望狀態
2. **版本控制** - 所有配置存在 Git
3. **自動同步** - Git 變更自動套用到 cluster
4. **持續協調** - 持續確保實際狀態 = 期望狀態

---

## 📐 ArgoCD 架構

```
┌─────────────────────────────────────────────────────────────────┐
│                       ArgoCD 架構                                │
├─────────────────────────────────────────────────────────────────┤
│                                                                  │
│                    ┌───────────────┐                            │
│                    │   Git Repo    │                            │
│                    │               │                            │
│                    │  k8s/         │                            │
│                    │  ├─ deploy/   │                            │
│                    │  ├─ svc/      │                            │
│                    │  └─ ingress/  │                            │
│                    └───────┬───────┘                            │
│                            │                                     │
│                            │ 監控變更                            │
│                            ▼                                     │
│   ┌─────────────────────────────────────────────────────────┐   │
│   │                     ArgoCD                               │   │
│   │  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐      │   │
│   │  │   API       │  │  Repo       │  │  Controller │      │   │
│   │  │   Server    │  │  Server     │  │             │      │   │
│   │  │             │  │             │  │ 比較期望    │      │   │
│   │  │  UI/CLI     │  │ 拉取 Git   │  │ vs 實際狀態 │      │   │
│   │  └─────────────┘  └─────────────┘  └──────┬──────┘      │   │
│   │                                           │              │   │
│   └───────────────────────────────────────────┼──────────────┘   │
│                                               │                  │
│                                               │ 同步             │
│                                               ▼                  │
│                                      ┌──────────────┐           │
│                                      │  K8s Cluster │           │
│                                      └──────────────┘           │
│                                                                  │
└─────────────────────────────────────────────────────────────────┘
```

---

## 🔧 動手練習

### 練習 1：訪問 ArgoCD UI

```bash
# 獲取初始密碼
kubectl -n argocd get secret argocd-initial-admin-secret \
  -o jsonpath="{.data.password}" | base64 -d

# 開啟 UI
open http://argocd.local

# 登入
# Username: admin
# Password: (上面獲取的密碼)
```

### 練習 2：安裝 ArgoCD CLI

```bash
# macOS
brew install argocd

# 登入
argocd login argocd.local --insecure

# 列出應用程式
argocd app list
```

---

## 📌 Application 配置

### 基本 Application

```yaml
# k8s/argocd/application.yaml
apiVersion: argoproj.io/v1alpha1
kind: Application
metadata:
  name: microservices
  namespace: argocd
spec:
  # 專案（權限隔離）
  project: default
  
  # 來源：Git 倉庫
  source:
    repoURL: https://github.com/YOUR_USERNAME/k8s_microservices_demo.git
    targetRevision: HEAD        # 分支/tag/commit
    path: k8s                   # 配置所在目錄
  
  # 目標：K8s cluster
  destination:
    server: https://kubernetes.default.svc
    namespace: microservices
  
  # 同步策略
  syncPolicy:
    automated:
      prune: true              # 自動刪除不在 Git 中的資源
      selfHeal: true           # 自動修復 drift
    syncOptions:
      - CreateNamespace=true   # 自動創建 namespace
```

### 💡 關鍵參數說明

| 參數 | 說明 |
|------|------|
| `repoURL` | Git 倉庫 URL |
| `targetRevision` | 分支、tag 或 commit SHA |
| `path` | YAML 配置所在目錄 |
| `prune` | 刪除 Git 中不存在的資源 |
| `selfHeal` | 當有人手動修改 cluster 時自動還原 |

---

## 🔧 核心操作

### 練習 3：創建 Application

```bash
# 方法 1：使用 CLI
argocd app create microservices \
  --repo https://github.com/YOUR_USERNAME/k8s_microservices_demo.git \
  --path k8s \
  --dest-server https://kubernetes.default.svc \
  --dest-namespace microservices

# 方法 2：使用 YAML
kubectl apply -f k8s/argocd/application.yaml
```

### 練習 4：同步操作

```bash
# 手動同步
argocd app sync microservices

# 查看同步狀態
argocd app get microservices

# 查看同步歷史
argocd app history microservices
```

### 練習 5：回滾操作

```bash
# 查看歷史
argocd app history microservices

# 回滾到指定版本
argocd app rollback microservices <REVISION_ID>

# 或者在 Git 中 revert，然後同步
git revert HEAD
git push
argocd app sync microservices
```

---

## 📊 同步狀態

### 狀態說明

```
┌─────────────────────────────────────────────────────────────────┐
│                     ArgoCD 狀態                                  │
├─────────────────────────────────────────────────────────────────┤
│                                                                  │
│   Sync Status（同步狀態）                                        │
│   ─────────────────────                                         │
│   ✅ Synced      - Git 和 Cluster 一致                          │
│   ⚠️  OutOfSync  - 有差異，需要同步                              │
│   ❓ Unknown     - 無法判斷                                      │
│                                                                  │
│   Health Status（健康狀態）                                      │
│   ─────────────────────                                         │
│   💚 Healthy     - 所有資源健康                                  │
│   💛 Progressing - 資源正在變更中                                │
│   💔 Degraded    - 資源不健康                                    │
│   ❓ Unknown     - 無法判斷                                      │
│   💭 Missing     - 資源不存在                                    │
│                                                                  │
└─────────────────────────────────────────────────────────────────┘
```

### 在 UI 中查看

1. 開啟 ArgoCD UI
2. 點擊應用程式卡片
3. 查看資源樹狀圖
4. 點擊個別資源查看詳情

---

## 🔄 自動同步 vs 手動同步

### 自動同步（推薦生產環境）

```yaml
syncPolicy:
  automated:
    prune: true
    selfHeal: true
  syncOptions:
    - CreateNamespace=true
```

**特點：**
- Git push 後自動部署
- 自動刪除多餘資源
- 自動修復手動變更

### 手動同步（適合測試/審核）

```yaml
syncPolicy:
  # 沒有 automated 區塊
  syncOptions:
    - CreateNamespace=true
```

**特點：**
- 需要手動觸發同步
- 適合需要審核的環境
- 可以在 UI 中先 diff 再同步

---

## 🎯 GitOps 工作流程

### 完整流程範例

```
┌─────────────────────────────────────────────────────────────────┐
│                    GitOps 完整流程                               │
├─────────────────────────────────────────────────────────────────┤
│                                                                  │
│  1. 開發者提交變更                                               │
│     ─────────────────                                            │
│     $ vim k8s/deployments/user-service.yaml                     │
│     # 修改 replicas: 2 → 3                                      │
│     $ git add .                                                  │
│     $ git commit -m "Scale user-service to 3 replicas"          │
│     $ git push                                                   │
│                                                                  │
│                         │                                        │
│                         ▼                                        │
│                                                                  │
│  2. PR 審核（可選）                                              │
│     ─────────────────                                            │
│     - 團隊成員 review                                            │
│     - CI 執行檢查                                                │
│     - 合併到 main                                                │
│                                                                  │
│                         │                                        │
│                         ▼                                        │
│                                                                  │
│  3. ArgoCD 偵測變更                                              │
│     ─────────────────                                            │
│     - 每 3 分鐘輪詢 Git（預設）                                  │
│     - 或使用 Webhook 即時通知                                    │
│                                                                  │
│                         │                                        │
│                         ▼                                        │
│                                                                  │
│  4. 自動/手動同步                                                │
│     ─────────────────                                            │
│     - 比較期望 vs 實際                                          │
│     - 套用變更                                                   │
│     - 等待 Healthy                                               │
│                                                                  │
│                         │                                        │
│                         ▼                                        │
│                                                                  │
│  5. 驗證部署                                                     │
│     ─────────────────                                            │
│     - 檢查 Pod 狀態                                              │
│     - 監控指標                                                   │
│     - 若有問題，git revert                                       │
│                                                                  │
└─────────────────────────────────────────────────────────────────┘
```

---

## 🔧 進階練習

### 練習 6：模擬 Drift 和 Self-Heal

```bash
# 1. 確認自動同步已啟用
argocd app get microservices

# 2. 手動修改 cluster（模擬 drift）
kubectl scale deployment/user-service --replicas=5 -n microservices

# 3. 觀察 ArgoCD 自動還原
# 在 UI 中看到 OutOfSync → Synced
# replicas 會自動恢復成 Git 中的值
```

### 練習 7：使用 App of Apps 模式

```yaml
# 一個 Application 管理多個 Applications
apiVersion: argoproj.io/v1alpha1
kind: Application
metadata:
  name: apps
  namespace: argocd
spec:
  project: default
  source:
    repoURL: https://github.com/YOUR_USERNAME/k8s_microservices_demo.git
    path: k8s/argocd/apps      # 這裡放多個 Application YAML
    targetRevision: HEAD
  destination:
    server: https://kubernetes.default.svc
    namespace: argocd
  syncPolicy:
    automated:
      prune: true
      selfHeal: true
```

---

## 📌 生產環境最佳實踐

### 1. 分環境管理

```
k8s/
├── base/           # 共用配置
├── overlays/
│   ├── dev/        # 開發環境
│   ├── staging/    # 測試環境
│   └── prod/       # 生產環境
```

### 2. 敏感資訊管理

```yaml
# 使用 Sealed Secrets 或 SOPS
# 不要把明文 Secret 放在 Git！

apiVersion: bitnami.com/v1alpha1
kind: SealedSecret
metadata:
  name: my-secret
spec:
  encryptedData:
    password: AgBy8BF...（加密後的值）
```

### 3. 多 Cluster 管理

```bash
# 添加其他 cluster
argocd cluster add <context-name>

# 查看所有 cluster
argocd cluster list
```

---

## ⚠️ 常見問題

### 問題 1：同步失敗

```bash
# 查看同步詳情
argocd app get microservices --show-operation

# 查看事件
kubectl get events -n microservices
```

### 問題 2：無法連接 Git

```bash
# 檢查 repo 連線
argocd repo list

# 重新添加 repo（如果需要驗證）
argocd repo add https://github.com/... --username xxx --password xxx
```

### 問題 3：資源無法刪除

```bash
# 可能有 finalizer 阻止刪除
kubectl get <resource> -o yaml | grep finalizers

# 移除 finalizer（謹慎使用）
kubectl patch <resource> -p '{"metadata":{"finalizers":null}}'
```

---

## ✅ 本章檢查清單

- [ ] 理解 GitOps 的核心理念
- [ ] 能訪問 ArgoCD UI 和 CLI
- [ ] 能創建 Application
- [ ] 能執行同步和回滾
- [ ] 理解自動同步和 selfHeal

---

## 📚 延伸閱讀

- 下一章：[12-故障排除與維運](./12-troubleshooting.md)
- 相關配置：`k8s/argocd/`
- ArgoCD 官方文檔：https://argo-cd.readthedocs.io/

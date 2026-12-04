# 備份清單 — tokenClash 合併前 Berriz 來源原始備份

任務：CHASING-BERRIZ-COMPLIANCE-B（R-BERRIZ-02）
備份時間：2026-12-04（UTC 約 11:00 前後，以檔案寫入時間為準）
來源倉庫：laicheukwan/chasing-app（唯讀 clone：`~/workspace/research/chasing-res-001-004/chasing-app/`）
基線：research/data-sources `251288befe3539c089db911806de8da8cb001ae9`；比對基準 `origin/main` = `21fc59a255c227e25b87bcf6309c1b48e8a6d543`

## 合併前最後一個版本（tokenClash 生效前）

合併前最後一個 `data/events.json` 提交：**`92b852c0a61f0447d81df507760da406c9e8fdbb`**
（2026-11-30 16:08:28Z，`chore: 更新共享行程 2026-11-30T16:08:28Z`；亦為 `4b935be` 的父提交）

| 檔案 | 來源 | Git blob SHA | SHA-256 | 內容摘要 |
|---|---|---|---|---|
| `events.json` | `92b852c:data/events.json` | `0f60a69c0bf65906f61d9c7a1387d3f9fcd81401` | `e30665ce72f21c4e8e024215264456d6031666fb6fc225ba826bc551acfd7f3f` | 147 筆，`updatedAt` 2026-11-30T16:08:28.386Z；含唯一合併前 Berriz 自動事件 `auto-berriz-2884` |
| `curated-events.json` | `92b852c:data/curated-events.json` | `0352a173f874254fb1057153a741aafcf6c64576` | `1ee65fdafbf81758a639a63bc06df1bc337a8517ff9a27ee858aff473e3809e9` | 146 筆，`updatedAt` 2026-11-30T15:34:59Z；Berriz 連結條目 105 筆（Batch 1 35 + Batch 2 70） |

## 合併後首次版本（對照用，非備份主體）

首個含 tokenClash 的 `data/events.json` 提交：**`47a5a25ae519456ed50f6e60eb09086c66a998aa`**
（2026-11-30 18:14:59Z；`4b935be..47a5a25` 區間內唯一一個 `data/events.json` 提交）

| 檔案 | 來源 | Git blob SHA | SHA-256 | 內容摘要 |
|---|---|---|---|---|
| `events-first-post-merge-47a5a25.json` | `47a5a25:data/events.json` | `14d07a9e2a82990fe28b67b04234fd2a1259b819` | `f7f878b319ef37d82711345802abd21d35cfeee6a84a0e9e86ab298c09357577` | 147 筆；`auto-berriz-2884` 已消失，`auto-berriz-cal-6b07a23690ffb213e402bf5d` 首次出現（標題當時為 `THE SQUAD - Reneagde (feat. IVE) RELEASE`，含 Berriz 原文拼寫錯誤） |
| `curated-events-first-post-merge-47a5a25.json` | `47a5a25:data/curated-events.json` | `747053b3a5ea8e6fac079a813ebecb0f9f042f10` | `6698c8324cfa3189bc45bc64667344b91d148a08dbf81eba02a0d6a491327b5b` | 146 筆（即 `b4432bb` 修正 7 個 KST 日期後的版本）；與合併前版的差異僅為該 7 筆日期修正 |

## 採集器對照（程式碼證據）

| 檔案 | 來源 | Git blob SHA | SHA-256 | 內容摘要 |
|---|---|---|---|---|
| `fetch-events-4b935be-tokenclash-intro.mjs` | `4b935be:scripts/fetch-events.mjs` | `77412ffcd3f9abc7be2e994b82fe7ada4cd95ac9` | `0e9dd6cb8939c9f947f785a3a32c5e33ab9fa4dade8788cc9bae4d3078f25485` | tokenClash 引入版（`4b935be`，2026-12-01 01:55:06 +0800）；`tokenClash()` 位於行 766 起，`dedupe()` 內新增跨語言比對（行 803–804） |
| `fetch-events-92b852c-pre-tokenclash.mjs` | `92b852c:scripts/fetch-events.mjs` | `d9894654acb027836f99919838bf3da119e46026` | `9f22542b0bfdbefa562ba327288bc9a6892887e1e23edd8559dd3efd6061fbbe` | tokenClash 引入前版；去重僅有同 id 與「同日＋標題歸一化前 12 字相同」兩條規則 |

## 驗證方式

備份檔以 `git show <commit>:<path>` 原文寫出，未經改寫、未重新格式化。
可用以下命令核對（須在唯讀 clone 內執行）：

```bash
git hash-object backup/berriz-pre-tokenclash/events.json
# 應得 0f60a69c0bf65906f61d9c7a1387d3f9fcd81401
git rev-parse 92b852c:data/events.json
# 應得同一值
```

## 注意

- 本備份依 D28（先唯讀溯源、保留原始備份，不批量刪除）建立；僅供溯源與日後處置決策使用，不得直接覆蓋回正式資料檔。
- `events.json` 為 Actions 每小時重寫的衍生檔；真正的人工來源是 `curated-events.json`。兩者皆備份，缺一不可。

# B-FINAL-03：delete-account Edge Function 檢查（V02-SEC-06 Final QA）

> 基準：分支 `v0.2-accounts-sync`，HEAD `868162299feda772205f27cf99b6023d06241bda`
> （協調員已核對；本機工作副本無 `.git`，本輪未以 git 核對 HEAD）。
> 受測檔案：`supabase/functions/delete-account/index.ts`
> （B-FINAL-03 唯一修改處：見下方「本輪修改」）。

## 執行方式

Deno 為官方安裝腳本裝於隔離目錄 `/tmp/deno-bfinal03/bin/deno`
（Deno 2.9.8，未裝入系統、未新增產品 runtime 依賴；檢查完可刪）。

```sh
DENO=/tmp/deno-bfinal03/bin/deno
cd ~/workspace/dev/chasing/v0.2
$DENO check supabase/functions/delete-account/index.ts
$DENO test --allow-env --allow-net --allow-read dbtest/stage-b/edge-func/
```

## 結果（2026-12-03）

| 檢查 | 結果 |
| --- | --- |
| `deno check`（Deno 2.9.8，supabase-js 解析為 jsr 2.120.0） | **PASS**，零型別錯誤（見 `bfinal03-deno-check.log`） |
| `pure.test.ts`（原文抽取純函數測試） | 14 passed |
| `handler.mock.test.ts`（mock Supabase 伺服器＋真實處理器） | 21 passed |
| 合計 | **35 passed，0 failed**（見 `bfinal03-test.log`） |

注意：先前階段 B 的「Node 型別剝離＋vm 解析通過」與本次不同——
本次是真正跑過 `deno check` 的 Deno 型別檢查結果。

## 測試設計

- `pure.test.ts`：直接讀取 `index.ts` 原文，抽取
  `validateAvatarPath`／`isReauthFresh`／`decodeJwtPayload`／
  `computePseudonym`／`ERROR_MESSAGES`／常數，剝除型別註記後求值；
  測的是原文而非手抄副本。抽取失敗時測試明確 FAIL。
  覆蓋：頭像路徑驗證、再驗證 10 分鐘窗口與時鐘偏差、JWT 解碼、
  假名格式（`psn:v<版本>:<64 位 hex>`）、錯誤訊息無 SQL／結構字樣。
- `handler.mock.test.ts`：攔截 `Deno.serve` 取得 `index.ts` 的真實
  請求處理器，以本機 mock Supabase HTTP 伺服器（127.0.0.1 臨時埠）
  回應 supabase-js 的 Auth／PostgREST／Storage 呼叫。
  覆蓋：六步順序（start→撤銷 session→anonymize→刪 Auth→刪頭像→稽核）、
  重認證（過期／缺失／無 token）、冪等重放與 anonymize「已匿名化」
  重試、並行 `DELETION_IN_PROGRESS`、各步驟錯誤碼
  （`SESSION_REVOKE_FAILED`／`ANONYMIZE_FAILED`／`AUTH_DELETE_FAILED`／
  推進衝突→409／非法推進→500）、頭像路徑偽造忽略、頭像刪檔失敗
  重試恰好 2 次後轉 `avatar_pending_manual`、快照未知絕不靜默完成、
  F-R1 快照恢復路徑、金鑰缺失 fail-closed（HMAC／publishable／
  service_role）、回應與日誌無敏感資訊洩漏。
  Mock 撰寫時以 Deno 快取內的 supabase-js 2.120.0 原始碼核對實際
  請求形狀：`admin.signOut` 打 `POST /auth/v1/logout?scope=global`、
  Storage `remove` 打 `DELETE /storage/v1/object/{bucket}`。

## 本輪修改（僅兩處，其餘檔案未動，未推送 GitHub）

1. `supabase/functions/delete-account/index.ts`——修復 1 項小缺陷（見下）。
2. 新增 `dbtest/stage-b/edge-func/`：`pure.test.ts`、
   `handler.mock.test.ts`、`README.md`（本檔）、
   `bfinal03-deno-check.log`、`bfinal03-test.log`。

## 發現的缺陷

### F-BFINAL03-01（小，P3，日誌訊息寫反）——已修復並驗證

- 位置：`index.ts` 第 2 步後的舊 token 驗證日誌。
- 問題：`const { error: stillValid } = await userClient.auth.getUser(token)`——
  變數裝的是 `error`，`!stillValid`（無錯誤＝getUser 成功＝舊 token
  仍可驗證）時卻印 `old token invalidated`；反之 getUser 失敗（token
  已失效）時卻印 `still verifies until expiry`。兩分支訊息寫反。
- 影響：僅日誌文字，無行為影響（該檢查本就只記錄、不阻擋流程）；
  但事故排查時會誤導（以為 token 已失效，其實仍可驗證，反之亦然）。
- 修復：變數改名 `getUserError`，兩條日誌訊息對調，並加註解。
  修復後 `deno check` PASS；mock 測試新增斷言（mock 的 getUser 恆
  成功，日誌須寫 `still verifies`、不得寫 `invalidated`），35/35 PASS。
- 分級依據：AGENTS.md 三層品質控制——日誌誤導屬小缺陷，未涉產品
  政策或架構，故直接修復，不寫決策卡。

### 已檢查、未發現缺陷的項目

- `start_deletion_job` 永不回傳 `failed`（migration 0010：失敗任務按
  階段狀態還原，或報 `MAX_ATTEMPTS_EXCEEDED`），故 handler 尾端對
  `failed` 狀態的 fall-through 在現行 RPC 下不可到達——無「失敗任務
  被謊報成功」路徑（以 migration 0010 原文核對，非僅推測）。
- CORS 已收緊為白名單反射（V02-SEC-08，2026-12-03 已實作，尚未部署）：
  正式僅 `https://laicheukwan.github.io` 精確比對（解析後 `.origin` 逐條
  `===`，禁用前綴／後綴比對）；開發來源 `http://localhost:8000`／
  `http://127.0.0.1:8000` 須 `ALLOW_DEV_ORIGINS` 明確為 `"true"` 才生效
  （預設關）；全部回應（含錯誤回應、白名單外來源、無 `Origin` 請求）皆帶
  `Vary: Origin`；實際回應已移除 `Access-Control-Allow-Headers`，OPTIONS
  補齊 `authorization, x-client-info, apikey, content-type` 並帶
  `Access-Control-Max-Age: 86400`。Bearer token 存於前端 localStorage、
  非 cookie，跨站無法讀取 token。真實瀏覽器預檢仍為 REMOTE TEST REQUIRED
  （R-01～R-06，見 `sec08/04-cors-design.md` §5.3），mock 測試 CORS-01～17
  覆蓋本地行為（52／52），不能代替遠端驗證。

## REMOTE TEST REQUIRED（需真實 Supabase 驗證，mock 不能代替）

1. T-V02-03／T-S0-02 端到端：真實註冊→再驗證→刪除→舊 session 失效、
   公開內容顯示已註銷、頭像檔案本體已刪（mock 的 list 驗證恆為空，
   不能證明檔案本體已刪，見 index.ts 內註解）。
2. 再驗證信號實測：`amr`／`last_sign_in_at` 是否在重新輸入密碼登入
   時刷新（若不刷新，須改 Edge Function 內直接驗證密碼，不得放寬
   為信任前端時間）。
3. F-12 情境：anonymize 後、刪 Auth 前有新寫入時，`AUTH_DELETE_FAILED`
   →管理員清理殘留參照→重呼叫刪除的完整重試（mock 只覆蓋錯誤碼，
   未覆蓋真實殘留參照）。
4. 真實 Storage 行為：`remove()` 回傳與 list 驗證在真實 bucket 的表現、
   `avatar_pending_manual` 後管理員手動清理＋`mark_avatar_manual_cleaned`。
5. 真實並行：同一帳號兩次並行刪除請求在真實 DB 層的
   `DELETION_IN_PROGRESS`（含 advisory lock 行為）。
6. Resend／SMTP 與 audit_log 真實寫入（假名化稽核鏈、回填一致性）
   不屬本檔範圍，見 B01／T-S0-02。
7. `deno check` 雖 PASS，但部署前仍須以 Supabase CLI
   `supabase functions deploy delete-account` 在遠端驗證（未部署）。

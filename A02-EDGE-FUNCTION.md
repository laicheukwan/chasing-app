# A02 Edge Function 實作及驗收需求（V0.2 帳號系統）

> 狀態：準備文件（2026-12-02 夜間任務）。只做需求梳理與測試準備，不寫 Edge Function 正式程式碼、不部署；實作屬下一階段（遠端 migration 套用後）。相關決策：D002（郵箱＋密碼）、D013（S0 帳號刪除）、D014（守衛明確拒絕）、D016（Resend SMTP）；待決 S0-L1～L6 見 DECISIONS.md。

## 1. 範圍

A02 覆蓋：帳號註冊、登入、登出、個人資料同步、帳號刪除（含刪除前身份再驗證）。不含：A03 資料同步細節、A04 訪客合併、A05 郵件範本（見 TEST_PLAN.md T-V02-01～13）。

## 2. delete-account Edge Function 需求

### 2.1 呼叫方式

- 僅登入使用者可呼叫；函數以呼叫者的 JWT 驗證身份，**絕不接受前端傳入的 user_id 參數**（傳入即忽略，以 JWT 的 sub 為準，防止刪他人帳號）。
- 呼叫前前端必須先做身份再驗證（重新輸入密碼；見 T-V02-03），未再驗證直接刪帳號必須被拒。
- service_role key 只放 Edge Function 的伺服器環境變數（Supabase Dashboard → Edge Functions → Secrets），絕不進前端、絕不進倉庫。

### 2.2 執行步驟（順序不可亂）

1. 驗證 JWT、確認再驗證已通過（否則回 401／403，不做任何事）。
2. 以 service_role 呼叫 `public.anonymize_user(<jwt sub>)`；函數回傳 `ready_for_auth_deletion` 才繼續。
   - 回傳「已匿名化」錯誤（重複呼叫，S0-08）時視為成功、繼續第 3 步（冪等重試，見 S0-L5）。
   - 其他錯誤時停下，回傳明確錯誤碼，不刪 Auth、不刪檔案。
3. 以 Admin API 刪除 `auth.users` 該帳號；失敗時回傳明確錯誤碼，前端顯示「請聯絡管理員」，管理員以後台 Dashboard → Authentication 手動刪除（人工備援，見 S0-L5）。
4. 以 Storage API 刪除 `avatars/<user_id>/` 下的頭像檔案，刪後以 list 驗證；失敗時重試一次，仍失敗則回傳明確錯誤碼並寫入 audit_log，管理員在 Dashboard Storage 手動刪除（見 S0-L4）。
5. 寫入 audit_log（`account_deleted`，行為人為被刪帳號的 UUID，見 S0-L3 保留原始 UUID 的決定）。
6. 回傳成功；前端清除本機私人資料、快取、即時訂閱，導回訪客狀態。

### 2.3 錯誤碼（前端只顯示友善訊息，不暴露 SQL／資料庫結構）

| 錯誤碼 | 含義 | 前端顯示 |
| --- | --- | --- |
| `REAUTH_REQUIRED` | 未再驗證 | 請重新輸入密碼確認身份 |
| `ANONYMIZE_FAILED` | anonymize_user 失敗 | 刪除失敗，請稍後再試 |
| `AUTH_DELETE_FAILED` | Admin API 刪 Auth 失敗 | 刪除未完成，請聯絡管理員 |
| `AVATAR_DELETE_FAILED` | 頭像檔案刪不掉 | 帳號已刪除，頭像檔案將由管理員清理 |

### 2.4 安全要求

- anonymize_user 只能由 service_role JWT 呼叫（0008 已 REVOKE anon／authenticated 的 EXECUTE；維護注意：日後若 DROP＋CREATE 重建本函數，預設授權會再次放行，須重複 REVOKE）。
- Edge Function 不得記錄密碼、JWT、service_role key；日誌只記 user_id 與步驟結果。
- 刪除完成後該帳號的舊 JWT 必須全部失效（Supabase 刪 auth.users 後既有 session 即失效，驗收時確認）。

## 3. 測試準備（遠端套用後執行，見 dbtest/08-remote-acceptance.sql 草稿）

- **Auth**：註冊→驗證信→登入（T-V02-01）、忘記／重設密碼（T-V02-02）、刪除前再驗證（T-V02-03）。
- **RLS 雙帳號越權**：帳號 A／B 互讀收藏、對話、個人行程，全部被拒（T-V02-07；資料庫層已由本機 R-04～R-08／R-18／R-25／R-38 覆蓋）。
- **Storage**：上傳頭像（512KB、image-only、owner 綁定）、讀他人頭像（公開讀應成功）、刪帳號後頭像檔案消失（S0-L4）。
- **API 授權**：訪客寫入被拒、把自己帖子改 published 被拒、信用分直寫被拒（T-V02-12；資料庫層已由本機 R-03／R-09／R-12／R-20／R-21／R-24／R-27 覆蓋）。
- **帳號刪除端到端**：刪後舊 session 失效、公開內容顯示「已刪除的使用者」、頭像檔案已刪、重複刪除被拒（T-V02-03、T-S0-02）。
- **失敗重試**：模擬第 2 步後中斷（Auth 仍在），重跑刪除應成功（冪等，S0-L5）；模擬刪檔失敗，錯誤碼正確、管理員可手動清理（S0-L4）。
- 測試帳號用專用測試郵箱，**絕不用真實使用者資料**；測試完成後刪除測試帳號（走同一刪除流程，順便驗證）。

## 4. T-V02-01 至 T-V02-13 執行前置條件（摘要；完整行見 TEST_PLAN.md）

| 測試 | 前置條件 |
| --- | --- |
| T-V02-01 註冊／登入、T-V02-02 重設密碼 | 遠端 0001–0008 已套用；Resend SMTP 已設（D016，階段一先驗證真實郵件寄達） |
| T-V02-03 帳號刪除 | T-V02-01 通過；delete-account Edge Function 已部署；S0-L4／L5 已實作 |
| T-V02-04 個人資料匯出 | T-V02-01 通過；匯出走 RLS（只讀自己的列） |
| T-V02-05 多設備同步、T-V02-06 收藏快照 | T-V02-01 通過；A03 已實作 |
| T-V02-07 雙帳號越權、T-V02-12 訪客越權 | 遠端已套用；兩個測試帳號已建 |
| T-V02-08 訪客合併、T-V02-09 登出清理、T-V02-10 離線、T-V02-11 並行 | T-V02-01 通過；A04 已實作（T-V02-09 登出流程須待 A02 有登入／登出後才可驗證） |
| T-V02-13 郵件 | Resend 階段一真實郵件驗證通過（D016）；遠端已套用 |

## 5. 整合缺口（檢查結果）

- 註冊／登入／登出：前端現無登入／登出流程（T-V02-09 備註），A02 須先補登入／登出 UI 與 session 管理，否則登出清理無從驗證。
- 資料同步：A03 須定義 profiles／user_preferences／follows／favorites／events／fanclubs 的同步順序與衝突規則（後寫入者勝出，T-V02-11）。
- 離線功能：D015 已定案（公共行程快取＋過期提示、私人資料絕不進快取）；A02 須確保登入狀態下私人請求不進 SW 快取（T-OFF-07 已覆蓋規則，待真機再驗）。
- 訪客合併（A04）：雲端為空才寫入本機值、重跑不產生重複（T-V02-08）；合併須在登入後觸發一次，不得每次登入重寫。
- 郵件（A05）：註冊驗證信與重設密碼信皆走 Resend（D016）；過期連結須有正確提示（T-V02-13）。

## 6. 正式遠端 migration 完成後的驗收流程

1. 跑 ROLLBACK.md 第 5 節完整性驗證（物件清單全數一致）＋第 5.2 節越權測試重跑（RLS 54 項＋授權 9 項）。
2. publishable key 唯讀探測 `GET /rest/v1/profiles` 應回 200 空陣列（不再是 404 PGRST205）。
3. 依第 4 節順序跑 T-V02-01～13；任一項不通過即視為驗收未完成，回到對應階段處理，不要標記為完成。
4. 驗收通過後更新 HANDOFF.md、TEST_PLAN.md、TODO_LIST.md（A01／A02 狀態），再進入 A03。

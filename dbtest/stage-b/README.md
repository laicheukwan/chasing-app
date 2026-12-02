# dbtest/stage-b/ — 階段 B 測試草稿

> 狀態：**DRAFT（2026-12-02，未執行）**。本目錄全部檔案皆為測試腳本草稿（SQL／curl 範本），只供階段 B 實作完成後執行；**本輪未執行，任何項目皆不得標記 PASS**。
>
> 執行前置條件：遠端 migration 0001–0008 已套用至 chasing-dev；delete-account Edge Function 已部署（01、02）；S0-L3 假名化已實作（03）；S0-L6 清理機制已實作（04）；migration 0009 快照欄位已套用（05）。未滿足前置條件即執行，結果無效。
>
> 測試帳號：專用測試郵箱建立的測試帳號 A、測試帳號 B（絕不用真實使用者資料）；curl 範本中的 `<JWT_A>`／`<JWT_B>` 於執行時換成測試帳號登入後取得的 access_token；`<TEST_USER_ID>` 換成測試帳號的 UUID。**草稿中不得含真實憑證、真實使用者資料、service_role key、資料庫密碼。**
>
> 專案 URL：https://arzmicnoslhdjmhpfjqk.supabase.co；publishable key（公開金鑰，可進前端公開配置）：`sb_publishable_2c4bJFdhxApyIerjejRJHA_5JKnwi2-`。

## 檔案一覽

| 檔案 | 覆蓋 | 前置 |
| --- | --- | --- |
| 01-s0-l5-delete-retry.sql | S0-L5 帳號刪除失敗重試；F-12 情境；半完成狀態登入行為 | A02 Edge Function 已部署 |
| 02-s0-l4-avatar-cleanup.sql | S0-L4 頭像清理驗證：刪檔成功、失敗重試、誤刪他人文件拒絕 | A02 Edge Function 已部署 |
| 03-s0-l3-audit-pseudonym.sql | S0-L3 假名化 Audit Log：普通使用者讀取拒絕、跨帳號越權拒絕、刪除後 UUID 關聯檢查 | S0-L3 假名化已實作 |
| 04-s0-l6-retention-dryrun.sql | S0-L6 保留期限 dry-run：輸出格式、例外記錄檢查 | S0-L6 清理機制已實作 |
| 05-f17-favorite-snapshot.sql | F-17 收藏快照：快照欄位讀取、舊快照不誤顯示為最新 | migration 0009 已套用 |

## 通用規則

- 每個草稿檔開頭皆標明 DRAFT、未執行、前置條件；執行時把預期結果逐項核對，不通過即停下，不得標記完成。
- SQL 部分以 Dashboard SQL Editor（postgres 身份，唯讀為主）或本機測試庫執行；RLS 行為一律以測試帳號 JWT 經 PostgREST／curl 驗證（SQL Editor 的 postgres 身份會繞過 RLS，不能用來驗證 RLS）。
- 三層品質控制（見 branch/AGENTS.md）：修復者不得兼任審查者；安全限制測試須覆蓋 INSERT、UPDATE、DELETE、SELECT 及適用的 RPC，覆蓋普通使用者、其他使用者、匿名使用者及服務角色；未執行測試不得標記 PASS。

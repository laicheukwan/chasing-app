# V02-SEC-08 第三階段獨立審查（SEC08-05 第 2 層）

> 審查員：獨立 Agent（與實作員不同 Agent）。以下數字皆為審查員親手重跑所得，
> 未引用實作員日誌作為驗證依據（實作員日誌僅用於事後比對是否一致）。
> 未推送、未連遠端、未部署。審查日期：2026-12-03。
> 基準：Repo `laicheukwan/chasing-app`，分支 `v0.2-accounts-sync`，
> HEAD `00515f782d4360e6e3db6f66be66718ef4311fc3`；main `c9a49c72`。

## 結論：CONDITIONAL PASS（附條件通過）

功能實作與測試全部親手驗證通過，僅 **1 項文件缺陷**（輕微，見 D-REV-01）：
`dbtest/stage-b/edge-func/README.md` L85 仍寫 CORS `*`「屬觀察項，未改」，
與已實作的白名單反射直接矛盾。條件：由文件 Agent 修正該行（或刪除），
修正後即為 PASS，不須重跑回歸。未發現任何功能／安全缺陷。

## 親手重跑總表

| 項目 | 審查員親手重跑結果 | 實作員回報 | 是否一致 |
|---|---|---|---|
| B07 庫完整回歸（`dbtest/rebuild-b07.sh`，全新 PG 17.12 隔離庫） | **333／333 全綠**（0 FAIL） | 333／333 | 一致 |
| 對照庫（0001–0012） | **286 列：283 PASS／3 FAIL**，FAIL 僅 R-85、G-17、G-19（皆為預期差異） | 286 列、3 項預期差異 | 一致（見 §1「286／283 核對」） |
| 反序探針（`dbtest/stage-b/sec08/probe-baseline-last-sec08.sh`） | **329 PASS／5 FAIL／334**，FAIL 為 R-27、R-35、R-48、G-01、R-88；B07-09b 為 PASS | 329／334、5 項既有限制、B07-09b 已轉 PASS | 一致（FAIL 清單與實作員日誌逐字相同） |
| `deno check supabase/functions/delete-account/index.ts`（Deno 2.9.8，親手跑過） | **PASS，exit 0，零型別錯誤** | PASS | 一致 |
| `deno test dbtest/stage-b/edge-func/`（親手跑過） | **52 passed／0 failed**（38 mock＋14 pure） | 52／52 | 一致 |
| 獨立 CORS 探針（審查員自寫，見 `dbtest/stage-b/sec08/review-sec08-cors-probe.test.ts`） | **33 項檢查全數 PASS** | —（實作員測試之外的獨立探針） | — |

證據日誌（審查員本次重跑）：`dbtest/stage-b/sec08/rebuild-b07-20261203-review.log`、
`dbtest/stage-b/sec08/probe-baseline-last-20261203-review.log`。
註：反序探針重跑時覆寫了 `probe-baseline-last-20261203.log`，審查員已先備份並還原
實作員原日誌（`probe-baseline-last-20261203.log` 仍為實作員 02:18 版），
審查員本次的日誌另存為 `probe-baseline-last-20261203-review.log`。

## §1 數字核對：對照庫「286 列」vs 日誌套件行加總「283」

**判定：286 無誤；283 是 PASS 數，不是總列數。不影響任何結論。**

審查員親手查詢對照庫 `chasing_test_b07_ctrl.public.test_results`：
總列數 **286**，其中 PASS **283**、FAIL **3**（R-85、G-17、G-19）。
分套件加總驗證（B07 庫）：RLS 54＋授權 05 14＋S0 9＋S2 15＋R08 17＋G10 5＋
R09 5＋G15 2＋R10 13＋F23 43＋B01 39＋B02 22＋B04 29＋B05 19＋B07 47
＝ **333**；對照庫同一加總減去 B07 套件 47 項 ＝ **286**，吻合。
「日誌套件行加總為 283」是把對照庫的 PASS 數（283）誤當成總列數；
實作員回報的「對照庫 286 列」正確。

## §2 基準與凍結核對（任務 1）

- `git ls-remote https://github.com/laicheukwan/chasing-app.git`：
  `v0.2-accounts-sync` ＝ `00515f78…`，`main` ＝ `c9a49c72…`，與任務書一致。
  遠端 HEAD 未變動，**未推送**。
- 0001–0012 blob SHA（`git hash-object` 親手核對）：12／12 與
  `sec08/03-fixture-scope.md` 記載一致，**未動**。
- 0013 SHA：`2c4398f992033d60b6cf5f04d3bb9629be0e95f1`（255 行），與任務書一致。

### 0013 全文審查（`supabase/migrations/20261202000013_pair_limit_reviews_pause.sql`）

| 審查點 | 結果 |
|---|---|
| 計數規則 | 同對同情境同 UTC 日 1 條（L178 `[F14_CTX_DAILY]`）、四種狀態全計（L173–176 查詢無狀態條件）、關閉不退額度、未結束跨日擋（L157–165 `[F14_CTX_OPEN]`，`status IN ('pending','accepted')`，不含 declined）、雙向共用（生成列 `party_lo`／`party_hi`，`least`／`greatest`）。與 01 號文件 §5.4 逐項相符 |
| 原子性／鎖順序 | 情境鎖第一鍵 `20261216`（L151），與既有 `20261214`／`20261202` 區分；觸發器字母序 `force_created_at` → `guard_context_daily_limit` → `guard_daily_limit` → `guard_status`，鎖取得順序全域一致，無死結循環。派生→取鎖→計數在同一函數內完成，不可拆。計數與 INSERT 同一交易 |
| service_role 豁免＋稽核 | 豁免只跳過日計數與未結束檢查（L143–148），不跳過派生（派生在豁免判斷之前，L124–141，故 service_role 列的 `context_key` 不為 NULL，符合末尾 NOT NULL 約束 L233）；豁免時守衛本身寫入 `audit_log`（action `conversation.create.service_role`，L146–147），不依賴呼叫方。管理員不豁免。B07-14r 親手驗證稽核列確為 2 筆 |
| 錯誤前綴 | `[F14_CTX_DAILY]`（L178）、`[F14_CTX_OPEN]`（L165）、`[F14_CTX_TAMPER]`（L111、L120、L203、L206）。錯誤訊息不含表名／欄位名（D014）。唯一無前綴的拋錯是「找不到對應帖子」（L130–132），FK 保證不可達，檔頭註解已說明，屬可接受設計 |
| **D-3 fallback 落實** | **落實**。`event_id IS NULL` 時派生 `'standalone:' || post_id`（L136）。全檔 grep `F14_CTX_UNLINKED`：僅出現在檔頭註解（L12，說明不採用），**程式碼中無任何 UNLINKED 拒絕路徑**。B07-14l 親手驗證兩帖各取獨立鍵放行、同一帖第 2 條被 `[F14_CTX_DAILY]` 拒絕 |
| 回填註解 | 檔頭 L22–24 與 L230–232 皆載明：已有對話列的庫須先回填再收緊 NOT NULL；首次套用庫無對話列可直接收緊。完整保留 |
| F-09 | 僅一句 `revoke insert on public.reviews from authenticated;`（L255），不動 RLS 政策、不刪歷史評價、不動 SELECT 授權 |
| 物件數 | 新增函數 2（僅情境守衛為 SECURITY DEFINER）、觸發器 2、索引 2。重建後實測：函數 42、SECURITY DEFINER 17、public 觸發器 distinct 62（information_schema 事件列 89）、索引 53（遷移層 51＋測試 scaffolding 2），與 03 號文件 §14 一致 |

## §3 測試強度抽查（任務 4）

### reviews 相關 17 項（B07 庫親手查詢結果，皆 PASS）

- 轉否定：R-50、R-53、R-99、B07-09b——合法評價被權限層拒絕（42501），未寫入。
- 維持否定：R-52、R-54、B07-09a、B07-09g——仍拒絕，拒絕層改為權限層，
  訊息含 `permission denied`。
- 分流 service_role 對照：R-51-SR（重複評價報 23505，列數仍為 1）、
  R-82-SR（手機 body 寫入時被遮罩）、R-83-SR（正常 body 原樣存入）。
- 授權層探針：F09-PAUSE-02（00b 鏡像生效，tester 無 INSERT 權限）、
  G-17（authenticated 無 INSERT 權限，合法評價 42501）、G-18（anon 同）、
  G-19（service_role 寫入成功、清理後筆數不變、稽核列 1 筆）、
  G-20（兩角色皆可讀 ≥2 列）。G-17 在對照庫正確 FAIL（報 23505 而非 42501），
  證明探針能區分授權層與唯一約束層。

### B07-14f～14t 是否真在測守衛（非假 PASS）

親手讀取 `dbtest/16-b07-tests.sql` 關鍵段落並核對斷言結構，抽查結果皆為真斷言：

- B07-14f（L736–773）：先斷言派生鍵確為 `evt:test-ctx-14f`，再實際嘗試第 2 條寫入，
  斷言錯誤訊息含 `[F14_CTX_DAILY]`，再斷言當日該情境計數確為 1。
- B07-14j：昨日 pending 未結束對話跨日重申請，斷言 `[F14_CTX_OPEN]`。
- B07-14l：斷言兩帖派生鍵確為 `standalone:<post_id>` 各不相同，同一帖第 2 條斷言 `[F14_CTX_DAILY]`。
- B07-14r：斷言 service_role 兩條鍵皆已派生、稽核列確為 2 筆、第 3 條斷言 SQLSTATE `23505`、
  且 U6 今日計數確為 14（未超 15 條總上限）。
- B07-14s：跨日第 2 條斷言 SQLSTATE `23505`（唯一索引縱深防禦），計數確為 1。
- 其餘 14g／14h／14i／14k／14m／14n／14o／14p／14q／14t 與 B07-PAR-02～05
  在審查員重跑中皆 PASS，且斷言結構同為「嘗試寫入＋前綴／狀態碼＋計數」三段式，
  無僅斷言 PASS 的空測試。

### 既有安全修復未回歸（B07 庫親手查詢）

- F-01 R-65：PASS。
- F-25 R-91～R-102：12 項皆 PASS（R-99 已轉為暫停期否定測試，覆寫驗證移交 V0.4，
  註解有登記）。
- F-23：F23-01～F23-36＋F23-LIM-01／02，共 **38／38 PASS**。

## §4 CORS 審查（任務 3）

### 程式碼審查（`supabase/functions/delete-account/index.ts`）

- PROD 白名單僅 `https://laicheukwan.github.io`（L68–70）；DEV 白名單
  `http://localhost:8000`、`http://127.0.0.1:8000`（L76–79），開關
  `ALLOW_DEV_ORIGINS === "true"` 精確字串比對、每次請求時讀取（L92）。
  `chasing4u.com` 未加入，5500 未列入，與設計一致。
- 比對為解析後 `.origin` 精確 `===`（L96–110），無 `startsWith`／`includes`／
  後綴比對；白名單外不回 `Allow-Origin`（L113–121）；`Vary: Origin` 全部回應皆帶。
- OPTIONS 在 handler 最開頭、回 204、補 `Allow-Headers`（含 `apikey`、`x-client-info`）、
  `Allow-Methods: POST, OPTIONS`、`Max-Age: 86400`（L285–297）。
  實際回應不帶 `Allow-Headers`（D-CORS-05 採移除方案）；`Allow-Credentials` 維持不設。
- 錯誤回應（401／403／405／500）皆走同一 `jsonResponse`／`corsHeaders` 路徑。

### 獨立 CORS 探針（審查員自寫，33 項檢查全數 PASS）

探針檔：`dbtest/stage-b/sec08/review-sec08-cors-probe.test.ts`
（只用 OPTIONS 與無 token POST 路徑，皆在任何 Supabase 呼叫之前，不需 mock 後端；
不沿用實作員測試檔）。覆蓋：正式來源 OPTIONS 反射＋四標頭＋Max-Age＋Vary；
偽造主機三件套（`*.github.io.evil.com` 等）皆 204 但無 `Allow-Origin`；
userinfo 詭計、`http` 降級、`:8443`、`null`、`*` 皆拒絕反射；
大小寫／`:443` 正規化回小寫無埠值；無 Origin 時 204 且不被拒；
開發開關關／`"TRUE"`／`"true"` 三態（僅精確 `"true"` 開）；
5500 與 `https://localhost:8000` 拒絕；
401／405 錯誤回應在允許來源反射、拒絕來源無 `Allow-Origin`、皆帶 `Vary`；
實際回應無 `Allow-Headers`、無 `Allow-Credentials`。
註：探針初版曾預期無 token POST 回 401，實得 500——原因是探針環境未設
伺服器設定環境變數，流程先於 token 檢查回 500 設定缺失；補齊環境變數後
回 401，Allow-Origin 反射正確。此為探針本身的預期錯誤，非程式缺陷。

## §5 夾具隔離與 UUID（任務 5）

- 02c 僅 B07 庫：`rebuild-b07.sh` 的 `build_db()` 以第 6 參數傳入 02c，
  僅 B07 庫呼叫端傳入；對照庫呼叫端傳空字串。親手查詢：對照庫
  `posts.event_id` 欄位數為 **0**，B07 庫為 1；對照庫建庫未因 02c 失敗。
- 迴圈修復正確：`build_db()` 遷移清單以參數傳入，B07 庫
  `000001–000013`、對照庫 `000001–000012`（另以 `rm` 自對照複本刪除 0013 雙重保險）；
  對照庫維持 0001–0012，預期差異僅 R-85／G-17／G-19。
- U6～U9 UUID（`60606060…`／`70707070…`／`80808080…`／`90909090…`）與
  SEC-07 審查探針（`dbtest/stage-b/rev-b07/probes.sql`）重名屬實，
  但該探針硬編庫名 `chasing_test_rev_b07`，B07 回歸用 `chasing_test_b07`／
  `_ctrl`，反序探針用 `chasing_test_sec08_bl`——三者為不同隔離庫，
  **無執行期衝突**。提醒：若日後有人在同一庫先後跑兩套件，計數會互相污染
  （03 號文件 §9 已登記此 caveat）。

## §6 REMOTE TEST REQUIRED 保留（任務 6）

- `dbtest/stage-b/edge-func/handler.mock.test.ts` L572：真實瀏覽器預檢與遠端行為
  列為 REMOTE TEST REQUIRED R-01～R-06，未被寫成已驗證。
- `dbtest/stage-b/edge-func/README.md`「REMOTE TEST REQUIRED」節（L89 起）7 項完整保留，
  含「部署前須以 Supabase CLI 在遠端驗證（未部署）」。
- `branch/TEST_PLAN.md` L285：T-CORS-01 列為 NOT RUN；遠端套用、回填、Vault 金鑰、
  A02 端到端等皆未被寫成已驗證。
- 遠端部署本身未批准、未執行（遠端 HEAD 仍為 00515f78，見 §2）。

## 缺陷清單

### D-REV-01（輕微，文件不一致）——條件即此項

- **檔案／行號**：`dbtest/stage-b/edge-func/README.md` L85。
- **內容**：該行仍寫「CORS `Access-Control-Allow-Origin: *`：屬觀察項，未改。」
  （另提 Bearer 存於 localStorage 之說明）。
- **問題**：SEC08-04 已實作白名單反射、`index.ts` 內已無 `*`；
  README 的陳述與現況直接矛盾，後人會誤以為 CORS 仍為 `*`。
- **重現方式**：`grep -n "CORS" dbtest/stage-b/edge-func/README.md`；
  對照 `supabase/functions/delete-account/index.ts` L68–121（白名單＋精確比對，
  全檔無 `Access-Control-Allow-Origin: *`）。
- **修復建議**：由文件 Agent 將該行改為已收緊白名單的現況說明
  （或刪除該行，改指 `sec08/04-cors-design.md` 與 mock 測試 CORS-01～17）。
  審查員依任務禁令未自行修改共享文件。
- **影響**：僅文件，無功能／安全影響；不須重跑回歸。

## 觀察項（非缺陷，記錄備查）

- O-1：0013「找不到對應帖子」分支（L130–132）拋錯無 `[F14_CTX_*]` 前綴。
  FK 保證該分支不可達，檔頭註解已說明；UI V2 不須對映，可接受。
- O-2：CORS 遠端案例 R-01～R-06 的明細目前只在設計文件（`sec08/04-cors-design.md` §5.3）
  與 mock 測試註解中，`branch/TEST_PLAN.md` 僅以 T-CORS-01 總稱登記為 NOT RUN。
  明細登記屬文件 Agent 後續工作，未被寫成已驗證，故不列為缺陷。
- O-3：審查員重跑期間，`/tmp/b07` 與 `/tmp/pg17-test.log` 等暫存為重建腳本所用，
  不影響結論；`deno` 取自 `/tmp/deno-sec08/bin/deno`（Deno 2.9.8，
  實作員安裝的隔離目錄），審查員親手執行 `deno check`／`deno test`，
  驗證效力不受二進位來源影響。

## 審查方法聲明

- 親手執行：`git ls-remote`、`git hash-object`、0013 全文閱讀、`index.ts` CORS 段閱讀、
  `rebuild-b07.sh` 全新重建、`probe-baseline-last-sec08.sh` 反序探針、
  `deno check`、`deno test`、自寫 CORS 探針、test_results／schema／物件計數親手查詢、
  16 號測試檔關鍵段落親手閱讀。
- 未引用實作員日誌作為驗證；實作員日誌僅用於事後一致性比對
  （反序探針 FAIL 清單逐字相同；B07／對照／deno 數字一致）。
- 未修改任何 migration、測試、Edge Function 或共享文件；未推送、未連遠端、未部署。

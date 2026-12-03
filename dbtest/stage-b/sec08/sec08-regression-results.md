# V02-SEC-08 第四階段正式回歸結果（SEC08-05 第 3 層）

> 回歸員：第三層正式回歸員（與實作員、審查員不同 Agent）。只跑測試、記錄證據；
> 未改程式碼、測試、migration、文件，未推送、未連遠端（Supabase／GitHub）。
> 回歸日期：2026-12-03（UTC 02:26–02:27；CST 10:26–10:27）。
> 工作目錄：`~/workspace/dev/chasing/v0.2/`。

## 結論：全部符合預期，無非預期 FAIL

| 項目 | 結果 | 預期 | 判定 |
|---|---|---|---|
| Run 1 標準順序（B07 庫） | **333／333 全綠** | 333／333 | 符合 |
| Run 1 對照庫（0001–0012） | 283 PASS／3 FAIL／286 列 | 僅 R-85／G-17／G-19 | 符合 |
| Run 2 重複執行（B07 庫） | **333／333 全綠** | 333／333 | 符合 |
| Run 2 對照庫 | 283 PASS／3 FAIL／286 列 | 僅 R-85／G-17／G-19 | 符合 |
| Run 3 新套件反序（baseline-last） | **329 PASS／5 FAIL／334** | 329／334、FAIL 為 R-27、R-35、R-48、G-01、R-88 | 符合 |
| `deno check`（delete-account） | exit 0，零型別錯誤 | exit 0 | 符合 |
| `deno test`（edge-func） | **52 passed／0 failed** | 52／52 | 符合 |

## 基準核對

- 本機工作目錄為快照副本、無 `.git`，故未以 `git ls-remote` 核對遠端 HEAD
  （任務禁令：不連遠端；遠端 HEAD 由審查員 2026-12-03 以 `git ls-remote`
  核對為 `00515f78…`／main `c9a49c72…`，見 `review-sec08.md` §2）。
- migration blob SHA（`git hash-object` 親手核對）：0001–0012 共 12／12
  與 `sec08/03-fixture-scope.md` 記載一致，未動；0013 為
  `2c4398f992033d60b6cf5f04d3bb9629be0e95f1`，與審查紀錄一致。
- 獨立審查結論為 CONDITIONAL PASS，唯一缺陷 D-REV-01 為文件行
  （`dbtest/stage-b/edge-func/README.md` L85 CORS 描述），不影響回歸。

## 環境版本

| 項目 | 版本 |
|---|---|
| PostgreSQL 伺服器 | 17.12 (Ubuntu 17.12-1.pgdg24.04+1)，`x86_64-pc-linux-gnu`，gcc 13.3.0，64-bit |
| psql／pg_dump | 17.12 (Ubuntu 17.12-1.pgdg24.04+1) |
| Deno | 2.9.8（`/tmp/deno-sec08/bin/deno`），v8 15.0.245.2-rusty，typescript 6.0.3 |
| 測試叢集 | `/var/lib/postgresql/testdata`，port 5433，socket `/tmp`（與先前輪次同一叢集） |

## Run 1：標準順序（`dbtest/rebuild-b07.sh`，全新隔離庫）

- 日誌：`dbtest/stage-b/sec08/sec08-run1-standard.log`（2,295 行）。
- 執行：`bash dbtest/rebuild-b07.sh`，exit 0；B07 庫 `chasing_test_b07`、
  對照庫 `chasing_test_b07_ctrl` 皆 drop／create 全新重建。
- 兩庫基線比對（B07-％ 除外）：0 rows——無 B07 改動造成的回歸。

### Run 1 — B07 庫分套件（333／333）

| 套件 | PASS | FAIL | 共計 |
|---|---|---|---|
| RLS 03+03c（R-01~R-55） | 54 | 0 | 54 |
| 授權 05（G-01~G-09＋G-17~G-20＋F09-PAUSE-02） | 14 | 0 | 14 |
| S0 06（S0-00~S0-08） | 9 | 0 | 9 |
| S2 07（R-56~R-70） | 15 | 0 | 15 |
| 第 6 輪 08（R-71~R-85） | 17 | 0 | 17 |
| 第 6 輪 08（G-10~G-14） | 5 | 0 | 5 |
| 第 6 輪第二輪 09（R-86~R-90） | 5 | 0 | 5 |
| 第 6 輪第二輪 09（G-15~G-16） | 2 | 0 | 2 |
| 第 6 輪第三輪 10（R-51-SR＋R-91~R-102） | 13 | 0 | 13 |
| F-23／B06 11 | 43 | 0 | 43 |
| B01 12 | 39 | 0 | 39 |
| B02 13 | 22 | 0 | 22 |
| B04 14 | 29 | 0 | 29 |
| B05 15 | 19 | 0 | 19 |
| B07 16（B07-09/10/14/18） | 47 | 0 | 47 |
| **總計** | **333** | **0** | **333** |

### Run 1 — 對照庫分套件（283 PASS／3 FAIL／286 列）

與 B07 庫相同，惟授權 05 為 12／14、R-71~R-85 為 16／17、B07 16 為 0／0
（B07 套件僅 B07 庫執行）。FAIL 僅以下三項，皆為預期差異：

| test_id | 訊息摘要 | 原因 |
|---|---|---|
| G-17 | authenticated 對 reviews 仍有 INSERT 權限 | 對照庫無 0013，授權探針正確失敗 |
| G-19 | service_role 建對話後稽核列為 0 筆，預期 1 | 對照庫無 0013 情境守衛稽核列 |
| R-85 | SECURITY DEFINER 函數清單不符（16 個，無情境守衛） | 對照庫無 0013 新增的情境守衛 |

資料庫直接核對（Run 2 結束後狀態，與日誌一致）：
`chasing_test_b07` 333 total／333 PASS／0 FAIL；
`chasing_test_b07_ctrl` 286 total／283 PASS／3 FAIL（G-17、G-19、R-85）。

## Run 2：重複執行（穩定性）

- 日誌：`dbtest/stage-b/sec08/sec08-run2-repeat.log`（2,295 行）。
- 執行：同一 `bash dbtest/rebuild-b07.sh`，exit 0；B07 庫 **333／333**、
  對照庫 283／286（FAIL 同為 R-85、G-17、G-19），分套件數字與 Run 1 逐項相同。
- Run 1 vs Run 2 日誌 diff：僅 `R-91`～`R-100` 等 `force_created_at_now`
  覆寫時間戳不同（執行時刻不同所致），其餘逐行相同——**重複執行穩定**。

## Run 3：新套件反序（baseline-last 探針）

- 日誌：`dbtest/stage-b/sec08/sec08-run3-order-swapped.log`（1,281 行）。
- 執行：變體腳本 `dbtest/stage-b/sec08/probe-baseline-last-sec08-run3.sh`
  （由 `probe-baseline-last-sec08.sh` 複製，僅改日誌路徑為
  `sec08-run3-order-swapped.log` 及用法註解；原腳本未動）。
  庫 `chasing_test_sec08_bl` 每次重建；exit 0。
- 順序：新套件先（11→12→13→b02-race→14→b04-conc→15→16→16-b07-conc），
  基線套件後（03→03c→05→06→07→08→09→10→04-conc）。
- 原實作員／審查員探針日誌未被覆寫：
  `probe-baseline-last-20261203.log` md5 執行前後皆為
  `df521bce4318bbed4c6d4d57eefb6789`。

### Run 3 — 分套件（329 PASS／5 FAIL／334）

| 套件 | PASS | FAIL | 共計 |
|---|---|---|---|
| RLS 03+03c（R-01~R-55） | 51 | 3 | 54 |
| 授權 05（G-01~G-09＋G-17~G-20＋F09-PAUSE-02） | 13 | 1 | 14 |
| S0 06（S0-00~S0-08） | 9 | 0 | 9 |
| S2 07（R-56~R-70） | 15 | 0 | 15 |
| 第 6 輪 08（R-71~R-85） | 17 | 0 | 17 |
| 第 6 輪 08（G-10~G-14） | 5 | 0 | 5 |
| 第 6 輪第二輪 09（R-86~R-90） | 4 | 1 | 5 |
| 第 6 輪第二輪 09（G-15~G-16） | 2 | 0 | 2 |
| 第 6 輪第三輪 10（R-51-SR＋R-91~R-102） | 13 | 0 | 13 |
| F-23／B06 11 | 43 | 0 | 43 |
| B01 12 | 39 | 0 | 39 |
| B02 13 | 23 | 0 | 23（含 B02-08 並行列，故總數為 334） |
| B04 14 | 29 | 0 | 29 |
| B05 15 | 19 | 0 | 19 |
| B07 16（B07-09/10/14/18） | 47 | 0 | 47 |
| **總計** | **329** | **5** | **334** |

### Run 3 — 5 項 FAIL（皆為預期既有限制，與實作員／審查員逐字相同）

| test_id | 訊息摘要 |
|---|---|
| G-01 | 匿名讀到已發布帖子 77 篇，預期 6 |
| R-27 | 管理員看到舉報 22 筆，預期 1 |
| R-35 | 管理員看到 audit_log 58 筆，預期 1 |
| R-48 | 匿名看到已發布帖子 76 篇，預期 5 |
| R-88 | profiles bio／nickname 遮罩段；INSERT 路徑意外錯誤：`duplicate key value violates unique constraint "users_pkey"` |

- B07-09b 在 Run 3 為 **PASS**（庫內親查：
  `B07-09b | PASS | 暫停期間合法評價被權限層拒絕（42501），未寫入`），
  與 03 號文件 §14／§15 及審查結論一致。
- **供文件 Agent 更新**：D-FINALQA-01 登記的 baseline-last「6 項 FAIL
  （…＋B07-09b）」已過時——B07-09b 自改為暫停期否定測試後，
  42501 權限檢查先於外鍵檢查，反序下亦 PASS；baseline-last 預期應為
  5 項 FAIL（R-27、R-35、R-48、G-01、R-88），本次三方（實作員、審查員、
  本輪回歸員）皆同。

## 原始基線 126／126

B07 庫三輪皆 0 FAIL，故包含在 333 內的原始基線 126 項全數 PASS；
對照庫三項預期差異皆屬 0013 新增覆蓋（R-85、G-17、G-19），非基線回歸。

## deno 親手驗證

- `deno check supabase/functions/delete-account/index.ts`：exit 0，無輸出、
  零型別錯誤（日誌 `dbtest/stage-b/sec08/sec08-deno-check.log`，0 位元組、
  僅記錄 exit 碼）。
- `deno test dbtest/stage-b/edge-func/`：**52 passed／0 failed**（710ms；
  38 mock＋14 pure；日誌 `dbtest/stage-b/sec08/sec08-deno-test.log`）。
- 誠實記錄一次操作失誤：首次執行未加權限旗標（`deno test
  dbtest/stage-b/edge-func/`），因缺 `--allow-net`／`--allow-read`
  而 0 passed／2 failed（uncaught `NotCapable`）；此為呼叫方式錯誤，
  非程式／測試缺陷。依測試檔首註解的記載用法
  （`deno test --allow-env --allow-net --allow-read dbtest/stage-b/edge-func/`）
  重跑後即為 52／52。

## 殘留 NOT RUN／BLOCKED 清單

- 本次回歸範圍內：**無**。三輪 DB 回歸與 deno 兩項皆已執行，無 NOT RUN、
  無 BLOCKED、無非預期 FAIL。
- 範圍外、維持原登記不變（見 `review-sec08.md` §6）：REMOTE TEST REQUIRED
  R-01～R-06（真實瀏覽器預檢與遠端行為）、`branch/TEST_PLAN.md` T-CORS-01
  等遠端驗證項目仍為 NOT RUN——遠端部署未批准、未執行，本輪未碰。

## 交付文件

- `dbtest/stage-b/sec08/sec08-run1-standard.log`（Run 1 標準順序）
- `dbtest/stage-b/sec08/sec08-run2-repeat.log`（Run 2 重複執行）
- `dbtest/stage-b/sec08/sec08-run3-order-swapped.log`（Run 3 新套件反序）
- `dbtest/stage-b/sec08/probe-baseline-last-sec08-run3.sh`（Run 3 變體腳本，僅改日誌路徑）
- `dbtest/stage-b/sec08/sec08-deno-check.log`、`dbtest/stage-b/sec08/sec08-deno-test.log`
- 本文件 `dbtest/stage-b/sec08/sec08-regression-results.md`

---

## Run 4：新套件反序（基線先行、新套件 16→15→14→13→12→11）

- 回歸員：補充回歸員（與 Run 1–3 同一第三層角色）。只跑測試、記錄證據；
  未改程式碼、測試、migration、腳本（原腳本未動）、文件（除本節追加外），
  未推送、未連遠端（Supabase／GitHub）。
- 回歸日期：2026-12-03（UTC 02:31:24–02:31:46；CST 10:31:24–10:31:46）。
- 日誌：`dbtest/stage-b/sec08/sec08-run4-order-swapped.log`（2,290 行）。
- 變體腳本：`dbtest/stage-b/sec08/sec08-run4-order-swapped.sh`
  （由 `dbtest/rebuild-b07.sh` 衍生，僅改執行順序與庫名／日誌路徑；原腳本未動）。
- 庫：`chasing_test_sec08_r4`（B07 側，0001–0013＋02c）與
  `chasing_test_sec08_r4_ctrl`（對照庫，0001–0012，無 02c、無 16），
  每次 drop／create 全新重建；庫名另取，不動 Run 1／Run 2 的
  `chasing_test_b07`／`chasing_test_b07_ctrl`（保留其證據狀態）。
- 順序（參考 `dbtest/stage-b/finalqa/finalqa-rebuild.sh` ORDER=swapped 做法，
  當時新套件為 13→12→11；本輪新套件為 11–16，全部反序）：
  建庫 → 基線 03→03c→05→06→07→08→09→10 → 04-concurrency（S1 並行）
  → 新套件反序 16→16-b07-conc→15→14→13→12→11 → 統計。
  （04-conc 置於基線後、新套件前，與 finalqa swapped 一致；16-b07-conc
  緊跟 16，與 rebuild-b07.sh 的 16／16-b07-conc 配對一致。）
- 未跑 b02-race.sh／b04-concurrency.sh：rebuild-b07.sh 亦不跑；b02-race 會
  在主庫多寫一列 B02-08，使總數變 334（見 Run 3），與本輪預期 333 不符。
- 機械差異（非順序變因）：16-b07-tests.sql 與 16-b07-concurrency.sh 寫死庫名
  `chasing_test_b07`，rebuild-b07.sh 直接對該庫跑；本輪庫名不同，故二者
  經 sed 複本執行（原檔不動；複本在 `/tmp/sec08-r4/`）。

### 結論：不符合預期——1 項非預期 FAIL（B01-05），其餘全部符合預期

| 項目 | 結果 | 預期 | 判定 |
|---|---|---|---|
| Run 4 B07 庫 | **332 PASS／1 FAIL／333** | 333／333 | **不符合** |
| Run 4 對照庫 | 282 PASS／4 FAIL／286 | 283／286，僅 R-85／G-17／G-19 | **不符合**（多 1 項 B01-05） |
| B07-09b | PASS（暫停期間合法評價被權限層拒絕 42501，未寫入） | PASS | 符合 |

### Run 4 — B07 庫分套件（332／333）

| 套件 | PASS | FAIL | 共計 |
|---|---|---|---|
| RLS 03+03c（R-01~R-55） | 54 | 0 | 54 |
| 授權 05（G-01~G-09＋G-17~G-20＋F09-PAUSE-02） | 14 | 0 | 14 |
| S0 06（S0-00~S0-08） | 9 | 0 | 9 |
| S2 07（R-56~R-70） | 15 | 0 | 15 |
| 第 6 輪 08（R-71~R-85） | 17 | 0 | 17 |
| 第 6 輪 08（G-10~G-14） | 5 | 0 | 5 |
| 第 6 輪第二輪 09（R-86~R-90） | 5 | 0 | 5 |
| 第 6 輪第二輪 09（G-15~G-16） | 2 | 0 | 2 |
| 第 6 輪第三輪 10（R-51-SR＋R-91~R-102） | 13 | 0 | 13 |
| F-23／B06 11 | 43 | 0 | 43 |
| B01 12 | 38 | **1** | 39 |
| B02 13 | 22 | 0 | 22 |
| B04 14 | 29 | 0 | 29 |
| B05 15 | 19 | 0 | 19 |
| B07 16（B07-09/10/14/18） | 47 | 0 | 47 |
| **總計** | **332** | **1** | **333** |

### Run 4 — 對照庫分套件（282 PASS／4 FAIL／286）

與 B07 庫相同，惟授權 05 為 12／14、R-71~R-85 為 16／17、B07 16 為 0／0
（B07 套件僅 B07 庫執行）。FAIL 共四項：

| test_id | 訊息摘要 | 判定 |
|---|---|---|
| B01-05 | account_deleted 紀錄仍含原始 UUID 連結 | **非預期**（兩庫皆 FAIL，見下節根因） |
| G-17 | authenticated 對 reviews 仍有 INSERT 權限 | 預期差異（對照庫無 0013） |
| G-19 | service_role 建對話後稽核列為 0 筆，預期 1 | 預期差異（對照庫無 0013） |
| R-85 | SECURITY DEFINER 函數清單不符（16 個，無情境守衛） | 預期差異（對照庫無 0013） |

資料庫直接核對（Run 4 結束後狀態，與日誌一致）：
`chasing_test_sec08_r4` 333 total／332 PASS／1 FAIL（B01-05）；
`chasing_test_sec08_r4_ctrl` 286 total／282 PASS／4 FAIL
（B01-05、G-17、G-19、R-85）。

### 非預期 FAIL：B01-05（兩庫皆 FAIL）——順序相依，非產品缺陷

- test_id：B01-05；訊息全文：`account_deleted 紀錄仍含原始 UUID 連結；`
  （日誌 L1843 B07 庫、L2145 對照庫；`test_results` 內同一訊息）。
- 重現方式：`bash dbtest/stage-b/sec08/sec08-run4-order-swapped.sh`
  （全新庫；兩庫皆重現）；最小重現：在全新 B07 庫上先跑
  `14-b04-tests.sql` 再跑 `12-b01-tests.sql`，B01-05 即 FAIL。
  標準順序（Run 1／Run 2，12 在 14 之前）與 Run 3（12 在 14 之前）
  皆為 PASS——僅當 14 先於 12 執行時 FAIL。
- 根因（庫內親查證實）：
  1. `14-b04-tests.sql` L66–L72 插入 7 筆 account_deleted 保留期夾具
     （L5–L11，id `e0000000-0005…0011`），行為人皆為 A
     （`11111111-1111-1111-1111-111111111111`），目標皆為 E
     （`55555555-5555-5555-5555-555555555555`，原始 UUID），建立於
     120 天前；B04 自身的保留清理刪掉 L6–L10（例外缺項），僅 L5／L11
     （例外齊全有效）留存。
  2. B01-05 呼叫 `anonymize_user(E, 'test-only-key', 1)`：步驟 (6c) 目標側
     改寫把兩筆留存夾具的 target_id 置 NULL、target_pseudonym 寫入 E 的假名
     `psn:v1:2b017e90…`；步驟 (9) 再寫入一筆自身的 account_deleted
     （actor NULL、target NULL、target_pseudonym＝E 假名）。
  3. B01-05 的檢查以無 ORDER BY 的 `select * into r … where
     action='account_deleted' and target_pseudonym = <E 假名>` 取一筆，
     未限定是步驟 (9) 寫入的那筆；此時有 3 筆符合，取到的是一筆 B04 夾具列，
     其 actor_id 仍為 A（`11111111…`，合法第三方——anonymize_user 只清
     actor_id＝E 的列；A 的連結由其後的 B01-10 回填才假名化，B01-10 本輪
     PASS）。檢查的 `r.actor_id is not null` 分支即觸發，訊息
     「仍含原始 UUID 連結」實指 A 的 UUID，並非 E 的原始 UUID。
  4. 產品行為本身正確：Run 4 結束後庫內親查，`audit_log` 中 actor_id 或
     target_id 等於 E 原始 UUID 者為 0 筆；兩筆 B04 夾具列的
     actor_pseudonym 經核對即 A 的 v1 假名（B01-10 回填所致）。
     故此 FAIL 是 B01-05 探針查詢未唯一限定目標列造成的順序相依，
     不是 anonymize_user／backfill 的缺陷；未自行修復，留待實作員／審查員裁定
     （例如探針加 `actor_id is null` 條件或以 id 限定步驟 (9) 的列）。
- 影響範圍：僅 B01-05 一項；其餘 332 項（含全部基線 126 項與 B07 16 號
  47 項）皆 PASS，新套件反序除此一項外與順序無關。

### 基準核對（Run 4）

- 0013 blob SHA：`2c4398f992033d60b6cf5f04d3bb9629be0e95f1`，與審查紀錄一致。
  0001／0003／0004 hash（日誌內）：B07 與對照庫相同，
  `9d8d3937…`／`784fb423…`／`962eb1b8…`。
- B07-09b 在 Run 4 為 **PASS**，與 Run 1–3 一致。

## Run 4 交付文件

- `dbtest/stage-b/sec08/sec08-run4-order-swapped.sh`（Run 4 變體腳本）
- `dbtest/stage-b/sec08/sec08-run4-order-swapped.log`（Run 4 日誌，2,290 行）
- 本文件追加之「Run 4」一節

## 附錄：Run 1b／Run 4b——B01-05 探針修復重跑（2026-12-03）

> Run 4 初版唯一非預期 FAIL（B01-05）為探針查詢順序相依（見上節根因），
> 產品行為本身正確。經實作員／審查員裁定，僅改探針查詢一處，
> 兩種順序重跑，順序相依已消除。

### 修復內容（僅探針，非產品邏輯）

- 檔案：`dbtest/12-b01-tests.sql`（B01-05 檢查）。
- 改動：`account_deleted` 檢查加 `and actor_id is null` 條件，唯一限定
  步驟 (9) 由本次 `anonymize_user` 呼叫寫入的那筆列，排除 14 號套件
  先執行時留存的 B04 夾具列（其 `actor_id` 為 A，非 NULL）。
- 產品程式碼、migration 0013、其他測試皆未動。

### 重跑結果

| 輪次 | 順序 | 結果 | 日誌 |
| --- | --- | --- | --- |
| Run 1b | 標準順序（11→12→13→14→15→16） | **333／333 PASS** | `dbtest/stage-b/sec08/sec08-run1-standard-b0105fix.log` |
| Run 4b | 反序（16→15→14→13→12→11） | **333／333 PASS** | `dbtest/stage-b/sec08/sec08-run4-order-swapped-b0105fix.log` |

- 兩種順序皆 333／333，B01-05 在兩種順序下皆 PASS；順序相依已消除。
- 本附錄取代 Run 4 初版「1 項非預期 FAIL」的結論；Run 1–3 結論不變
  （皆已為 333／333，探針修復不影響其結果）。

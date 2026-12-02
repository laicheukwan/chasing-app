# V02-SEC-06 Final QA — B-FINAL-01＋B-FINAL-02 成果

> 執行 Agent 交付，2026-12-03。分支 `v0.2-accounts-sync`（HEAD
> `868162299feda772205f27cf99b6023d06241bda`，`git ls-remote` 核對一致；
> main 未動）。本輪未推送 GitHub（由整合者統一分批推送）；未修改 main、
> 未 force push、未正式套用 migration、未部署 Edge Function、未寫入
> 遠端資料庫。所有改動留在本地，證據全部在 `dbtest/stage-b/finalqa/`，
> 階段 B 既有證據（`final-rebuild.log` 等）未動。
>
> 環境：PostgreSQL 17.12（PGDG `17.12-1.pgdg24.04+1`，與遠端同版），
> 隔離叢集 `/var/lib/postgresql/testdata`，port 5433，socket `/tmp`，
> 僅 Unix socket、不開 TCP；庫 `chasing_test_final`（並行庫
> `chasing_test_final_conc`），每次回歸重建。安裝過程：PGDG 金鑰檔權限
> 須為 644（`_apt` 使用者須可讀，否則報 NO_PUBKEY），已修正後安裝成功。
> 叢集目前仍在執行中，供後續 B-FINAL 代理使用；停止命令見文末。

## 1. B-FINAL-01：測試夾具隔離（B02-06／B02-11 修復）

### 1.1 重現（修復前，親手執行）

- `finalqa/repro-run.log`：**305 PASS／2 FAIL／307**，與階段 B 最終回歸
  完全一致，FAIL 僅 B02-06「刪除進行中改 profiles 竟成功」與 B02-11
  「孤兒前綴未被列出：NULL」。

### 1.2 根因

- **B02-06**：12 號套件 `12-b01-tests.sql` B01-13e 對使用者 F
  （`66666666-…`）呼叫 `anonymize_user`，硬刪 F 的 profiles 列；13 號
  套件前置只 INSERT auth.users（`on conflict do nothing`），
  `handle_new_user` 不會為已存在的 F 重建 profiles。B02-06 的
  `UPDATE profiles … WHERE user_id = F` 命中 0 列、不觸發刪除守衛、
  不拋錯，測試誤判「改 profiles 竟成功」。守衛本身正常（同測試的
  收藏／關注／發帖／發起對話皆正確被拒）。
- **B02-11**：11 號套件 `11-f23-tests.sql` 在 auth.users 建立使用者 K
  （`99999999-…`）；`list_orphan_avatar_prefixes()` 的定義是「storage
  前綴不在 auth.users 內」，故 13 號套件的 `99999999-…` 頭像前綴
  不再是孤兒，測試誤判「孤兒前綴未被列出：NULL」。
- 共通根因：各套件共用同一測試庫、測試帳號 UUID 跨套件重用、夾具
  互相污染（12 刪列、11 佔用 UUID），13 的前置未自給自足。

### 1.3 修復方式（只改測試檔，不改 migration 業務邏輯）

只改 `dbtest/13-b02-tests.sql` 一檔（SHA `14145c66…` →
`ee3cf18ac01e471be5cfd6a0c44bf28583ffb9cc`），三處：

1. 前置明確 upsert E–L 的 profiles 列（`insert … on conflict
   (user_id) do nothing`，與 12 號檔 L22–26 同模式；已存在的列保持
   原值），使 13 不依賴其他套件建立或刪除的 profiles 資料。
2. 孤兒前綴改用 `b3b3b3b3-b3b3-b3b3-b3b3-b3b3b3b3b3b3`（全庫 grep 確認
   無任何套件用作測試帳號或物件前綴）；夾具 INSERT、B02-11 的
   發現／清理／再查三處一併改。
3. 檔頭註解登記上述隔離說明。安全斷言與攻擊覆蓋率未動（B02-06
   五項守衛拒絕＋他人不受影響＋錯誤訊息無結構資訊；B02-11 路徑
   驗證＋派生＋孤兒發現／清理＋非 service_role 拒絕，皆原樣保留）。

### 1.4 其他共用夾具稽核結果（同類問題檢查）

- `02a-users.sql`／`02b-fixtures.sql`：A／B／C 無套件刪除其 profiles
  或 auth.users 列（06 只匿名化自建的 D；09 只刪 E），無同類問題。
- 03：Storage／preferences 的刪除皆是測試內自建自刪，無外溢。
- 06：D（`44444444…`）自建自刪。08 G-11：頭像列自建自刪。
- 09 R-88：刪 E（`55555555…`）全套帳號，但 11／12 的前置會重建
  （11 INSERT auth.users、12 upsert profiles），標準順序無影響。
- 11：F23-20／F23-34 刪 E profiles 後於測試內重建；B06 前置刪
  F／G／H／K 的 user_preferences，12／13 皆不依賴該表。
- 12：匿名化 E／F（刪 profiles）——即 B02-06 根因，已由 13 的
  upsert 處理；12 本身前置亦 upsert profiles，自足。
- 14：不建 auth.users 帳號，只用自有 audit_log 夾具 id
  （`e0000000-…`），無共用 UUID。
- 15：用 02b 夾具＋自有資料，無共用帳號刪除。
- 16：U3 重用 13 的 J（`13131313…`）、U4／U5 已避開 13 的 K／L
  （檔頭已載明）；J 的任務在 13 結束時為 completed，非進行中，
  刪除守衛不擋 16 的寫入，標準順序無影響。
- 新發現（探針，見 §2.4）：16 的 B07-09b 依賴 10 號套件建立的對話
  `bbbbbbbb-0096`，只在「基線後置」順序下 FAIL；支援順序（基線先）
  不受影響，列為 P3 決策卡（見 §4），本輪未改 16。

## 2. B-FINAL-02：完整回歸

### 2.1 執行方式

- Harness：`finalqa/finalqa-rebuild.sh`（由 `stage-b/final-rebuild.sh`
  複製，僅改輸出路徑為 finalqa、加 ORDER 選項與環境版本列印；
  b02-race 用 `finalqa/b02-race.sh` 副本，日誌亦寫 finalqa）。
  每次回歸皆從 0001–0012 完整重建全新隔離庫。
- 執行順序（標準）：基線（03、03c、05、06、07、08、09、10、
  04-concurrency）→ 新套件（11、12、13、b02-race、14、
  b04-concurrency、15、16、16-b07-concurrency）。

### 2.2 結果總表

| 執行 | 順序 | 結果 | 日誌 |
|---|---|---|---|
| 重現（修復前） | 標準 | 305 PASS／2 FAIL／307（B02-06、B02-11） | `repro-run.log` |
| Run 1（修復後） | 標準 | **307 PASS／0 FAIL／307** | `run1-standard.log` |
| Run 2（重複執行） | 標準 | **307 PASS／0 FAIL／307** | `run2-standard-repeat.log` |
| Run 3（順序變化） | 新套件反序 13→12→11 | **307 PASS／0 FAIL／307** | `run3-order-swapped.log` |
| 探針 standalone-13 | 13 單獨跑全新庫（不跑 11／12） | **B02 23 PASS／0 FAIL／23** | `probe-standalone-13.log` |
| 探針 baseline-last | 新套件先、基線後（已知限制紀錄） | 301 PASS／6 FAIL／307 | `probe-baseline-last.log` |

- test_results 內 SKIP／NOT RUN 皆為 0（日誌中的 "skipping" 皆為
  PostgreSQL `DROP IF EXISTS` 的 NOTICE，非測試 SKIP）。
- 基線 126／126 PASS（RLS 54、授權 9、S0 9、S2 15、第 6 輪 R 15／
  G 5、第二輪 R 5／G 2、第三輪 R 12），三輪皆同。
- 整合測試覆蓋未減少：307 項（與階段 B 最終回歸同數）。
- 物件計數與階段 B 實測完全一致（`*-object-counts.txt` diff 無差異）：
  表 18（RLS 皆啟用）、政策 30 public＋4 storage、觸發器 60 distinct
  （85 event 列）、函數 40、索引 49、外鍵 29、SECURITY DEFINER 16。

### 2.3 並行測試（每輪完整回歸皆跑，全數通過）

| 測試 | 結果 |
|---|---|
| 04-concurrency.sh（S1／C3 訊息上限） | PASS：上限守住 10 條，第二會話被拒 |
| b02-race.sh（B02-08 雙會話競態） | PASS：會話 1 建任務成功，會話 2 以 DELETION_IN_PROGRESS 被拒；S 任務僅 1 筆 |
| b04-concurrency.sh（B04-PAR-01／02，獨立庫） | PASS／PASS |
| 16-b07-concurrency.sh（B07-PAR-01 帖子上限） | PASS：上限守住 35 條，第二會話被拒 |

### 2.4 順序變化探針結果

- **Run 3（新套件反序 13→12→11）**：307／307 PASS。證實 13 不依賴
  12／11 先跑；12 在 13 之後亦全過（F 的 profiles 列在 13 內未被
  匿名化刪除，12 的 B01-13e 仍可正常執行）。
- **探針 standalone-13**：13 單獨跑全新庫（只建 02a／02b 夾具，
  不跑 11／12），B02 23／23 PASS。證實套件自足。
- **探針 baseline-last（新套件先、基線後）**：301／307，6 項 FAIL——
  基線套件 5 項（R-35、R-27、R-48、G-01、R-88）＋16 號套件 1 項
  （B07-09b，見 §4 決策卡），皆為「基線須先跑」的既有限制（非新回歸）：
  R-35（audit_log 49 筆，預期 1）、R-27（舉報 12 筆，預期 1）、
  R-48／G-01（已發布帖子數因新套件新增而超預期）、R-88（09 的
  INSERT 路徑假設 E 的 auth.users 列不存在，但 11 已建立，報
  `users_pkey` 重複鍵）、B07-09b（16 依賴 10 建立的對話
  `bbbbbbbb-0096`，見 §4）。此順序非支援
  順序（`final-rebuild.sh` 已載明基線先），結果僅作紀錄。
  （2026-12-03 B-FINAL-06 更正：本段舊版寫「6 項 FAIL 全在基線套件」，
  用詞不精確——B07-09b 在 16 號套件，不在基線套件；實質結論不變，
  審查員觀察項見 `review-finalqa-bfinal04.md` §5。）

## 3. 改動清單（本地未推送）

| 檔案 | 性質 | SHA（修復後） |
|---|---|---|
| `dbtest/13-b02-tests.sql` | 修改（B-FINAL-01，三處，見 §1.3） | `ee3cf18ac01e471be5cfd6a0c44bf28583ffb9cc` |
| `dbtest/stage-b/finalqa/finalqa-rebuild.sh` | 新增（Final QA 回歸 harness） | — |
| `dbtest/stage-b/finalqa/b02-race.sh` | 新增（b02-race 副本，日誌改道 finalqa） | — |
| `dbtest/stage-b/finalqa/probe-standalone-13.sh` | 新增（探針） | — |
| `dbtest/stage-b/finalqa/probe-baseline-last.sh` | 新增（探針） | — |
| `dbtest/stage-b/finalqa/finalqa-results.md` | 新增（本文件） | — |
| `dbtest/stage-b/finalqa/*.log`、`*-object-counts.txt` | 新增（證據） | — |

未改動：全部 12 份 migration（SHA 與階段 B 記錄逐一核對一致）、
Edge Function、其他全部測試檔（11／12 SHA 與階段 B 記錄一致）、
`branch/` 共享文件、階段 B 既有證據檔。

## 4. 新發現的缺陷（分級）／決策卡

### 決策卡 D-FINALQA-01（P3，測試設計限制，需協調員定案）

- **問題**：16 號套件的 B07-09b 依賴 10 號套件建立的對話
  `bbbbbbbb-0096`（accepted→closed、A 已評 B）。基線後置順序下，
  16 先跑時該對話尚不存在，評價 INSERT 以 RLS 拒絕而 FAIL。
- **影響範圍**：僅非支援順序（基線後置）。支援順序（基線先，標準
  及反序 13→12→11）皆 307／307，不影響驗收。
- **選項**：
  - A（建議）：接受「基線先」為必要執行順序（`final-rebuild.sh` 已
    載明），不改 16；把此限制寫入 TEST_PLAN.md 已知限制。
  - B：後續另立任務，讓 16 自建 accepted→closed 對話夾具（須複製
    10 的 0096 狀態：帖子已發布、發起人 B、帖主 A、已接受後關閉、
    A 已評 B），使 16 完全自足。
- **本輪未擅自決定、未改 16**：改動具回歸風險，且超出 B-FINAL-01
  的修復範圍（B02-06／B02-11）。

### 無其他新缺陷

- 完整回歸三輪＋兩探針，除上述已知順序限制外，無新 FAIL、無真實
  業務缺陷。`deno check`（Edge Function）不在本任務範圍
  （B-FINAL-03 負責），本輪 NOT RUN。

## 5. BLOCKED／NOT RUN

- 無 BLOCKED。全部既有並行測試皆已執行並通過。
- NOT RUN：`deno check`（屬 B-FINAL-03）、T-A06 瀏覽器測試（前端
  未改，沿用階段 B 的 NOT RUN）、遠端套用後驗證（正式套用尚未批准，
  本輪不執行）。

## 6. 環境與後續

- 測試叢集仍在執行中：`/var/lib/postgresql/testdata`，port 5433，
  socket `/tmp`，僅 Unix socket。停止：
  `su postgres -c "/usr/lib/postgresql/17/bin/pg_ctl -D /var/lib/postgresql/testdata stop"`；
  啟動見 `branch/TEST-ENV-README.md` §3。
- 隔離庫：`chasing_test_final`（最後一次執行為 baseline-last 探針，
  301／307）、`chasing_test_final_conc`、`chasing_test_finalqa13`
  （standalone-13 探針，B02 23／23）。
- 本輪證據目錄：`dbtest/stage-b/finalqa/`（日誌、物件計數、harness、
  探針腳本、本文件）。

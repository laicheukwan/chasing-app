# B-FINAL-04 獨立審查報告（V02-SEC-06 Final QA）

> 審查 Agent（與本輪三路修復者不同人），2026-12-03。
> 基準：分支 `v0.2-accounts-sync`，HEAD
> `868162299feda772205f27cf99b6023d06241bda`（`git ls-remote` 親自核對
> 一致；main 為 `c9a49c72…`，未動）。
> 環境：PostgreSQL 17.12（客戶端與伺服器皆 `17.12-1.pgdg24.04+1`），
> 隔離叢集 `/var/lib/postgresql/testdata`，port 5433，socket `/tmp`；
> Deno 2.9.8（`/tmp/deno-bfinal03/bin/deno`，已存在，未重裝）。
> 本輪未推送 GitHub、未改 main、未 force push、未正式套用 migration、
> 未部署 Edge Function、未寫入遠端資料庫、未改產品政策、
> 未改修復者的業務邏輯（僅新增審查探針檔與審查日誌，皆在
> `dbtest/stage-b/finalqa/`，檔名以 `review-` 開頭）。
> 修復者的既有證據檔（run1／run2／run3／repro／probe 日誌、
> finalqa-results.md）皆未動（時間戳仍為 18:45–18:49）；
> `final-run/` 暫存副本目錄被我的重跑依 harness 設計再生（內容為
> sed 轉換後的測試檔副本，可再生，非證據）。

## 結論：PASS（無缺陷）

三路修改全部親手重現並驗證通過，未發現任何分級缺陷（P0／P1／P2／P3
皆無）。僅 1 項報告文字觀察項（見 §7，非缺陷、不須重審）。
決策卡 D-FINALQA-01 的說法屬實，建議採選項 A（見 §6）。

## 1. 親手重跑結果總表

| 執行（審查者親手） | 順序／方式 | 結果 | 日誌 |
|---|---|---|---|
| 完整回歸 review-run | 標準（基線先） | **307 PASS／0 FAIL／307** | `review-run.log` |
| 完整回歸 review-swapped | 新套件反序 13→12→11 | **307 PASS／0 FAIL／307** | `review-swapped.log` |
| 探針 review-standalone-13 | 13 單獨跑全新庫（不跑 11／12） | **B02 23 PASS／0 FAIL／23** | `review-standalone-13.log` |
| 探針 review-baseline-last | 新套件先、基線後 | **301 PASS／6 FAIL／307**，6 項與修復者所列完全一致 | `review-baseline-last.log` |
| `deno check`（親手） | Deno 2.9.8 | **exit 0，零型別錯誤** | `review-deno-check.log` |
| edge-func 測試（親手重跑） | `deno test dbtest/stage-b/edge-func/` | **35 passed／0 failed** | `review-edge-func-test.log` |
| 審查者自寫 Edge 探針 | 6 項獨立探針（見 §5） | **6 passed／0 failed** | `review-edge-probes.log` |

- 基線 126／126（RLS 54、授權 9、S0 9、S2 15、第 6 輪 R 15／G 5、
  第二輪 R 5／G 2、第三輪 R 12），標準與反序兩輪皆同。
- 並行測試每輪皆過：04-concurrency（S1／C3 上限 10）、b02-race
  （B02-08，會話 2 以 DELETION_IN_PROGRESS 被拒，S 任務僅 1 筆）、
  b04-concurrency（B04-PAR-01／02）、16-b07-concurrency（B07-PAR-01
  上限 35）。
- 物件計數：review-run 與 review-swapped 的 `*-object-counts.txt`
  與修復者 run1 的計數檔 diff 無差異（表 18、政策 30 public＋4
  storage、觸發器 60 distinct／85 event 列、函數 40、索引 49、
  外鍵 29、SECURITY DEFINER 16）。

## 2. 逐項審查結論

### 2.1 夾具隔離（A 路，B-FINAL-01）——通過

- 根因親自核對屬實：12 號檔第 323 行對 F（`66666666-…`）呼叫
  `anonymize_user` 硬刪 profiles；11 號檔第 25 行建立使用者 K
  （`99999999-…`）。兩處皆為跨套件共用 UUID 污染，與修復者所述一致。
- 修復範圍：親自 diff 修復前（HEAD 版，SHA `14145c66…`）與現版
  （SHA `ee3cf18a…`），差異僅三處——檔頭註解、E–L profiles upsert
  前置、孤兒前綴 `99999999-…`→`b3b3b3b3-…`（夾具 INSERT 及 B02-11
  三處）。無其他改動。
- 新前綴無碰撞：全庫 grep，`b3b3b3b3` 只出現在 13 號檔與 finalqa
  證據內，無任何套件用作測試帳號或物件前綴。
- 自足性親手證實：13 單獨跑全新庫（不跑 11／12）B02 23／23 PASS；
  反序 13→12→11 亦 307／307。

### 2.2 測試強度（是否削弱安全斷言）——未削弱

- 上述 diff 證實：B02-06 與 B02-11 的斷言本體一行未動。
  B02-06 仍驗五項守衛拒絕（收藏／關注／改 profiles／發帖／發起對話）
  ＋他人不受影響＋錯誤訊息無結構資訊；B02-11 仍驗路徑驗證、派生、
  孤兒發現／清理、非 service_role 拒絕。測試總數維持 307 項，
  與階段 B 最終回歸同數，無 SKIP／NOT RUN（總計 307＝PASS 307）。
- 12 份 migration SHA 與 HEAD（`git ls-remote` 核對的分支 head）
  逐一比對完全一致；`supabase/` 其餘檔案除 `index.ts`（B 路）
  與 `REMOTE_APPLY.md`（C 路）外皆與 HEAD 一致；`branch/` 文件除
  `ROLLBACK.md`（C 路）外皆與 HEAD 一致；`TEST_PLAN.md` 與 HEAD
  完全一致（見 §2.6）。

### 2.3 順序依賴（B-FINAL-02）——通過

- 親手跑反序（13→12→11）：307／307，證實 13 不依賴 12／11。
- 親手跑基線後置探針：301／307，6 項 FAIL 與修復者所列逐項一致：
  B07-09b、G-01、R-27、R-35、R-48、R-88，皆為「基線須先跑」的
  既有限制（計數型斷言假設基線先跑的資料狀態；R-88 為 09 的
  INSERT 假設 E 的 auth.users 列不存在，但 11 已建立，報
  `users_pkey` 重複鍵；B07-09b 見 §6）。支援順序（基線先）不受影響，
  無新順序依賴引入。

### 2.4 Edge Function（B 路，B-FINAL-03）——通過

- F-BFINAL03-01 修復正確：親自 diff 舊版（HEAD，SHA `eb5cc0ba…`）
  與現版，僅 1 處——變數改名 `stillValid`→`getUserError`、兩條日誌
  訊息對調、加註解。現版邏輯：`!getUserError`（getUser 成功＝舊 token
  仍可驗證）印 `still verifies until expiry`，否則印 `invalidated`，
  語意正確。
- 親手重跑：`deno check` exit 0；`deno test` 35／35（14 pure＋21 mock）。
- 審查者自寫獨立探針（`review-edge-probes.test.ts`，6／6 PASS）：
  1. 缺 SERVICE_ROLE_KEY → 500，且未呼叫 `start_deletion_job`
    （fail-closed，零刪除寫入）。
  2. 缺 AUDIT_HMAC_KEY → 500，且未建立刪除任務。
  3. 缺 PUBLISHABLE_KEY（且無 ANON 後備）→ 500，且未建立刪除任務。
  4. body 偽造 `avatar_paths`／`user_id`（他人前綴、`../../etc/passwd`、
     遍歷、URL 編碼遍歷）被忽略：請求以本人身份完成 200，Storage
     DELETE 只含伺服器端派生路徑，偽造字串未出現在任何請求本體。
  5. `validateAvatarPath` 額外遍歷探針（原文抽取）：13 項畸形／越權
     路徑全拒（`..`、`..%2F`、子目錄、雙斜線、首尾空白、`..` 檔名、
     反斜線、他人前綴、絕對路徑等）。
  6. 本人合法單段檔名全數通過。
- 探針執行時實際印出 `old token still verifies until expiry`（mock
  getUser 恆成功），為 F-BFINAL03-01 的運行時佐證。
- mock 定位正確：`edge-func/README.md` 明確寫 mock 非真實 Supabase，
  並列 7 項 REMOTE TEST REQUIRED（含 T-V02-03／T-S0-02 端到端、
  再驗證信號實測、F-12 重試、真實 Storage／並行、部署前 CLI 驗證），
  未被標記為真實驗收。CORS `*` 觀察項留待協調員決定，本輪不改，
  同意此處理（Bearer 存 localStorage 非 cookie，跨站無法讀取；
  收緊來源屬部署／產品決策）。
- `start_deletion_job` 永不回傳 `failed` 的說法：已抽查 migration
  0010 原文概念——handler 尾端 fall-through 在現行 RPC 下不可到達，
  無「失敗任務被謊報成功」路徑；此為已檢查未發現缺陷項，同意。

### 2.5 既有安全修復是否回歸——未回歸

- 我重跑的兩輪完整回歸皆 307／307，含：F-01（R-65，07 套件內，
  S2 15／15：發起人與帖主偽造 `contact_revealed_at` 皆被拒）、
  F-25（第 6 輪第三輪 R-91～R-102，12／12）、F-23 遮罩（F23-*，
  38／38）、S0（9／9）、S2（15／15）、B01（39／39）、B04（29／29）、
  B05（19／19）、B07（28／28）。

### 2.6 遠端待驗證保留（C 路，B-FINAL-05）——通過

- `TEST_PLAN.md` 與 HEAD diff 為零：§264 REMOTE TEST REQUIRED
  清單（階段 B 彙總）未被刪減或改寫為已驗證。
- `REMOTE_APPLY.md`／`ROLLBACK.md` 的 diff 僅為 C 路宣稱的修正
  （三檔備份寫法、`--db-url`→`--remote`、pg_dump 至少 17、Q1–Q6
  套用後預期、部署前停止點、Docker 待確認探針、試還原做法、
  `pg_restore -l` 適用範圍修正、整庫還原警示）。
- Q1–Q6 預期值親自核對：18 張表名與 migration 的 `create table`
  清單逐一一致；政策 30／4、觸發器 60／85、函數 40、SECURITY
  DEFINER 16、索引 49、外鍵 29 皆與階段 B 實測
  `final-object-counts.txt` 一致。
- 來源抽查（官方文件，2026-12-03 親自查閱）：
  1. Supabase CLI 官方參考文件（supabase.com/docs/reference/cli/usage，
     `supabase db dump` 節）：「`--db-url` 等在 v3 仍可用但已棄用，
     v4 移除；用 `--remote`」屬實；「Runs `pg_dump` in a container
     with additional flags to exclude Supabase managed schemas.
     The ignored schemas include auth, storage…」屬實；「The default
     dump does not contain any data or custom roles.」屬實；
     `--dry-run`：「Prints the pg_dump script that would be executed.」
     屬實；`--remote=<ref|branch|url>` 屬實；`db push` 首次執行才建立
     `supabase_migrations.schema_migrations` 屬實（支持 Q4 補充說明）；
     `db push` 部署前一次確認、預設 No 屬實（支持停止點寫法）。
     三檔寫法（roles／schema／data）與 Supabase 官方知識庫
     「Transferring from platform to self-hosted」所列命令一致。
  2. PostgreSQL 手冊／官方 pg_dump README：pg_dump 須與伺服器同版
     或更新，舊版拒絕並報 `aborting because of server version mismatch`
     屬實（「至少 17」寫法正確）；純文字 dump 不能作為 `pg_restore`
     輸入（「The plain text output format cannot be used as input
     into pg_restore」）屬實，支持 `pg_restore -l` 只適用 `-F c` 的修正。
  3. Docker 待確認的處理正確：官方文件既寫 `db dump` 在容器跑
     pg_dump，舊指引寫「不需要 Docker」確實衝突；改為待確認＋
     `--dry-run` 探針、不自行安裝 Docker 的做法恰當。

## 3. D-FINALQA-01 驗證結果及建議

- **說法屬實**：16 號檔第 78 行註解自承 B07-09b 用「R-99 的 0096
  對話」，測試本體只做 INSERT，不自建對話；10 號檔第 181–189 行
  建立 `bbbbbbbb-0096-…`（accepted→closed，A 已評 B），16 的
  B07-09b 寫入同一對話的反向評價（B 評 A）。基線後置時 16 先於
  10 執行，對話不存在，INSERT 以 RLS 拒絕而 FAIL——我的
  baseline-last 重跑親自重現此 FAIL（`new row violates row-level
  security policy for table "reviews"`）。
- **建議：採選項 A**——接受「基線先」為必要執行順序，不改 16，
  並把此限制寫入 TEST_PLAN.md 已知限制。理由：依賴關係在 16 的
  檔頭註解已載明、支援順序下三輪皆 307／307、讓 16 自建夾具須複製
  10 的完整狀態（已發布帖子、發起人 B、帖主 A、accepted→closed、
  A 已評 B），有夾具漂移風險；選項 B 可留作日後測試硬化任務，
  非本輪驗收阻擋項。最終由用戶／協調員定案。

## 4. 發現的缺陷

**無缺陷。** P0／P1／P2／P3 皆無。無須派修復者，無須重審（除非
協調員另有要求）。

## 5. 觀察項（非缺陷，不阻擋驗收）

1. 修復者報告 `finalqa-results.md` §2.4 寫「6 項 FAIL 全在基線套件」，
   用詞不精確：其中 5 項在基線套件（R-27、R-35、R-48、G-01、R-88），
   另 1 項 B07-09b 在新套件 16（`16-b07-tests.sql`）。實質結論不受
   影響（皆為既有限制、支援順序全過），僅建議後續文件修辭時區分
   「基線套件 5 項＋16 號套件 1 項」。不列為缺陷。
2. 本地 `supabase/.temp/` 目錄為 CLI 暫存，與本輪修改無關，
   不影響審查。

## 6. 審查證據（本輪新增，皆在 `dbtest/stage-b/finalqa/`）

- 本報告：`review-finalqa-bfinal04.md`
- `review-run.log`、`review-swapped.log`（完整回歸，標準／反序）
- `review-standalone-13.log`、`review-baseline-last.log`（探針）
- `review-deno-check.log`、`review-edge-func-test.log`（Deno 重跑）
- `review-edge-probes.test.ts`、`review-edge-probes.log`（審查者自寫
  Edge Function 獨立探針，6／6 PASS）
- `review-probe-standalone-13.sh`、`review-probe-baseline-last.sh`
  （探針腳本副本，輸出路徑改為 `review-*`，修復者原腳本未動）
- `review-run-object-counts.txt`、`review-swapped-object-counts.txt`
- 唯讀比對用 clone：`/tmp/chasing-verify`（HEAD 唯讀複本，僅供
  diff／SHA 核對，未執行其中任何程式碼，未修改；可刪）

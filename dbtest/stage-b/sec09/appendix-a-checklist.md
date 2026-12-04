# 附錄 A：0014 實例化核對表（SEC-09 任務 4，A4 §0.3／附錄 A）

> 執行者填寫：SEC-09 實作工人 B（本輪唯一實作工人，亦為 0014 撰寫者）。
> 獨立性註記：A4 §0.3 第 4 項要求執行者與 0014 撰寫者為不同人；本輪僅有一名
> 實作工人，故由同一人填寫本表，另由回歸工人覆核（見最終報告）。
> 0014 檔案：`supabase/migrations/20261202000014_sec09_service_role_context_snapshot_timezone.sql`
> 0014 SHA：`cd0609104296e8cf7fab73002b7b1f2fe4c5b297`（`git hash-object`，2026-12-04 最終重測；初版 SHA `da8b34ae…`、1346 行，因 D-CORR-07／08／09 與 `precision` 保留字修正而變更，見下「修正紀錄」）
> 0014 行數：1367 行（初版 1346 行）。
> 0001–0013 凍結：12/12＋0013 SHA `2c4398f9` 一致（重建腳本 `check_freeze` 核對，見日誌）。

## 核對表

| 檢查項 | 0014 實際情況 | 影響的風險點／測試 |
|---|---|---|
| 0014 檔名／時間戳 | `20261202000014_sec09_service_role_context_snapshot_timezone.sql` ☑是 | — |
| 0001–0013 blob SHA 重核 | 12/12＋0013 一致 ☑是 | 全輪前提 |
| 新增表（名稱） | `event_context_aliases`、`venue_timezones`（2 張，RLS 皆開） | R-COMP-14、MC-02 |
| 新增欄位（表／欄位／NULL／DEFAULT） | `audit_log.actor_role`（可空）、`audit_log.detail`（jsonb，可空）；`conversations.created_by_role`（NOT NULL DEFAULT 'authenticated'，N1）；`user_favorites.snapshot_timezone`（可空）、`user_favorites.snapshot_time_precision`（可空） | R-COMP-01、MC-11／MC-12 |
| 修改既有欄位（表／欄位／前後定義） | 無（無 ALTER COLUMN 改型別／改 NULL 性；既有欄位皆不動） | R-COMP-02／03 |
| 新增函數（名稱／SECURITY DEFINER？／owner） | 8 個：`is_service_role`（普通，STABLE）、`resolve_event_canonical`（普通，STABLE）、`context_keys_for_canonical`（普通，STABLE）、`relink_post_event`（DEFINER，owner service_role）、`guard_event_context_aliases`（普通，觸發器函數）、`parse_snapshot_time`（普通，STABLE）、`backfill_favorite_snapshots_v2`（DEFINER，owner service_role）、`mark_legacy_snapshot_times`（DEFINER，owner service_role） | MC-02／MC-03／MC-27 |
| 同名覆寫函數（名稱／行為差異） | 9 個（CREATE OR REPLACE）：`guard_avatar_path`（豁免改 helper，其餘不動）；`guard_post_daily_limit`／`guard_conversation_daily_limit`／`guard_report_daily_limit`（豁免改 helper＋日邊界改雙重 AT TIME ZONE 'UTC'；上限 35／15／10、建議鎖 20261214 不動）；`cleanup_audit_logs`（僅授權檢查改 helper，其餘逐字保留）；`guard_post_event_link`（一般使用者規則不變；service_role 直接改 event_id 改為 [F14_CTX_RELINK] 拒絕）；`guard_conversation_context_daily_limit`（A1＋A2＋A5 三合一：UTC 日邊界、standalone K=2、版本化改寫禁令、canonical 等價鍵歸併）；`protect_favorite_snapshot`／`force_favorite_snapshot_defaults`（覆蓋 snapshot_timezone／snapshot_time_precision 兩新欄，其餘逐字保留＋D-CORR-04） | §3.3、MC-16 |
| 新增觸發器（名稱／表／時機／字母序位置） | 1 個：`trg_event_context_aliases_guard`（event_context_aliases，BEFORE INSERT OR UPDATE OR DELETE）。其餘守衛沿用既有觸發器名（同名覆寫函數），字母序不變（見 MC-10） | R-COMP-05、MC-10 |
| 新增索引（名稱／欄位／WHERE 條件／唯一？） | 5 個：`idx_audit_log_actor_role`（actor_role）、`idx_audit_log_action_created`（action, created_at）、`idx_event_context_aliases_canonical`（canonical_event_id）、`event_context_aliases` PK（alias_event_id，隱含）、`venue_timezones` PK（city，隱含）。無部分唯一索引、無 WHERE 條件 | R-COMP-04、MC-09 |
| 新增／修改政策（表／角色／條件） | 1 個：`venue_timezones_select_all`（SELECT，using (true)，全角色可讀）。`event_context_aliases` 啟用 RLS、無政策（僅 service_role 經函數寫入）。既有政策皆不動 | MC-02 |
| 新增／修改授權（GRANT／REVOKE 逐條） | 顯式逐物件（無 ON ALL）：`is_service_role` EXECUTE 授予 anon／authenticated／service_role；`event_context_aliases` REVOKE ALL FROM anon, authenticated，GRANT（寫入）僅 service_role 經函數；`venue_timezones` SELECT 授予 anon／authenticated（？見下註），寫入權 REVOKE；`relink_post_event`／`backfill_favorite_snapshots_v2`／`mark_legacy_snapshot_times` EXECUTE 僅 service_role；`v_context_key_audit` SELECT REVOKE FROM anon, authenticated，僅 service_role。無廣義 GRANT（靜態閘門已核） | R-COMP-10／14、MC-18 |
| 新增 CHECK／FK（FK 的 ON DELETE 動作） | CHECK：`audit_log.actor_role`（5 值枚舉）、`conversations.created_by_role`（3 值枚舉）、`user_favorites.snapshot_time_precision`（7 值枚舉）、`user_favorites` 一致性 CHECK（starts_at 非 NULL 時須有時區＋exact／assumed_kst，或 precision='client_supplied'）、`event_context_aliases`（alias ≠ canonical）。FK：無新增；外鍵維持 29（28 RESTRICT＋1 既存 CASCADE `retention_exceptions_log_id_fkey`，0001–0013 既有、0014 未引入；MC-17 以 allowlist 驗證） | R-COMP-07、MC-17 |
| 回填函數（名稱／冪等？／owner／授權） | `backfill_favorite_snapshots_v2`（冪等：重跑 filled=0；單列失敗計 errors 不中斷；owner service_role；EXECUTE 僅 service_role）；`mark_legacy_snapshot_times`（冪等：只標示 starts_at 非 NULL 且 precision IS NULL 的列為 assumed_kst／Asia/Seoul，不改數值；owner service_role）。舊 v1 函數凍結、不 REVOKE（D-PEND-05 待決） | §2.4、MC-13／MC-19 |
| 回填是否在檔內自動執行 | 部分是：`mark_legacy_snapshot_times()` 在 0014 文末呼叫一次 ☑是。`backfill_favorite_snapshots_v2` 不在檔內自動執行（須 events 資料，由 A03／操作者呼叫）——檔外步驟＋檢查清單見 A3 §8（回填呼叫方式與冪等驗證 B05-07／S09SNAP-15／16） | R-COMP-15、MC-12 |
| 觸及 D06／D11 範圍？ | ☐否（靜態閘門 MC-23 通過：無活動註冊表、event_id 無 FK、無結構化情境欄位、前綴僅 evt:／standalone:、無 Artist UUID 異動） | MC-23 |
| 預期物件計數變化 | 函數＋8（42→50，其中 DEFINER＋3）；觸發器 distinct＋1（62→63，event 列 89→92，以 tgtype 位元計）；索引＋5（遷移層 51→56；實庫 58，另 2 個為測試 scaffolding：test_results_pkey、test_b02_jobs_pkey）；政策＋1（34→35）；表＋2（遷移層 18→20；實庫 24，另 4 張為測試 scaffolding 表）；視圖＋1（0→1，v_context_key_audit）；外鍵＋0（29）；SECURITY DEFINER＋3（17→20）。MC-02 以遷移層計數驗證（排除 scaffolding 表），使 standard／baseline-last 兩種順序預期一致 | §3.2、MC-27 |
| 不適用的風險點（逐項劃除＋理由） | R-COMP-03：0014 不寫生成列 party_lo／party_hi，不 DROP 之（MC-08 雜湊含生成列值，一致即未動）。R-COMP-07：無新 FK、無 CASCADE。R-COMP-16：無 CREATE INDEX CONCURRENTLY；回填為逐列迴圈＋單列例外捕捉（MC-19 量測耗時）。其餘風險點皆適用，已對應測試。 | §1.3 |
| 不適用的 MC 項（逐項劃除＋理由） | MC-12（N2 策略）：0014 未新增任何須 N2 分步回填的欄位；唯一 NOT NULL 新欄 created_by_role 採 N1（見 MC-11）。其餘 MC 項皆適用。 | §4 |

## A4 原文修正（實例化後發現，須以實測為準）

1. **A4 §3.2「主庫預期：視圖 0（0014 不得新增視圖）」不適用。**
   0014 依 A2 設計新增唯讀視圖 `v_context_key_audit`（R-85 已同步更新為「恰 1 個」，
   見 08 號檔；MC-03 預期為 1 個）。視圖為唯讀、REVOKE SELECT 予 anon／authenticated、
   僅 service_role 可讀，不繞過 RLS 審查。
2. **A4 §2.4 第 3 項「回填重跑第二次 filled／removed 皆為 0」與 0012 v1 實作不符。**
   removed 列標題保持 NULL，重跑會再次計為 removed（B05-08 實證，PASS）。
   實例化預期：重跑 filled=0、removed 重計（動態預期）、errors 不變。
   MC-19／S09SNAP-15／16 皆按此實作。
3. **A4 §3.2「主庫預期：表 18＋（0014 新增表數；預期 0）」不適用。**
   0014 依 A2／A3 設計新增 2 張表（過渡別名表＋場館時區表），主庫預期為 20。
4. **A4 §1.2「0012 快照欄位 9 個內容欄位」之外的 0014 新欄：**snapshot_timezone／
   snapshot_time_precision（見上表）。0012 勘誤（快照守衛在 0012 非 0006、四欄
   不存在）見 0014 檔頭 D-CORR 註記。

## 修正紀錄（2026-12-04 standard 輪後，初版 SHA `da8b34ae…`、1346 行 → 修正版 SHA `1c19f024…`、1359 行 → 最終版 SHA `cd060910…`、1367 行）

1. **D-CORR-07（0014 致命缺陷）：`is_service_role()` 三分支的 (a) `current_role` 在 SECURITY DEFINER 守衛內恆為真。**
   全部日限額／情境守衛皆為 SECURITY DEFINER（owner service_role）；`current_role`（＝`current_user`）
   在 DEFINER 函數內切換為擁有者，故守衛內 (a) 恆為真，全部守衛豁免，致 B07-14a 等 28 項基線 FAIL、
   `created_by_role` 全標 service_role、SR-LOCAL-06 對帳不符。修復：helper 改為 R02 雙條件
   （JWT role（b）或 session_user（c））；(a) 在生產路徑與 (b)＋(c) 完全重疊、無損失。
   SR-LOCAL-02 純 (a) 案例改預期 FALSE；SR-LOCAL-01 保留為四值實證紀錄。
2. **`precision` 為 PostgreSQL 保留字（0014 致命語法錯誤）。**`parse_snapshot_time` 的
   `returns table (starts_at timestamptz, timezone text, precision text)` 於 L1094 語法錯誤，
   致快照段三函數未建立（parse_snapshot_time、backfill v2、mark_legacy 缺失），S09SNAP-01～17／19
   與 B05-07／08／12-v2 全 FAIL。修復：輸出欄改名 `time_precision`（0014 三處；19 號檔 29 處
   `r.precision`→`r.time_precision`）。另重建腳本新增 `run_file()` fail-fast，套用失敗即停輪，
   避免漏套後半段仍繼續跑。
3. **17 號檔對話 owner ≠ 帖作者（0003 F-02 守衛）。**夾具作者 1607／1608→U20、1612→U22；
   測試 owner 14y、14z（三處）修正；全量驗證 22 條對話 owner＝帖作者。
4. **21 號檔測試預期修正。**MC-02：表／索引排除 4 張 scaffolding 表（遷移層表 20／索引 56；
   觸發器 event 列改 tgtype 位元計，預期 92）；MC-17：28 RESTRICT＋1 既存 CASCADE allowlist；
   MC-23：`%registry%` 排除既存 `audit_hmac_key_registry`。
   **MC-05 重寫**：tester 建帖不得自帶 event_id（guard_post_event_link 擋；原錯誤 `[F14_CTX_TAMPER]`）、
   對話 owner 須為帖作者、帖子須發布、訊息須待對話 accepted——改為 tester 建無連結帖→service_role
   連結 event＋發布→U81 向作者 U80 發起對話→擁有人接受→發訊息→收藏；
   MC-06(c) 為 MC-05 失敗的連鎖反應（對話不存在致 FK 違規），無須改。
   B07-14e／14h／14j／14r 皆為 (a) 失效的連鎖反應（14d 第 16 條竟寫入成功致唯一索引衝突、計數超標），
   修復後應自行恢復，無須改。
5. **18 號檔 SR-LOCAL-08。**移除未用 `declare g int;`（與 `generate_series` 欄別名 g 衝突）；
   主測試段加「先檢查前段是否已記 FAIL」防重（避免主鍵衝突中斷本檔）。
6. **視圖異常 116 筆（MC-24，standard 輪）：已定位三因並修正。**見 D-CORR-09 與 MC-24／PAR-08 計數修正。
7. **D-CORR-08（0014 CHECK 缺陷）：`chk_snapshot_time_consistency` 的 NULL 傳播漏洞。**
   `precision = 'client_supplied'` 在 precision 為 NULL 時得 NULL，`FALSE OR FALSE OR NULL`=NULL，
   CHECK 視 NULL 為通過，致無時區 starts_at 竟寫入成功（S09SNAP-19 實測）。修復：precision 比較
   以 `coalesce(..., '')` 包裹，使 NULL 視為 FALSE。
8. **D-CORR-09（0014 視圖缺陷）：`v_context_key_audit` 別名檢查未跟傳遞鏈。**
   原寫法以「鍵事件 ≠ 當下 canonical 且鍵事件不在當下 canonical 的直接別名列」判定，別名鏈
   A→B→C 時舊對話鍵 evt:A 被誤判異常（14y 實測）。修復：雙邊皆經 `resolve_event_canonical`
   解析後以 `IS DISTINCT FROM` 比較；`p.event_id` 為 NULL（已斷開連結，14ab）時不判異常。
9. **backfill v2 定位錯誤（0014 致命缺陷）：`user_favorites` 無 `id` 欄。**
   v2 兩處 UPDATE 誤寫 `where id = r.id`（v1 用 `(user_id, event_id)` 定位），致每列皆錯、
   filled=0／errors=81。修復：改為 `where user_id = r.user_id and event_id = r.event_id`。
10. **重建腳本 `run_file()` 無限遞迴（2026-12-04 修正後首輪即暴露）。**
    函數體誤寫為遞迴呼叫自身（psql 呼叫缺失），首個 `run_file` 即遞迴至堆疊溢出、子 shell
    靜默死亡，主流程空跑、物件計數全 0。修復：補上 `psql -v ON_ERROR_STOP=1 -d "$1" -U "$2" -f "$3"`。
11. **02b 夾具與新 K=2 規則衝突。**B→A 同日 5 則未連結對話逾 K=2（run1 因 (a) 失效矇混）。
    修復：分三批寫入，每批後由 service_role 將 created_at 移為昨日（protect_created_at 豁免
    service_role；F-25 強制 tester 建對話 created_at=now()）。**02c 夾具直接改 event_id 被 RELINK 擋。**
    修復：條件式——有 relink 函數（0014）用 `relink_post_event()`，否則（0013）直接 UPDATE。
12. **次級庫（scenb／scale／drill）02b 夾具 `\c` 指向主／對照庫（run1 亦同病）。**
    修復：`build_schema()` 按目標庫名即時生成 02b 複本，不再沿用 sql／sql-ctrl 複本。
13. **MC-24／PAR-08 視圖計數錯誤。**`count(*)` 計全部對話列（130 筆），非異常列；修復：加
    `where anomaly is not null`。**PAR-07 別名不存在。**relink 無對話帖子不寫別名列，b→a 別名
    根本不存在，兩會話本屬不同情境；修復：service_role 直接寫入別名列。**MC-21(b) JSON 雙引號
    被 shell 吃掉。**`'["x"]'::jsonb` 在雙引號 shell 字串內提前終止；修復：改用 `jsonb_build_array('x')`。
14. **SR-LOCAL-04(b) RLS 靜默 0 列。**U30 改 U31 的帖，RLS UPDATE 政策僅允改自己的帖，守衛未觸發；
    修復：改前切換為帖作者 U31。**SR-LOCAL-06 G-19 探針孤兒列。**G-19 建對話後即刪，稽核列保留，
    致對帳差 1；修復：排除該已知探針 UUID。**SR-LOCAL-08 污染 U30 日額度。**16 則 service_role
    對話皆記在 U30 名下，致 SR-LOCAL-12 被 15 條總上限擋；修復：發起人改用未使用的 U32。
    **SR-LOCAL-07 偽造鍵未還原。**修復：驗證後把 context_key 還原為原值。
15. **B05-16／19、S09SNAP-17 覆寫值與舊值相同（無變化、守衛不觸發）。**timezone／precision 覆寫值
    改為不同值（Asia/Tokyo／time_unknown）。**14v 發起人共用。**14u 已用 (U20,U21) 對佔滿 K=2；
    修復：14v 發起人改 U22、帖 1605 作者改 U20。**14z owner 誤寫。**重申請 owner 改 U21（帖作者）。
    **14r 預期 13 非 14。**14o 翻轉後舊對話移為昨日，不計入今日。
16. **TZ 種子帖 id 型別與 UUID LIKE。**字串拼接 id 須顯式 `::uuid`（20 號檔 6 處、並行腳本 PAR-10 1 處）；
    UUID 欄 LIKE 改 `id::text like`（3 處）。**TZ-03 時段依賴。**僅 00:00–15:00 UTC 能區分；
    15:00–24:00 UTC 時 KST 已是次日，對照庫亦 PASS；dual-compare 接受主 PASS＋對照 PASS 並註明。
17. **對照庫 15 號檔 abort（頂層 GRANT／REVOKE）與 B05-01／02 回滾連鎖。**
    B05-12-v2 頂層 GRANT／REVOKE 改條件式 DO 區塊；B05-01 precision 斷言、B05-02 INSERT 改為
    欄位存在時才驗／才寫，否則跳過（對照庫 0013 無此欄）。**MC-22 RLS 計數。**tester 計數只見自己
    1 筆；修復：計數改由 service_role 執行；探針建帖去 event_id（tester 自帶 event_id 會被擋）。
18. **R-35 加入雙庫比對允許清單。**0014 增加稽核列（豁免／relink／別名皆寫列），主庫管理員可見
    稽核列由 1 筆增為 6 筆，屬設計預期；R-27／R-48／G-01／R-88 在兩庫皆真通過（非預期 FAIL），
    基線實為 405／409、僅 R-35 為已知接受 FAIL。

## 註

- `venue_timezones` 的 SELECT 授權：0014 檔頭註記為「RLS＋SELECT 政策 using (true)
  ＋REVOKE 寫入權（authenticated）」；MC-18 以實測為準（authenticated 有 SELECT、
  無 INSERT）。anon 是否有 SELECT 由實測判定（政策 using (true) 對全角色生效，
  但 0007 預設授權是否授予 anon SELECT 須以 MC-02／MC-18 的 catalog 查詢為準）。
- 本表由 0014 撰寫者填寫；回歸工人覆核後簽署（覆核結果見最終報告）。

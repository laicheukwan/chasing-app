# CHASING SEC-09 獨立審查報告（審查工人，親手重跑）

> 審查工人（與實作工人 B 不同 Agent）｜分支 `v0.2-accounts-sync`｜基線 HEAD `0a3b82c9`，工程基線 `0b92fa7a`
> 審查日期：2026-12-04｜PostgreSQL 17.12｜Deno 2.9.8
> 審查對象：migration 0014（SHA `cd0609104296e8cf7fab73002b7b1f2fe4c5b297`，1367 行）、設計文件 `sec09/01～05`、實作者最終報告、附錄 A
> 方法：親手重跑完整回歸（標準輪＋反序輪，全新隔離庫）＋親手跑 `deno check`／`deno test`＋全文閱覽 0014（1367 行）＋自寫探針 1 支。**未引用實作者的日誌或結論作為證據**；以下數字皆為審查員親測。

## 結論：CONDITIONAL PASS

- 完整回歸親手重跑結果與實作者宣稱**完全一致**（標準輪與反序輪逐套件數字皆同，見 §1）。
- 凍結、安全、範圍、REMOTE TEST REQUIRED、兩道閘門皆核對通過（見 §2～§5）。
- 發現 **1 項 P2 缺陷**（D-REV-SEC09-01，見 §6）：`relink_post_event()` 在「已是別名的 event_id 再次 relink」時靜默丟失新等價關係，跨帖限額拆分重現。須修復並重跑標準輪回歸後方可轉 PASS。
- 另有 2 項 P3 觀察項（§7），不須重跑回歸。
- R02 §5.2／§5.3／§5.4 的已知殘留（R-1～R-4）仍保留，未擴大（見 §8）。

## 1. 親手重跑結果

### 1.1 執行方式

- 工具：`dbtest/rebuild-sec09.sh` 的複本（僅改 LOGD 為 `dbtest/stage-b/sec09/review/`、日誌前綴為 `sec09-review-`，測試邏輯一字未動；用後已刪除）。
- 環境：同一叢集（`/var/lib/postgresql/testdata`，port 5433，socket `/tmp`），全新重建 `chasing_sec09`（0001–0014）＋對照庫 `chasing_sec09_ctrl`（0001–0013）＋場景 B／規模檔／演練庫。
- **首次重跑作廢**：審查員第一輪標準輪與另一並行回歸工人（run3，`rebuild-sec09-run3.sh all`）撞庫——兩輪共用同一叢集與同一批庫名，執行中出現 `FATAL: database "chasing_sec09" does not exist`、前置 FK 失敗，結果為 400 PASS／7 FAIL（含 B04-18、G-01、G-19、B07-PAR-05、MC-02）。該輪結果**不採信**，僅作教訓記錄：共享庫名使兩輪不可並行（見 §7 觀察項 O-2）。待 run3 全部四輪完成後，審查員重新乾淨重跑以下兩輪。

### 1.2 標準輪（乾淨重跑，與實作者一致）

| 套件 | 審查員實測 | 實作者宣稱 | 一致 |
| --- | --- | --- | --- |
| 基線（不含新套件，343 項） | 342 PASS／1 FAIL（R-35，已知接受） | 342／1（R-35） | ✓ |
| B07-14u～14ad | 10／0 | 10／0 | ✓ |
| PAR-06～09＋TZ-05＋MC-21 | 6／0 | 6／0 | ✓ |
| SR-LOCAL-01～13 | 13／0 | 13／0 | ✓ |
| S09SNAP-01～20 | 18／0／2 NOT RUN（18／20） | 18／0／2 NOT RUN | ✓ |
| TZ-01～07 | 7／0 | 7／0 | ✓ |
| MC-01～28（本庫） | 17／0／1 SKIP（MC-12） | 17／0／1 SKIP | ✓ |
| MC-16／28 雙庫比對 | PASS | PASS | ✓ |
| MC-07／08／11（場景 B） | 3／0 | 3／0 | ✓ |
| MC-19（規模檔 10,000 列） | PASS（首跑 filled=10,000／filled_exact=10,000／errors=1，耗時 ~72 秒；重跑 filled=0） | PASS（同數） | ✓ |
| MC-22／25／26（演練） | 3／0 | 3／0 | ✓ |
| MC-27 文件檢查 | PASS | PASS | ✓ |
| test_results 總列數 | 409 列（405 PASS／1 FAIL／1 SKIP／2 NOT RUN，與實作者總數一致） | 405／1／1／2 | ✓ |

- 唯一 FAIL 為 R-35（管理員看到 audit_log 6 筆，預期 1）：雙庫比對證實對照庫 R-35 PASS、主庫 R-35 FAIL，屬 0014 增加稽核列的設計預期，已列入允許清單。
- TZ-03 本輪為「無法區分（主 PASS／對照 PASS）」：執行時段為 15:00–24:00 UTC，KST 已是次日，對照庫亦不計入種子；雙庫比對程式接受此情形，設計文件已載明時段依賴，非缺陷。

### 1.3 反序輪（乾淨重跑，與實作者一致）

| 套件 | 審查員實測 | 實作者宣稱 | 一致 |
| --- | --- | --- | --- |
| 基線 | 319 PASS／21 FAIL | 319／21 | ✓ |
| B07-14u～14ad | 10／0 | 10／0 | ✓ |
| PAR-06～09＋TZ-05＋MC-21 | 6／0 | 6／0 | ✓ |
| SR-LOCAL-01～13 | 12／1（SR-LOCAL-13，連帶） | 12／1 | ✓ |
| S09SNAP-01～20 | 18／0／2 NOT RUN | 18／0／2 NOT RUN | ✓ |
| TZ-01～07 | 7／0 | 7／0 | ✓ |
| MC-01～28（本庫） | 16／1（MC-04，連帶）／1 SKIP | 16／1／1 | ✓ |
| MC-16／28 | PASS | PASS | ✓ |

- 21 項基線 FAIL 中 16 項為已知基線順序假象（G-05、G-07、G-14、G-16、R-101、R-102、R-12、R-15、R-26、R-32、R-41、R-45、R-51-SR、R-84、R-96、R-99），與實作者清單**逐項相同**；對照庫反序亦有同一批失敗，MC-16／28 通過為證。其餘 5 項為已知接受項（R-27、R-35、R-48、G-01、R-88 之一部）。
- 實作者報告稱反序「380／23」：審查員按套件加總為 388 PASS／23 FAIL；差異為套件分類重疊計數（B05-12-v2、MC-16／28 寫入時點），test_results 實列與 FAIL 清單兩輪皆一致，數字本身無出入，不列為缺陷。

### 1.4 Deno（親手跑）

- `deno check supabase/functions/*/index.ts`：PASS（Deno 2.9.8，`review/deno-check.log` 無錯誤）。
- `deno test`（`dbtest/stage-b/edge-func`）：**52 passed／0 failed**，與實作者一致。

### 1.5 物件計數（親手量測，兩輪皆同）

| 項目 | 主庫（0001–0014） | 對照庫（0001–0013） | 實作者宣稱 | 一致 |
| --- | --- | --- | --- | --- |
| 表（遷移層） | 20 | 18 | 20／18 | ✓ |
| 政策 | 35 | 34 | 35／34 | ✓ |
| 觸發器 distinct／event 列 | 63／92 | 62／89 | 63／92、62／89 | ✓ |
| 函數 | 50 | 42 | 50／42 | ✓ |
| 索引（遷移層） | 56 | 51 | 56／51 | ✓ |
| 外鍵 | 29（28 RESTRICT＋1 既存 CASCADE） | 29 | 29 | ✓ |
| SECURITY DEFINER | 20 | 17 | 20／17 | ✓ |
| 視圖 | 1（`v_context_key_audit`） | 0 | 1／0 | ✓ |

## 2. 安全審查

### 2.1 夾具隔離：有效

- 02b 夾具分三批寫入、每批後由 service_role 將 `created_at` 移為昨日（避開新 K=2 規則）；02c 夾具以 `relink_post_event()`（有 0014 時）或直接 UPDATE（對照庫 0013 時）條件式寫入 event_id。兩處改動皆為配合新規則的夾具適應，非斷言放水。
- 各套件 UUID 命名空間獨立（`aaaaaaaa-14xx`／`bbbbbbbb-14xx`／`aaaaaaaa-18xx`／`aaaaaaaa-80xx` 等），乾淨重跑兩輪皆重現實作者數字，未見跨套件污染。
- 附帶教訓見 §7 O-2（程序層並行撞庫，非夾具問題）。

### 2.2 測試強度：未削弱（抽查皆通過）

- **B07-14o 翻轉**：確為修復定義本身，非放水。測試檔註明「SEC-09 翻轉（修復的定義本身；待 PM 批准，見 D-PEND-02）」，三段式斷言嚴格：直接改 event_id → `[F14_CTX_RELINK]` 拒絕、值不變、無稽核列；走 `relink_post_event(A→B)` 成功，別名列＋兩列稽核列皆有，舊對話鍵不變；關閉舊對話後同日新申請 → `[F14_CTX_DAILY]` 拒絕（別名歸併）。標準輪 14o PASS。D-PEND-02 的 PM 批准仍待決，見 §8。
- **B07-14l／14f～14t**：斷言原樣。抽查 14l：未連結帖子兩帖皆以 `standalone:<post_id>` 放行，同一帖第 2 條被 `[F14_CTX_DAILY]` 拒絕；抽查 14f：同對同情境第 2 條被 `[F14_CTX_DAILY]` 拒絕。標準輪 14f～14t 全數 PASS。
- **Reviews 17 項分流**：定義見 TEST_PLAN.md（4 項轉暫停期否定測試 R-50／R-53／R-99／B07-09b；2 段拆分改寫 R-102 reviews 段／B07-09e 後半；4 項維持否定方向、拒絕層改為權限層 R-52／R-54／B07-09a／B07-09g；3 項分流至 service_role 對照 R-51-SR／R-82-SR／R-83-SR；4 項＋S0 組保留 R-101／B07-09c／09d／09f）。標準輪 17 項全數 PASS（審查員以基線統計排除法＋反序庫逐項查詢核對；反序輪中 R-99／R-102／R-51-SR FAIL 屬 16 項已知順序假象之一部）。
- **F-01 R-65**：標準輪 PASS（基線唯一 FAIL 為 R-35）；反序庫查詢亦 PASS。
- **F-25 R-91～R-102**：標準輪全數 PASS；反序輪中 R-96／R-99／R-101／R-102 FAIL 屬已知順序假象，R-91～R-95／R-97／R-98／R-100 仍 PASS。
- **F-23 38／38**：標準輪與反序輪皆 38／38 PASS（F23-01～36＋LIM-01／02）。
- **MC-05 重寫**：仍測完整寫入路徑（建帖→service_role 連結活動＋發布→建對話派生 `evt:mc-05-event`→擁有人接受→發訊息→收藏），僅改為符合新守衛的合法路徑（tester 不得自帶 event_id、對話 owner 須為帖作者、帖子須發布），非削弱。
- **B05-16／19、S09SNAP-17 覆寫值改為不同值**（Asia/Tokyo／time_unknown）：原寫法以舊值覆寫舊值、守衛不觸發，屬測試修正，非放水。

### 2.3 `is_service_role()` 三路徑：正確，fail-closed 未變 fail-open

- 實作（0014 L143–152）：普通 SQL 函數（STABLE，`search_path = public`），雙條件——(b) `coalesce((auth.jwt() ->> 'role'), '') = 'service_role'` 或 (c) `session_user = 'service_role'`；**不讀 `current_role`**。D-CORR-07 的修正正確：SR-LOCAL-01 四值探針實證 `current_role` 在 SECURITY DEFINER 守衛內讀到的是擁有者 service_role，(a) 分支恆為真、不可用；初版三分支致 28 項基線 FAIL 的教訓已確實修正。
- 直連路徑：(c) 成立。API 路徑（PostgREST 以 service_role JWT 時必 SET ROLE service_role）：(b) 成立。一般使用者經 API：JWT role 為 `authenticated`、session_user 恆為 `authenticator`，兩分支皆假。偽造面：(b) 須 GoTrue 簽發的 JWT，(c) 須 DB 層 service_role 登入權限，皆不可由 API 使用者偽造。
- API 模擬的真實性：SR-LOCAL 以 authenticator 連線＋SET ROLE＋`app.role='service_role'` 模擬 PostgREST 收 service_role JWT 後的狀態；`auth.jwt()` stub（00-setup.sql）確以 `app.role` 拼出 JWT 形狀，模擬機制與 stub 設計一致。SR-LOCAL-01～13 標準輪 13／13 PASS。
- 真實 PostgREST 實證仍待遠端（SR-API-01～04，見 §4）。

### 2.4 新增權限漏洞：無

- 全部 GRANT／REVOKE 皆逐物件顯式（見 §5），無 `ON ALL TABLES／FUNCTIONS`（grep 0 命中；第 0 輪靜態閘門 (e) PASS）。
- `event_context_aliases`：RLS 啟用、無政策（預設拒絕）；`REVOKE ALL FROM anon, authenticated`；寫入僅 service_role 經 `relink_post_event()`。審查員以 catalog 核對：anon／authenticated 無任何權限。
- `v_context_key_audit`：唯讀視圖（join 視圖，不可寫入）；`REVOKE SELECT FROM anon, authenticated`，僅 service_role 可讀。見 §7 O-1（authenticated 殘留無效的 awd 權限位，觀察項）。
- `venue_timezones`：SELECT 政策 `using (true)`（參考資料，客戶端解析器查詢用）；寫入權已收回 authenticated；實測 anon／authenticated 僅 SELECT。
- `relink_post_event`／`backfill_favorite_snapshots_v2`／`mark_legacy_snapshot_times`：EXECUTE 僅 service_role（另 `REVOKE ... FROM public, anon, authenticated`）。
- `is_service_role`／`resolve_event_canonical`：EXECUTE 授予全角色（含 PUBLIC 預設授權）。前者為唯讀布林判斷，後者為普通函數、受 RLS 約束（非 DEFINER，呼叫方看不到別名表列時即回傳原值），無資訊洩漏面。
- `guard_post_event_link` 沿用 `current_user`（普通函數，非 DEFINER，經 API 的 service_role 寫 event_id 不受影響，R02 §5.1 已核）；service_role 直接改寫有對話帖子的 event_id 須經 `relink_post_event`，否則 `[F14_CTX_RELINK]` 拒絕。`app.relink_via_procedure` 標記可由 service_role 會話自行設定——檔案已明言「標記是程序護欄、不是安全邊界」，service_role 本為受信管理角色，且任何改寫皆由守衛寫稽核列，無靜默改寫；不列為缺陷。
- `cleanup_audit_logs`：授權改為 helper＋保留 `postgres` 直連分支＋`is_admin()` 分支；其餘邏輯未動。`mark_legacy_snapshot_times` 另允 `session_user = 'postgres'`（遠端 `db push` 以 postgres 執行），postgres 本可繞過一切權限檢查，不擴大攻擊面。

### 2.5 資料遺失：無

- **回填 v2**：定位已修正為 `where user_id = r.user_id and event_id = r.event_id`（`user_favorites` 無 `id` 欄，初版誤寫致 filled=0／errors=81）；規模檔實測首跑 filled=10,000／filled_exact=10,000／errors=1，重跑 filled=0，冪等；單列失敗計 errors 不中斷。
- **快照三欄**：`snapshot_timezone`／`snapshot_time_precision`＋`snapshot_starts_at` 由 `parse_snapshot_time()` 統一決定；CHECK 約束經 D-CORR-08 修正（`coalesce(precision, '')` 包裹，NULL 不再穿透）；S09SNAP-01～17／19 標準輪全數 PASS。
- **修正機制**：`correct_legacy_snapshot_times` 依 D-PEND-13 未建（S09SNAP-18 NOT RUN 保留）；`mark_legacy_snapshot_times()` 只標示 assumed_kst／Asia/Seoul、不改數值、冪等；0014 文末呼叫一次（新鮮庫回傳 0；場景 B 庫 MC-08 證實既有列雜湊一致、無 NULL 化）。
- **既有欄位**：無 `ALTER COLUMN` 改型別／改 NULL 性；`conversations.created_by_role` 採 N1（NOT NULL＋DEFAULT 'authenticated'），既有列皆得預設值（MC-11 PASS）。

### 2.6 0001–0013 凍結：13／13 親手核對一致

審查員以 `git hash-object` 逐檔量測：0001 `9d8d3937`、0002 `aaa03983`、0003 `784fb423`、0004 `962eb1b8`、0005 `1f06d50a`、0006 `7953a708`、0007 `9d1923f6`、0008 `c69f8561`、0009 `28bdfa6d`、0010 `99a003ca`、0011 `58ee58b5`、0012 `51c15884`、0013 `2c4398f9`。另重建腳本內 `check_freeze` 於審查員兩輪皆通過。

## 3. 範圍審查（D11 暫緩範圍）：未觸及

- 第 0 輪靜態閘門（MC-23）審查員親跑：9 項全數 PASS——無活動註冊表、posts.event_id 無 FK、無結構化情境欄位、情境鍵前綴僅 `evt:`／`standalone:`、無廣義 GRANT、posts.event_id 改寫僅在 `relink_post_event` 內（1 處）、無 Artist UUID 異動、無 DROP 凍結物件／schema_migrations 操作、無 A03／正式採集內容。
- 0014 全文 grep：`evt-<slug>` 只出現於檔頭註解「不把 evt-<slug> 寫入 posts.event_id」（禁令本身）；程式碼內無 `evt-` 前綴。`event_context_aliases` 只存兩欄身份對照＋原因，不存活動元數據、不做存在性檢查、不同步 events.json——為過渡別名表，非 Registry（MC-23 (a) PASS）。
- 未建 Event Registry、未建 A03 Edge Function（`sync-favorite-snapshots` 只見於註解「本輪不建」）、未改 KST 日（四處日邊界皆為雙重 `AT TIME ZONE 'UTC'`、「每日」維持 UTC）、未改正式採集。
- D-PEND-01～18 皆寫入 0014 檔頭列為待決策，未自行定案。

## 4. REMOTE TEST REQUIRED：完整保留

審查員逐項核對，皆維持 NOT RUN／BLOCKED，未被寫成已驗證：

| 項目 | 保留位置 | 狀態 |
| --- | --- | --- |
| CORS R-01～R-06 | TEST_PLAN.md L337、L341（明細見 `sec08/04-cors-design.md` §5.3） | NOT RUN |
| 遠端套用（0001–0014，D-7 未定） | TEST_PLAN.md L331 | NOT RUN |
| 回填（B01／B05／0013 已有對話列） | TEST_PLAN.md L331 | NOT RUN |
| Vault／Secrets 金鑰存放 | TEST_PLAN.md L331 | NOT RUN |
| A02 端到端 T-V02-03／T-S0-02 | TEST_PLAN.md L331、L339 | NOT RUN |
| Resend 階段一真實郵件 | TEST_PLAN.md L331、L335 | BLOCKED |
| T-F18-REMOTE-01 | TEST_PLAN.md L335 | NOT RUN |
| T-F23-FE-01 | TEST_PLAN.md L335 | NOT RUN |
| SR-API-01～04 | `sec09/01-servicerole-design.md` L380–381、L430–433 | REMOTE TEST REQUIRED |
| S09SNAP-20（兩路徑一致，待 A03） | `sec09/03-snapshot-design.md` L527、L529；測試 NOT RUN | NOT RUN |

## 5. A4 兩道閘門與 R-COMP-10：皆落實

- **MC-23**：第 0 輪靜態閘門 9／9 PASS（審查員親跑，見 §3；任一失敗即全輪停止的機制未被觸發）。
- **MC-15**：標準輪 PASS（MC 套件 17／0；`posts.event_id` 稽核：非法前綴 0 筆、空白 0 筆、近似重複 0 組；0014 不自動改寫 event_id）。
- **R-COMP-10（授權逐物件顯式登記）**：0014 內 12 條 GRANT／REVOKE 皆逐物件（見 §2.4 清單）；無 `ON ALL`（grep 0 命中）；附錄 A 已逐條登記；審查員以 catalog 覆核新物件 ACL（`event_context_aliases` 僅 service_role；`venue_timezones` anon／authenticated 僅 SELECT；三支 DEFINER 程序 EXECUTE 僅 service_role；MC-18 PASS）。

## 6. 缺陷清單

### D-REV-SEC09-01（P2）：`relink_post_event()` 在「已是別名的 event_id 再次 relink」時靜默丟失新等價關係，跨帖限額拆分重現

- **位置**：0014 `relink_post_event()` 別名寫入段（`insert ... on conflict (alias_event_id) do nothing`）；設計文件 `sec09/02-context-design.md` L263 同時要求「canonical 本身日後被合併時，改為新增一列『舊 canonical → 新 canonical』」，但程序未實作此分支。
- **審查員自寫探針**（`/tmp/review-alias-probe.sql`，新 UUID，與既有夾具無關；在審查員反序庫上執行）：
  1. P1、P2 皆為 U7 的帖子，event_id 同為 `probe-ev-A`；U6 在 P1 建對話 C1（鍵 `evt:probe-ev-A`）。
  2. service_role 執行 `relink_post_event(P1, 'probe-ev-B')` → 別名列 `probe-ev-A → probe-ev-B` 已建立。
  3. service_role 執行 `relink_post_event(P2, 'probe-ev-C')` → 回傳成功，但別名列仍只有 `probe-ev-A → probe-ev-B`；`(probe-ev-A → probe-ev-C)` 因 PK 衝突被 `ON CONFLICT DO NOTHING` 丟棄，且**未寫入應有的 `(probe-ev-B → probe-ev-C)` 列**。
  4. 實測：`resolve_event_canonical('probe-ev-A') = 'probe-ev-B'`；`context_keys_for_canonical('probe-ev-C')` 僅含 `evt:probe-ev-C`（不含 `evt:probe-ev-A`）。
  5. 將舊對話關閉並移為昨日後，同一對（U6→U7）同日先後在 P1 建對話（鍵 `evt:probe-ev-B`，放行）與在 P2 建對話（鍵 `evt:probe-ev-C`，**放行**）——同一活動血緣的兩帖各取一條當日額度，§5.4 要消除的「改名／合併拆分限額」在此路徑重現。
- **影響範圍（有界）**：須管理員對同一活動血緣執行第二次 relink 才觸發；同一帖內的拆分仍被跨家族檢查擋下（步驟 7）；每日總上限 15 條仍兜底；未結束對話的拆分持續至舊對話關閉。無提權、無資料遺失。
- **與設計的關係**：實作與 A2 草稿 §3.4.2(b) 的 `ON CONFLICT DO NOTHING` 逐字一致，故屬**設計缺口**（草稿未覆蓋「舊值已是別名」情形），非實作偏離。修復方向：寫入別名前先解析舊值 canonical；若舊值已是別名（其 canonical ≠ 舊值），則寫入 `舊 canonical → 新 canonical` 列（並保留成環檢查）。另須補回歸案例（二次 relink 後跨帖同日第 2 條應被拒）。
- **是否須重跑回歸**：是。修復後至少重跑**標準輪**一輪（確認無回歸、新增案例 PASS）；反序輪可沿用本次結果（修復不涉順序邏輯，但若協調員要求完整四輪亦可）。

**其餘缺陷：無。**

## 7. 觀察項（P3，不須重跑回歸）

- **O-1：`v_context_key_audit` 上 authenticated 殘留無效的寫權限位。**0014 只 `REVOKE SELECT`，0007 預設授權留下的 INSERT／UPDATE／DELETE 位仍在（catalog 實測 `authenticated=awd`）。該視圖為 join 視圖、PostgreSQL 本身拒絕一切寫入，故無實際寫入路徑；MC-18 只核 SELECT 權限亦 PASS。建議日後修復 migration 以 `REVOKE ALL` 收乾淨，或在附錄 A 註明「僅 SELECT 被收回，寫權限位無效」。
- **O-2：回歸腳本共用庫名與叢集，兩輪不可並行。**審查員第一輪標準輪因與並行工人 run3 撞庫而作廢（見 §1.1）。建議協調員排程時序列化各輪，或為審查輪加 DB 名命名空間（須同步處理 `20-sec09-tz-tests.sql` 的 `\c chasing_sec09` 寫死與 `17-sec09-concurrency.sh` 的 `PGDATABASE` 寫死，否則改名即斷）。

## 8. 已知殘留（R02 延續，非本次新發現）

- **R-1（§5.2）**：未連結帖子重發新帖可取全新額度，仍成立（D-3 已批准取捨）；0014 以 standalone 每對每日 K=2 封頂倍增（B07-14u～14ad PASS），根治須 V0.3 內容層偵測或修訂 D-3。
- **R-2（§5.3 3a）**：service_role 豁免經真實 PostgREST 是否生效，仍待遠端實證（SR-API-01 已保留；本地 stub 模擬不能代替）。
- **R-3（§5.3 3b）**：稽核列 actor 仍為 NULL（直連無 JWT、service_role key 無 sub）；0014 已補 `actor_role`＋`detail`（`via`／`role`／舊鍵／新鍵），歸屬仍須管理流程另行記錄。
- **R-4（§5.4）**：單次 relink 的改名／合併已由別名表＋等價鍵歸併覆蓋（14o PASS）；多次 relink 的缺口見 D-REV-SEC09-01。`event_id` 值域正確性仍依賴管理員簽發（D-4）。
- **D-PEND-02**：B07-14o 翻轉（改寫後同日新申請改拒）仍待 PM 批准；本次實作依 A2 設計建議值執行，測試已按翻轉後語義斷言。

## 9. 審查範圍與限制

- 親手重跑：標準輪＋反序輪（全新隔離庫）；repeat 輪與 baseline-last 輪未重跑——兩輪數字與標準輪高度重疊，且 run3（另一獨立回歸工人）四輪數字與審查員兩輪逐項一致，可作旁證。
- 未連遠端、未合併 main、未部署、未執行遠端 migration、未修改任何產品檔案；審查過程唯一寫入為審查員自有日誌（`dbtest/stage-b/sec09/review/`）與本報告；探針寫入僅在審查員隔離庫內（反序庫，下一輪重建即清除）。
- `sec09/01～05` 設計文件已針對性閱讀；0014 全文 1367 行已閱；附錄 A 已核對（其「A4 原文修正」3 項與實測一致：視圖 1 個、回填重跑 removed 重計、新增表 2 張）。
- 審查員複本腳本 `dbtest/rebuild-sec09-review.sh` 已於報告完成後刪除；重跑方法見 §1.1（原 `rebuild-sec09.sh` 僅改 LOGD 與日誌前綴）。

## 附：證據路徑

- 審查員標準輪：`dbtest/stage-b/sec09/review/sec09-review-standard.log`（主庫）、`sec09-review-standard-control.log`（對照庫）、`sec09-review-standard-dualcompare.log`、`sec09-review-standard-scenb.log`、`sec09-review-standard-scale.log`、`sec09-review-standard-drill22/25/26.log`、`sec09-review-standard-deno.log`、`sec09-review-standard-mc27.log`
- 審查員反序輪：`dbtest/stage-b/sec09/review/sec09-review-reverse.log`、`sec09-review-reverse-control.log`、`sec09-review-reverse-dualcompare.log`、`sec09-review-reverse-mc27.log`
- 靜態閘門：`dbtest/stage-b/sec09/review/mc23-static-check.log`；Deno：`dbtest/stage-b/sec09/review/deno-check.log`、`deno-test.log`
- 探針：`/tmp/review-alias-probe.sql`（臨時檔，內容已載入 §6）

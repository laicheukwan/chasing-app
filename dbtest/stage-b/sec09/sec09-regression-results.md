# CHASING SEC-09 完整安全回歸報告（獨立回歸工人，任務 6）

> 回歸工人（獨立於實作工人 B 之不同 Agent，親手重跑；未引用實作者日誌作為證據）
> 分支 `v0.2-accounts-sync`｜基線 HEAD `0a3b82c9`｜工程基線 `0b92fa7a`
> 報告日期：2026-12-04（UTC 2026-12-03 22:35–22:55）｜PostgreSQL 17.12｜Deno 2.9.8
> 執行標記：run3（與實作工人 run2 區分；日誌一律 `sec09-run3-*`）

## 結論

**通過——未解釋 FAIL 為零。** 四輪完整回歸皆親手重跑、逐庫直接普查：

| 輪次 | PASS | FAIL | SKIP | NOT RUN | 總計 | 未解釋 FAIL |
| --- | --- | --- | --- | --- | --- | --- |
| standard（補輪重跑，見 §2） | 405 | 1（R-35，已知接受） | 1（MC-12） | 2（S09SNAP-18／20） | 409 | **0** |
| repeat | 405 | 1（R-35） | 1 | 2 | 409 | **0** |
| reverse | 380 | 23（5 已知＋16 順序假象＋2 衍生，見 §4） | 1 | 2 | 406 | **0** |
| baseline-last | 402 | 4（皆在已知接受 5 項內，見 §5） | 1 | 2 | 409 | **0** |

- 凍結：0001–0013 blob SHA 13/13 一致；0014 SHA `cd0609104296e8cf7fab73002b7b1f2fe4c5b297`，1367 行。
- 物件計數：主庫與對照庫皆與實作方聲稱值逐項一致（§7）。
- Deno：`deno check` PASS（零型別錯誤）；`deno test` 52/52（含 CORS-01～17）。
- 附錄 A：獨立覆核全部核對項，無實質出入（§8；僅 §8.3 兩處文件層備註）。
- **無阻斷項。** 唯一方法論事件是首輪 standard 遭平行執行的審查腳本競態破壞（§2），已以乾淨補輪取代，不影響結論。
- 後續建議（非阻斷）：A5「反序同一 5 項 FAIL」預期與實測不符，應修正為 23 項之組成（§4.3）；回歸執行須序列化或分庫（§2.3）。

## 1. 執行方式

- 隔離庫：本機 PostgreSQL 17.12 叢集（`/var/lib/postgresql/testdata`，port 5433，socket `/tmp`；執行前已在運行，無須重裝）。
- 重建腳本：`dbtest/rebuild-sec09.sh` 的 run3 複本（`dbtest/rebuild-sec09-run3.sh`，僅改日誌檔名 `run2→run3`、`deno-check/test.log`、`mc23/mc25/mc26/mc28` 檔名；邏輯零改動；diff 已核對）。主庫 `chasing_sec09`（0001–0014）、對照庫 `chasing_sec09_ctrl`（0001–0013）、場景 B／規模檔／演練庫各一，每輪全新 drop／create。
- 執行順序：先跑 `all`（standard→repeat→reverse→baseline-last），其後因 §2 事件再依序補跑 standard／reverse／baseline-last 單輪，每輪結束立即對主庫＋對照庫做直接普查（普查檔見 §10），再進入下一輪。
- 統計口徑：總數＝主庫 `test_results` 去重 `test_id` 計數；`stats()` 顯示分組有重疊（B07-14u～14ad 屬基線組、TZ-05／MC-21 同時計入 PAR 組與 TZ／MC 組），本報告對帳一律以去重後計數為準（§3.2）。

## 2. 首輪 standard 競態事件（已解決，非產品缺陷）

### 2.1 現象

`all` 首輪 standard 在 17 號檔（`17-sec09-context-tests.sql`，B07-14u）中止：

- 夾具寫入回 `INSERT 0 0`（使用者 U20／U21／U22 與帖子 `aaaaaaaa-1601…1616` 已存在，應為全新庫的 `INSERT 0 3`／`INSERT 0 16`）；
- 隨後 `duplicate key value violates unique constraint "test_results_pkey"`（`B07-14u` 已存在），`run_file()` 觸發「全輪停止」；
- 該輪主庫統計未產生；後續對照庫／雙庫比對／場景 B／規模檔／演練／Deno／MC-27 仍依序執行（`run_file` 的 `exit 1` 只終止 `round_main` 的 pipeline 子殼，主流程繼續），但皆建立在半建主庫（未跑 17／19／20／18／21／21g）之上，該輪後段結果無效。

### 2.2 原因：平行執行的審查腳本共用同一組庫名

同一時段另有審查 Agent 執行 `dbtest/rebuild-sec09-review.sh standard`，使用**同一組資料庫名**（`chasing_sec09`、`chasing_sec09_ctrl`、`chasing_sec09_scenb`／`scale`／`drill22`／`25`／`26`）與同一 `/tmp/sec09` 暫存目錄。證據：

- 該腳本首輪的損壞版套用日誌 `dbtest/stage-b/sec09/review/mc25-broken-apply.log` 時間戳 2026-12-03 22:37:12、mc26 22:37:15——與本輪 standard 的演練時段重疊；
- 其第二輪（22:41 啟動，行程可見）跑出乾淨 standard：基線 342／1／343、各新套件與本報告補輪逐項相同，17 號檔夾具為 `INSERT 0 3`／`INSERT 0 16`；
- 兩輪皆先後對同一 `chasing_sec09` 執行 drop／create＋建表＋17 號檔；先到者寫入夾具與 `B07-14u` PASS，後到者即撞上 `INSERT 0 0` 與重複鍵。

### 2.3 處理與預防

- 遭污染的首輪 standard 全部日誌已封存於 `dbtest/stage-b/sec09/run3-raced-standard/`（不刪除、不覆寫），本報告不採用其數字。
- 待審查腳本結束（22:44 完成、行程無殘留）後，單獨補跑 standard（22:46–22:49）：17 號檔夾具 `INSERT 0 3`／`INSERT 0 16`，統計與實作方聲稱值逐項一致（§3.1），確認首輪失敗為環境競態、非 0014 缺陷。
- 建議（協調員）：同一叢集上多 Agent 回歸須序列化，或為每線配獨立庫名前綴；`rebuild-sec09*.sh` 共用庫名是已知風險。

## 3. 逐套件清點與總數對帳（SEC-08 333 → SEC-09 409）

### 3.1 standard 輪分套件（主庫直接普查，409 列）

| 套件 | PASS | FAIL | SKIP | NOT RUN | 共計 |
| --- | --- | --- | --- | --- | --- |
| 基線（03–15＋04／16 並行；含 B07-14u～14ad 10 項） | 342 | 1（R-35） | 0 | 0 | 343 |
| B07-14u～14ad（基線組子集，另列） | 10 | 0 | 0 | 0 | 10 |
| PAR-06～09＋TZ-05＋MC-21（顯示組，與他組重疊） | 6 | 0 | 0 | 0 | 6 |
| SR-LOCAL-01～13 | 13 | 0 | 0 | 0 | 13 |
| S09SNAP-01～20 | 18 | 0 | 0 | 2（18／20） | 20 |
| TZ-01～07 | 7 | 0 | 0 | 0 | 7 |
| MC-01～28（本庫 21 列中之 18 列；其餘見 §3.3） | 17 | 0 | 1（MC-12） | 0 | 18 |
| **去重總計** | **405** | **1** | **1** | **2** | **409** |

去重驗算：基線 343＋SR-LOCAL 13＋S09SNAP 20＋TZ 7＋MC 本庫 18＝401；＋PAR-06～09 4（PAR-% 不在基線組內）＝405；＋B05-12-v2 1（`stats()` 基線組明文排除）＝406；＋MC-16／MC-28（雙庫比對寫入）／MC-27（文件檢查寫入）3＝**409**。PASS 驗算：402（上列）＋MC-16／28／27 皆 PASS＝405。

### 3.2 對帳：333 → 409（＋76；無移除、無更名）

以 SEC-08 回歸報告（`dbtest/stage-b/sec08/sec08-regression-results.md` Run 1 分套件表）為基準，逐 `test_id` 清點本輪 standard 全集（409 個 id，見普查檔）：

| 變化 | 項數 | 說明 |
| --- | --- | --- |
| SEC-08 舊有 333 項 | 333 | 每套件計數與 SEC-08 表逐項相同：RLS 54（R-01～55 缺 R-10／R-17 兩號，另有 R-46b）、授權 14（G-01～09＋G-17～20＋F09-PAUSE-02）、S0 9、S2 15、第 6 輪 08（R-71～85 15＋R-82-SR／R-83-SR 2＋G-10～14 5＝22）、09（R-86～90 5＋G-15～16 2＝7）、10（R-51-SR＋R-91～102＝13）、F-23／B06 43、B01 39、B02 22、B04 29、B05 19、B07 47。合計 54＋14＋9＋15＋22＋7＋13＋43＋39＋22＋29＋19＋47＝333，無一遺失、無更名 |
| B07-14u～14ad（16 號檔擴充） | ＋10 | SEC-09 情境 K=2／版本化重新關聯／別名歸併等；B07 套件 47→57 |
| B05-12-v2（15 號檔新增） | ＋1 | 回填 v2 探針；B05 套件 19→20 |
| SR-LOCAL-01～13（18 號檔） | ＋13 | service_role 本地四值／豁免對帳等 |
| S09SNAP-01～20（19 號檔） | ＋20 | 快照時間解析／回填 v2 |
| TZ-01～07（20 號檔） | ＋7 | UTC 日邊界／雙時區 |
| MC 本庫列（21 號檔 18＋雙庫比對 2＋文件檢查 1） | ＋21 | MC-01～28 中 21 列在主庫；其餘 7 列在衛星庫（§3.3） |
| PAR-06～09（17 並行腳本） | ＋4 | standalone／別名／改寫／API 模擬並行 |
| **合計** | **409** | 333＋10＋1＋13＋20＋7＋21＋4＝409 |

註：實作報告 §3.2 分組表各行相加為 427，係顯示組重疊所致（B07-14u～14ad 10 項已在基線 343 內、TZ-05／MC-21 同時計入 PAR 組與 TZ／MC 組、MC-16／28／27 同時計入 MC 組與專列），非總數錯誤；本節去重後總數為 409，與資料庫直接普查一致。

### 3.3 MC 套件全貌（28 項，跨 6 個庫）

主庫 21 列：MC-01／02／03／04／05／06／09／10／12／13／14／15／17／18／20／21／23／24／27／28（其中 MC-16／28 為雙庫比對寫入、MC-27 為文件檢查寫入）。衛星庫 7 列，皆 PASS（見 §6）：MC-07／08／11（場景 B 庫）、MC-19（規模檔庫）、MC-22／25／26（演練庫）。MC-12 為唯一 SKIP（N2 策略不適用，見 §3.1）。

### 3.4 其他輪次分套件（與 standard 同口徑）

- repeat：與 standard 逐項相同（基線 342／1／343、其餘各組同 §3.1），可重現。
- reverse：基線 319／21／340（少 3 列，見 §4.2）、SR-LOCAL 12／1／13、MC 16／1／1／18、其餘組同 standard；去重總計 406。
- baseline-last：基線 339／4／343、其餘組同 standard；去重總計 409。

## 4. Reverse 輪 23 項 FAIL 加總驗證（精確）

主庫直接普查：TOTAL 406、PASS 380、FAIL 23、SKIP 1、NOT RUN 2。23 項 FAIL 明細（逐項核對）：

**23 ＝ 5（已知接受）＋16（基線順序假象）＋2（衍生元測試）。**

### 4.1 已知接受 5 項（D-FINALQA-01 選 A）

G-01（匿名讀到已發布帖子 8 篇，預期 6）、R-27（管理員看到舉報 5 筆，預期 1）、R-35（管理員看到 audit_log 61 筆，預期 1）、R-48（匿名看到已發布帖子 9 篇，預期 5）、R-88（`users_pkey` 重複鍵，見原訊息）。五項在反序輪皆 FAIL（直接普查確認，非推論）。

### 4.2 基線順序假象 16 項

G-05、G-07、G-14、G-16、R-101、R-102、R-12、R-15、R-26、R-32、R-41、R-45、R-51-SR、R-84、R-96、R-99。證據為對照庫反序：對照庫（0001–0013，無 0014）反序同樣含此 16 項 FAIL（對照庫反序 FAIL 38 項＝16＋5 已知＋17 設計差異，見下），故非 0014 回歸；雙庫比對 MC-16／MC-28 皆 PASS。

- R-15 的成因可定位：R-15／R-16／R-18／R-19 共用 03 號檔同一 DO 區塊，外層例外處理只寫 R-15 一列。反序下 03 號檔最後執行，C→A 在 P3 的申請插入即被拒（「只能向已發布帖子的作者提出聯絡申請」，先行套件已改動 P3 狀態），外層處理寫入 R-15 FAIL，R-16／R-18／R-19 無列。

### 4.3 衍生 2 項

MC-04（「未解釋 FAIL 16 項」——即上列 16 項之計數）與 SR-LOCAL-13（同）皆為元測試：其判定未區分順序假象，反序下因 16 項而 FAIL，其餘三輪皆 PASS。

### 4.4 A5 預期修正建議

A5「反序同一 5 項 FAIL」預期與實測不符：反序實際為 23 項（5 已知＋16 順序假象＋2 衍生），且 16 項在對照庫反序亦同批出現。建議將該預期修正為「反序 23 項 FAIL（組成如上），其中 16 項為基線順序依賴、須以對照庫反序同一批為證」。此為文件修正，非阻斷。

### 4.5 反序少 3 列（406 vs 409）

差集（standard 全集 − reverse 全集）恰為 R-16、R-18、R-19 三列；reverse 無多餘列。機制見 §4.2（共用 DO 區塊、外層處理只寫 R-15）。對照庫反序基線組同樣少 3 列（330 vs 333），證實為基線測試設計的順序相依，非 0014 造成。

## 5. Baseline-last 探針（4 項 FAIL 皆在已知接受 5 項內）

主庫直接普查：TOTAL 409、PASS 402、FAIL 4、SKIP 1、NOT RUN 2。FAIL 明細：

| test_id | 訊息 | 屬已知接受 5 項 |
| --- | --- | --- |
| G-01 | 匿名讀到已發布帖子 260 篇，預期 6 | 是 |
| R-27 | 管理員看到舉報 22 筆，預期 1 | 是 |
| R-35 | 管理員看到 audit_log 63 筆，預期 1 | 是 |
| R-48 | 匿名看到已發布帖子 259 篇，預期 5 | 是 |

R-88 本輪 PASS，故 FAIL 為 4 項而非 5 項。成因與設計一致：新套件先行產生約 250 帖／約 20 舉報，致基線計數探針被污染；對照庫（不跑新套件）計數乾淨，雙庫比對 MC-16／MC-28 PASS（本輪豁免 G-01／R-27／R-48，見腳本邏輯）。

## 6. 並發、防繞過、場景 B、規模檔、演練

### 6.1 並發測試（皆 PASS；standard 輪唯一 FAIL 為 R-35，故下列在 standard 皆 PASS）

| 測試 | 內容 | 結果 |
| --- | --- | --- |
| 04-concurrency（S1／C3） | 雙會話同發第 10 條訊息 | PASS（上限守住 10 條，第二會話被拒；repeat／reverse／baseline-last 皆同） |
| B07-PAR-01～05（16 並行腳本） | 帖子 35 條上限、同向／反向對話競態、舉報 10 則、對話總上限 15 條 | 5／5 PASS |
| PAR-06～09（17 並行腳本） | standalone K=2 競態、別名等價競態、改寫與建立並行、API 模擬雙 session 並行 | 4／4 PASS |
| TZ-05（PAR-10） | UTC／KST 雙會話並行計數 | PASS |
| MC-21（PAR-11） | 同情境競態＋回填 v2 與併發寫入並行 | PASS |
| b02-race（B02-08，補充探針） | 雙會話刪帳號競態（建議鎖序列化） | PASS（見 §6.3） |
| b04-concurrency（B04-PAR-01／02） | 清理期間補例外兩時序 | 2／2 PASS（見 §6.3） |

### 6.2 防繞過測試（皆 PASS；standard 輪唯一 FAIL 為 R-35）

- **重發**：B07-14u（standalone 每對每日 K=2，第 3 條 `[F14_CTX_STANDALONE_DAILY]`）、B07-14v（跨作者抄襲為已知殘留 D-3，稽核信號計數 ≥2）、MC-24（R02 §5.2 重發封頂仍有界、B07-14u PASS、15 條總上限兜底）。
- **重新關聯**：B07-14w（版本化改寫＋別名歸併）、B07-14x（斷開連結後重建）、B07-14ad（別名鏈歸併）、PAR-08（改寫與建立並行無死結、視圖異常 0 筆）、MC-24（§5.4 別名列筆數＝別名稽核列筆數）。
- **偽造**：SR-LOCAL-07（偽造 `context_key` 後還原驗證）、R-81（舉報偽造皆拒）、S09SNAP-19（無時區 `starts_at` 寫入被 CHECK 攔下，D-CORR-08 修復實證）、`contact_revealed_at` 偽造（R-84 標準順序 PASS；反序 FAIL 屬 §4.2 順序假象）。
- **反向**：B07-PAR-03（反向對話競態恰 1 條）、PAR-03 屬同一組。
- **並行競態**：見 §6.1（PAR-06／07／09、MC-21、S1）。

### 6.3 補充探針（標準流程外，單獨執行）

- **b02-race.sh**（`dbtest/stage-b/b02-race.sh`，目標 `chasing_sec09`，補輪結束後執行）：`B02-08: PASS`——會話 1 建任務成功（started），會話 2 被建議鎖序列化後以 `DELETION_IN_PROGRESS` 拒絕；S 的任務僅 1 筆。該列寫於普查之後，不計入 409 總數（普查時無此列）。
- **b04-concurrency.sh**（`dbtest/stage-b/b04-concurrency.sh`，自建隔離庫 `chasing_test_fix_b04_conc`，0001–0008＋0011）：`B04-PAR-01 PASS`（清理刪 100,003 筆，例外寫入阻塞後因外鍵明確失敗，無靜默刪除）、`B04-PAR-02 PASS`（DELETE 期間補例外被攔截，結果 X）。範圍說明：該腳本只建 0001–0008＋0011，驗證的是 0011 清理鎖機制本身，非 0014 行為；0014 未改清理函數，結論不受影響。

### 6.4 場景 B、規模檔、演練（補輪 standard，皆 PASS）

- 場景 B（既有庫 0001–0013＋夾具，單檔套用 0014）：MC-07／08／11 皆 PASS（版本記錄 14 條、五表雜湊一致、`created_by_role` N1 回填正確）。
- 規模檔（10,000 列）：MC-19 PASS——0014 套用耗時 165 ms；回填首跑 filled=10,000／filled_exact=10,000／errors=1（單列異常不中斷），耗時 72,682 ms；重跑 filled=0。
- 演練：MC-22 PASS（前向修復：誤建唯一索引經 0015 候選 DROP 後恢復，無 down migration）、MC-25 PASS（損壞版 0014 整檔滾回「全無」後重跑成功）、MC-26 PASS（授權損壞版同上；F-09 暫停未被半套授權改變）。

## 7. 物件計數（主庫 vs 對照庫，直接普查）

| 項目 | 主庫（0001–0014） | 對照庫（0001–0013） | 差異 |
| --- | --- | --- | --- |
| 表（遷移層） | 20 | 18 | ＋2（`event_context_aliases`、`venue_timezones`） |
| 政策 | 35 | 34 | ＋1（`venue_timezones_select_all`） |
| 觸發器 distinct／event 列 | 63／92 | 62／89 | ＋1／＋3（`trg_event_context_aliases_guard`） |
| 函數 | 50 | 42 | ＋8（§8 新函數） |
| 索引（遷移層） | 56 | 51 | ＋5（含 2 個 PK 隱含索引） |
| 外鍵 | 29 | 29 | ＋0（28 RESTRICT＋1 既存 CASCADE） |
| SECURITY DEFINER | 20 | 17 | ＋3（`relink_post_event`、`backfill_favorite_snapshots_v2`、`mark_legacy_snapshot_times`） |
| 視圖 | 1（`v_context_key_audit`） | 0 | ＋1 |

- DEFINER 清單（主庫 20 個，字母序）：`advance_deletion_job`、`anonymize_user`、`avatar_paths_for_user`、`backfill_favorite_snapshots`、`backfill_favorite_snapshots_v2`、`cleanup_audit_logs`、`guard_conversation_context_daily_limit`、`guard_conversation_daily_limit`、`guard_message_limit`、`guard_post_daily_limit`、`guard_report_daily_limit`、`handle_new_user`、`is_user_deletion_in_progress`、`list_orphan_avatar_prefixes`、`log_retention_exception_change`、`mark_avatar_manual_cleaned`、`mark_legacy_snapshot_times`、`mask_contact_on_write`、`relink_post_event`、`start_deletion_job`。對照庫為其中 17 個（缺上述 ＋3）。
- `schema_migrations`：主庫 14 條（0001–0014，每版恰一條）、對照庫 13 條（0001–0013）。
- 註：實庫表 24／索引 58（含 4 張測試 scaffolding 表、2 個 scaffolding 索引）；上表為遷移層計數（排除 scaffolding），與 MC-02 預期一致。

## 8. 附錄 A 獨立覆核（0014 實例化核對表）

覆核者與 0014 撰寫者為不同人（回歸工人 vs 實作工人 B）。以下逐項以 `grep`／直接查詢獨立核對，非引用實作者陳述：

| 檢查項 | 覆核結果 |
| --- | --- |
| 檔名／時間戳 | `20261202000014_sec09_service_role_context_snapshot_timezone.sql` ☑ |
| 0001–0013 blob SHA | 13/13 一致（`git hash-object` 前綴：0001 `9d8d3937`、0002 `aaa03983`、0003 `784fb423`、0004 `962eb1b8`、0005 `1f06d50a`、0006 `7953a708`、0007 `9d1923f6`、0008 `c69f8561`、0009 `28bdfa6d`、0010 `99a003ca`、0011 `58ee58b5`、0012 `51c15884`、0013 `2c4398f9`）；重建腳本 `check_freeze` 每輪通過 |
| 0014 SHA／行數 | `cd0609104296e8cf7fab73002b7b1f2fe4c5b297`、1367 行 ☑ |
| 新增表 | `event_context_aliases`（L468）、`venue_timezones`（L919），RLS 皆開 ☑ |
| 新增欄位 | `audit_log.actor_role`（可空）、`audit_log.detail`（jsonb，可空）、`conversations.created_by_role`（NOT NULL DEFAULT 'authenticated'）、`user_favorites.snapshot_timezone`／`snapshot_time_precision`（皆可空）☑ |
| 修改既有欄位 | 無 ☑ |
| 新增函數 8 個 | `is_service_role`（普通）、`resolve_event_canonical`、`context_keys_for_canonical`、`guard_event_context_aliases`、`relink_post_event`（DEFINER）、`parse_snapshot_time`、`backfill_favorite_snapshots_v2`（DEFINER）、`mark_legacy_snapshot_times`（DEFINER）☑ |
| 同名覆寫函數 9 個 | `guard_avatar_path`、三日限額守衛、`cleanup_audit_logs`、`guard_post_event_link`、`guard_conversation_context_daily_limit`、`protect_favorite_snapshot`、`force_favorite_snapshot_defaults`☑（註：`CREATE OR REPLACE` 保留未明示屬性——情境守衛於實庫仍為 DEFINER，見 §7 清單，符合 R-85／MC-03 預期） |
| 新增觸發器 1 個 | `trg_event_context_aliases_guard`（L548）☑ |
| 新增索引 5 個 | `idx_audit_log_actor_role`、`idx_audit_log_action_created`、`idx_event_context_aliases_canonical`＋2 個 PK 隱含索引；無 WHERE 條件、無部分唯一索引 ☑ |
| 新增／修改政策 1 個 | `venue_timezones_select_all`（SELECT，`using (true)`）☑ |
| 新增／修改授權 | 皆顯式逐物件；無 `ON ALL TABLES／FUNCTIONS` ☑ |
| 新增 CHECK／FK | CHECK 5 處（`actor_role` 5 值、`created_by_role` 3 值、`alias ≠ canonical`、`snapshot_time_precision` 7 值、`chk_snapshot_time_consistency` 含 `coalesce` 包裹之 D-CORR-08 修復）；FK 無新增 ☑ |
| 回填函數 | `backfill_favorite_snapshots_v2`（冪等、owner service_role、EXECUTE 僅 service_role）、`mark_legacy_snapshot_times`（只標示、不改數值、冪等）；舊 v1 凍結未 REVOKE ☑ |
| 回填是否在檔內自動執行 | 部分是：`mark_legacy_snapshot_times()` 於檔尾 L1367 呼叫一次 ☑；`backfill_favorite_snapshots_v2` 不在檔內自動執行（須 events 資料）☑ |
| 觸及 D06／D11 範圍？ | 否（靜態閘門 9/9 PASS，見 §9；無註冊表、無 event_id FK、無結構化情境欄位、前綴僅 `evt:`／`standalone:`、無 Artist 異動）☑ |
| 預期物件計數變化 | 與 §7 實測一致 ☑ |
| 場館時區種子 | 31 列 ☑ |

### 8.1 A4 原文修正（覆核確認，皆屬實）

1. A4 §3.2「視圖 0」不適用：0014 新增唯讀視圖 `v_context_key_audit`（REVOKE SELECT 予 anon／authenticated，僅 service_role 可讀；R-85／MC-03 已同步為 1 個）。
2. A4 §2.4 回填重跑預期：`removed` 列重計（B05-08 實證），實例化預期為 filled=0、removed 重計、errors 不變。
3. A4 §3.2「表 18＋0」不適用：0014 新增 2 張表，主庫預期為 20。

### 8.2 不適用項劃除（覆核確認）

- R-COMP-03（不寫生成列）、R-COMP-07（無新 FK／CASCADE）、R-COMP-16（無 `CREATE INDEX CONCURRENTLY`；回填為逐列迴圈＋單列例外捕捉，MC-19 量測耗時 72,682 ms）。
- MC-12（N2 策略）：唯一 NOT NULL 新欄 `created_by_role` 採 N1。

### 8.3 覆核備註（文件層，無實質出入）

1. 實作報告 §3.2 分組表相加為 427，係顯示組重疊所致（見 §3.2 註）；去重後總數 409 正確。
2. `venue_timezones` 的 anon／authenticated SELECT 權限未在 0014 內明文授予，來自 0007 預設授權；MC-18 以實測為準（PASS）。

## 9. 兩道閘門

### 9.1 MC-23（D06／D11 範圍靜態檢查）——PASS

- 第 0 輪靜態檢查（每輪執行）：9 項全 PASS——無活動註冊表、無 `event_id` FK、無結構化情境欄位、前綴僅 `evt:`／`standalone:`、無廣義 GRANT、`posts.event_id` 改寫僅在 `relink_post_event` 內（1 處，L609）、無 Artist UUID 異動、無 DROP 凍結物件／`schema_migrations` 操作、無 A03／正式採集內容。
- 資料庫面 MC-23（21 號檔）：PASS——無 registry 表、無 event_id FK、`conversations` 欄位恰 14 欄、既有 `context_key` 全符合前綴。

### 9.2 MC-15（`posts.event_id` 稽核查詢）——PASS

非法前綴 0 筆、空白 0 筆、近似重複 0 組；0014 不自動改寫 `event_id`（唯一入口為手動程序 `relink_post_event`）。

## 10. 未解釋 FAIL 清單

- standard／repeat／baseline-last：**零未解釋 FAIL**（FAIL 皆為已知接受項：standard／repeat 僅 R-35；baseline-last 為 G-01／R-27／R-35／R-48）。
- reverse：**零未解釋 FAIL**（23 項＝5 已知＋16 順序假象＋2 衍生，見 §4；對照庫反序同一批為證）。
- R-35 機制（已知接受）：0014 增加稽核列（service_role 豁免／relink／別名建立皆寫稽核列），主庫管理員可見稽核列由 1 筆增為 6 筆（standard）；反序 61 筆、baseline-last 63 筆皆為順序污染下的同一機制。
- SKIP／NOT RUN（皆有原因）：MC-12 SKIP（N2 不適用）；S09SNAP-18 NOT RUN（`correct_legacy_snapshot_times` 須協調員批准，D-PEND-13，未獲批准）；S09SNAP-20 NOT RUN（待 A03 Edge Function `sync-favorite-snapshots`）。
- 流程外 NOT RUN（標準流程不含，見 §6.3）：B02-08／B04-PAR-01／02 不在 409 總數內；本次補充探針皆 PASS。

## 11. Deno（Edge Function）

- `deno check supabase/functions/*/index.ts`：**PASS**（Deno 2.9.8，真正跑過；`deno-check-run3.log` 為空，零型別錯誤）。
- `deno test`（`dbtest/stage-b/edge-func`，`--allow-all`）：**52 passed／0 failed**（38 mock＋14 pure；mock 含 CORS-01～17 共 17 項：正式來源反射、預檢 204、開發來源開關、偽造主機／埠／https／userinfo／大小寫／null／file 來源拒絕、錯誤回應帶 CORS、預檢 Allow-Headers 等）。
- 註：`deno-test-run3.log` 中出現的 "failed" 字樣皆為測試內預期失敗路徑的日誌文字（mock storage／row read failure），非測試失敗；匯總行明確為 `52 passed | 0 failed`。

## 12. TZ-03 時段說明

四輪執行於 UTC 2026-12-03 22:35–22:51（15:00–24:00 UTC 時段）。此時 KST 已是次日，舊守衛亦不計入種子，對照庫亦 PASS，故雙庫比對接受「主 PASS＋對照 PASS」並註明「無法區分」；修復本身由主庫 PASS 與 MC-14 靜態檢查驗證。TZ-03 的區分能力僅在 00:00–15:00 UTC 時段成立。

## 13. 原始日誌與證據路徑

工作目錄：`~/workspace/dev/chasing/v0.2/`；日誌目錄：`dbtest/stage-b/sec09/`。

- 回歸腳本（run3 複本，僅改日誌名）：`dbtest/rebuild-sec09-run3.sh`
- `all` 四輪主日誌：`sec09-run3-standard.log`（補輪覆寫為乾淨版；遭污染版封存於 `run3-raced-standard/sec09-run3-standard.log`）、`sec09-run3-repeat.log`、`sec09-run3-reverse.log`、`sec09-run3-baseline-last.log`
- 對照庫／雙庫比對／MC-27：`sec09-run3-*-control.log`、`sec09-run3-*-dualcompare.log`、`sec09-run3-*-mc27.log`；雙庫差異：`mc28-baseline-diff-run3.txt`、`mc28-tz-diff-run3.txt`
- 場景 B／規模檔／演練（補輪 standard）：`sec09-run3-standard-scenb.log`、`sec09-run3-standard-scale.log`、`sec09-run3-standard-drill22.log`、`sec09-run3-standard-drill25.log`、`sec09-run3-standard-drill26.log`
- Deno：`deno-check-run3.log`、`deno-test-run3.log`、`sec09-run3-standard-deno.log`
- 靜態閘門／損壞版套用：`mc23-static-check-run3.log`、`mc25-broken-apply-run3.log`、`mc26-broken-apply-run3.log`
- 直接普查（每輪結束即時取證）：`sec09-run3-rerun-standard-census.txt`、`sec09-run3-rerun-reverse-census.txt`、`sec09-run3-rerun-baseline-last-census.txt`；`test_id` 全集：`sec09-run3-rerun-{standard,reverse,baseline-last}-testids.txt`
- 競態封存：`run3-raced-standard/`（首輪 standard 全套日誌＋`driver-all-run3.log`）
- 附錄 A：`dbtest/stage-b/sec09/appendix-a-checklist.md`（實作方填寫；本報告 §8 為獨立覆核）
- 實作方最終報告（僅作交叉比對，未作證據）：`~/workspace/goals/chasing-idol-itinerary-website/files/SEC-09-實作工人B最終報告.md`

## 14. 待決策／後續事項（皆非阻斷）

- D-PEND-01～18（寫於 0014 檔頭）：本輪皆未定案，S09SNAP-18／20 因此 NOT RUN。
- A5 預期修正（§4.4）。
- 回歸序列化或分庫（§2.3）。
- 正式遠端套用、Edge Function 部署、Stage C、V0.3、付費服務：均未批准，本輪皆未執行。0001–0013 凍結不動。

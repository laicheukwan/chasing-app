# CHANGELOG.md — CHASING 版本變更紀錄

> 日期與 commit 號以 git 紀錄為準（UTC 日期）。
> 禁止將規劃中的功能記錄為已完成。

## V0.2 — 帳號與雲端同步（進行中，未發布）

- 分支：v0.2-accounts-sync（自 main ebedf6a 開出）。
- 2026-12-02 — 42ee65a：專案文件制度建立（AGENTS.md、PRODUCT.md、ARCHITECTURE.md、DECISIONS.md、TODO_LIST.md、CHANGELOG.md、TEST_PLAN.md、HANDOFF.md）；固化 D001–D012 決策。
- 2026-12-02 — d5c93e2：A06 安全修復（本機部分）：修復 openReportModal 無限遞迴；移除假核實自動扣分與假評價，舉報改記本機 chasing-reports-pending 待辦（過渡做法，待後端 reports 表接手）；新增 escapeHtml／safeUrl，覆蓋 33 處 innerHTML。邏輯測試 17／17 通過，check-handlers 43／43，node --check 通過。
- 涉及檔案：index.html。
- 2026-12-02 — 168ff24～cbb6d55：A01 migration 0001–0006 建立（profiles、user_preferences、user_follows、user_favorites、user_events、user_fanclubs、posts、conversations、messages、claim_codes、reviews、reports、notifications、audit_log，全部啟用 RLS；頭像 Storage bucket）。僅寫檔未執行，待 Supabase 專案建立後套用。
- 涉及檔案：supabase/migrations/。
- 2026-12-02 — 5470673、e268bdf、d0f891c、1227011：A01 migration 審查修復（審查報告見工作區 review-migrations.md）：0001 user_preferences 政策拆分、禁 DELETE（S7）；0003 對話 INSERT 守衛強制 pending（M1）、訊息欄位保護觸發器（M2）、訊息上限加並行建議鎖（S1）、補索引（S3）；0004 領取碼雜湊唯一索引（S12）與查詢索引（S3）；0006 頭像 bucket 補 512 KB 上限與圖片格式限制（S8）。修復前本機實測 M1／M2／S1／S7 皆為真漏洞，修復後重測全數通過。
- 涉及檔案：supabase/migrations/20261202000001、0003、0004、0006。
- 2026-12-02 — 02ee751：A01 新增 migration 0007 顯式授權（chasing-dev 專案「自動授予 API 權限：關閉」，0001–0006 無 GRANT，API 角色會被 42501 拒絕；0007 補 schema 用量、表級授權、序列、函數執行權與預設授權）。
- 涉及檔案：supabase/migrations/20261202000007_api_grants.sql。
- 2026-12-02 — 7902e70：A06 舉報彈窗標籤修正為「舉報只受理、不自動扣分」，與移除假核實的行為一致；check-handlers 43／43、node --check 兩區塊通過。
- 涉及檔案：index.html。
- 2026-12-02 — 4f7b270、8f80ac7、d473586、5463862：文件更新——AGENTS.md（公開金鑰可進前端配置、私密金鑰不經聊天傳遞、遠端套用須使用者確認）；ARCHITECTURE.md（A01 審查結論、0007 授權相容性、遠端 migration 套用指引、首次離線缺口）；TODO_LIST.md（A01／A02／A06 狀態、S0／S2 前置決策、延後決策項）；TEST_PLAN.md（T-A06-01／02／04 改 PASS、T-A01-01／T-A01-02 本機驗證結果、T-V02 阻斷原因更新）。
- 涉及檔案：AGENTS.md、ARCHITECTURE.md、TODO_LIST.md、TEST_PLAN.md。
- 2026-12-02 — 1019add：S0 帳號刪除（D013）＋S2 守衛改明確拒絕（D014）：新增 migration 0008 public.anonymize_user（SECURITY DEFINER，只准 service_role；硬刪私人資料、匿名化保留必要歷史、顯示「已刪除的使用者」；放寬 7 個保留表外鍵為可空）；0001／0003／0005 的 5 個守衛函數靜默還原改拋錯（通用繁體中文訊息）。S0-00～S0-08 9 項、R-56～R-70 15 項全數通過。
- 涉及檔案：supabase/migrations/20261202000008_account_deletion.sql、20261202000001、0003、0005。
- 2026-12-02 — 4f3f2fc：離線策略 B＋C（D015）＋S2 前端失敗處理：sw.js 升版 chasing-v3、私人請求顯式排除；index.html 新增離線提示橫條（快取時間、超過 1 小時加註過期提醒、無快取空狀態、恢復網路／回到前景重抓）；舉報寫入失敗不再報成功、saveDatabase 失敗提示；UI 字串統一簡體。T-OFF-01～07 全數通過；T-A06-01／02／04 重跑通過；check-handlers 43／43、node --check 通過。
- 涉及檔案：sw.js、index.html。
- 2026-12-02 — 38a64e9：新增 ROLLBACK.md（備份、執行順序、停止條件、部分成功恢復、不可逆風險、版本相容性、恢復後驗證；Free 無自動備份／PITR）。
- 涉及檔案：ROLLBACK.md。
- 2026-12-02 — d10ce85：決策 D013–D016 寫入 DECISIONS.md（S0 帳號刪除、S2 守衛改拋錯、D015 離線 B＋C、D016 Resend Free 為 SMTP）。
- 涉及檔案：DECISIONS.md。
- 2026-12-02 — dc5f242：文件更新——TEST_PLAN.md（T-A01-01 改 0001–0008、R-56～R-70、T-S0-01／02、T-OFF-01～07、stub 限制、T-V02-03／09／10／13 狀態）；TODO_LIST.md（A01／A02／A05／A06 狀態、S0／S2 已定、離線與回滾已處理）；ARCHITECTURE.md（S0／S2 已定案、M1／M2 現為拋錯、D015 離線、Resend、遠端套用指引改 0001–0008＋預檢結果）。
- 涉及檔案：TEST_PLAN.md、TODO_LIST.md、ARCHITECTURE.md。
- 2026-12-02 — c13234c：0008 anonymize_user 核查修復（第四批）：對話 UPDATE 的 `anonymized_at is null` 過濾使雙方先後刪帳號時第二方 UUID 殘留，改為不設過濾、`anonymized_at` 以 coalesce 保留首次時間；帖子 venue／meet_where／meet_time 未經 redact_pii（實測殘留手機號），三欄同以 redact_pii 處理。核查另確認 SECURITY DEFINER、search_path、EXECUTE 僅 service_role、重複執行被拒屬預期。修正後本機重驗 87 項全過。
- 涉及檔案：supabase/migrations/20261202000008_account_deletion.sql。
- 2026-12-02 — 95696b6：新增遠端套用指引 supabase/REMOTE_APPLY.md（Mac 版 CLI 步驟：安裝、登入、link、備份、db push --dry-run；唯讀管理端查詢包 Q1–Q6；憑證安全提醒）。使用者 Mac 的 CLI v3.5.0 已安裝並登入，從 link 開始。
- 涉及檔案：supabase/REMOTE_APPLY.md。
- 2026-12-02 — d9b543d：ROLLBACK.md 已知不一致修正（第五批）：執行順序補 0008（原表只到 0007）、CLI 改為方法一（建議）、Dashboard SQL Editor 改為備選；觸發器 18→17、函數 9→11、修 4.1 查詢的 OR 優先順序 bug 並補 anonymize_user／redact_pii；4.2 補情況 F（0008）；6.2 函數刪除補 anonymize_user／redact_pii、修 is_admin(uuid)→is_admin()、migration 歷史補 0008；§7 S0 行改為已定案（D013）；方法 A 的 Session pooler（port 6543）改為直連 5432 為主、Session pooler 5432 為備援，補 sslmode 與編碼提醒；方法 B 改以 `--remote` 為建議寫法，修正「db dump 須 Docker」的錯誤說法。
- 涉及檔案：ROLLBACK.md。
- 2026-12-02 — 夜間任務（文件已備妥，待使用者醒後批准推送；本輪僅 d9b543d 已上分支，其餘文件在雲端工作區待推送）：REMOTE_APPLY.md（密碼來源更正、pg_dump 17 要求、雲端攔截實測、第二組密碼重試、雲端只能驗證）＋ROLLBACK.md 補充（雲端只能驗證、備份須在 Mac 執行、pg_dump 17 要求）；HANDOFF.md／TODO_LIST.md／TEST_PLAN.md／ARCHITECTURE.md 夜間批次更新（雲端攔截實測、第二組密碼、T-CLOUD-05、T-A01-03／T-BKP-01 阻斷更新、本地 PG16 消失）；AGENTS.md 新增 GitHub-first 永久開發規則；DECISIONS.md 新增帳號匿名化六項設計限制推薦方案 S0-L1～L6（待使用者批准）；新增 A02-EDGE-FUNCTION.md（delete-account Edge Function 需求、錯誤碼、T-V02 前置條件、整合缺口、驗收流程）；新增 dbtest/08-remote-acceptance.sql（遠端驗收腳本草稿，第 1 部分唯讀、第 2 部分雙帳號 curl 範本）；新增 MAC-CLEANUP-PLAN.md（Mac 本機文件安全清理方案，僅方案、不執行刪除）。第 5 輪 migration 安全審查（0001–0008 全檔 1,290 行，見 TEST_PLAN.md T-REV-01～20；委派審查員完整報告 22:39 送達）。**更正：先前自查結論「P0 缺陷 0 項」是錯的——審查員報告指出 1 項 P0、7 項 P1、12 項 P2、4 項待驗證。P0 為 F-01（M1／S11 修復不完整，contact_revealed_at 可經 UPDATE 偽造），已就地修正於 0003（新 blob SHA `ca5d8e55…7688`），重跑測試 BLOCKED（本地測試庫已消失，待環境重建後補 R-65 及相關回歸）；P1 七項（F-02～F-08）皆附確切修復 SQL 記入 TEST_PLAN.md，其中 F-04 涉及產品決策、F-08 涉及架構定案，其餘待測試環境重建後同批修復並重跑測試；P2 十二項記錄待辦；V-01～V-04 待驗證（F-15／V-01／V-03 已列入 REMOTE_APPLY.md 套用後唯讀核查清單）。ROLLBACK.md 兩處不準確亦已修正（F-16）。物件計數全數一致。
- 涉及檔案：supabase/REMOTE_APPLY.md、ROLLBACK.md、HANDOFF.md、TODO_LIST.md、TEST_PLAN.md、ARCHITECTURE.md、AGENTS.md、DECISIONS.md、A02-EDGE-FUNCTION.md、dbtest/08-remote-acceptance.sql、MAC-CLEANUP-PLAN.md、CHANGELOG.md（本檔）。
- 2026-12-02 — V02-SEC-06 決策批准：使用者正式批准十項決策（S0-L1～S0-L6 帳號匿名化設計限制、F-04 已發布帖子改後重審、F-08 聯絡方式遮罩架構、F-17 收藏活動快照、F-19 受邀內測獨立 invites 表），狀態 APPROVED；三層品質控制制度寫入 AGENTS.md。階段 A（F-04、F-08 入口封閉）修復進行中，階段 B 及 V0.3 項目未實作；只記錄已批准的事實，未實作項目不記為已完成。
- 涉及檔案：DECISIONS.md、PRODUCT.md、ARCHITECTURE.md、AGENTS.md、HANDOFF.md、TODO_LIST.md、ROLLBACK.md、supabase/REMOTE_APPLY.md、TEST_PLAN.md。
- 2026-12-02 — 2f3e12b7：V02-SEC-06 階段 A 完成：十項正式決策全部標記 APPROVED（DECISIONS.md）；測試環境重建為 PostgreSQL 17.12（TEST-ENV-README.md、dbtest/rebuild-pg17.sh）；F-01（P0）＋F-02～F-08（P1）全部修復並重跑驗證，第二輪 F-21–F-24／N-01／N-02、第三輪 F-25（P1，INSERT 自帶 created_at 可偽造）修復並經獨立審查驗證結案；完整基線 126／126 PASS（RLS 54、授權 9、S0 9、S2 15、第 6 輪 R 15／G 5、第二輪 R 5／G 2、第三輪 R 12，並行 C3 通過），獨立安全審查結論：通過；唯一新發現 N-06（P3）登記待辦（TEST_PLAN.md T-REV-21）。物件計數：表 14、政策 32、觸發器 35、函數 15、索引 18、外鍵 25。
- 涉及檔案：DECISIONS.md、TEST_PLAN.md、TODO_LIST.md、HANDOFF.md、ROLLBACK.md、supabase/migrations/0001–0005／0007／0008、supabase/REMOTE_APPLY.md、dbtest/08-round6-tests.sql、09-round6b-tests.sql、10-round6c-tests.sql、round6-results.md、round6c-results.md、round6-final.log、round6b-final.log、round6c-final.log、rebuild-pg17.sh、TEST-ENV-README.md、STAGE-B-PREP.md、dbtest/stage-b/（階段 B 草稿 6 份，未執行）。
- 2026-12-02 — V02-SEC-06 階段 B 完成（合併，分支 head 待協調員推送）：B01 假名化（migration 0009：audit_log 假名欄位＋HMAC 金鑰機制，anonymize_user 改三參數；B01-01～14 39／39 PASS）；B02＋B03 刪除狀態機（migration 0010 account_deletion_jobs＋delete-account Edge Function 六步流程，B02-01～21 21／23 PASS，2 項為既有跨套件順序問題）；B04 90 天保留（migration 0011 retention_exceptions／cleanup_audit_logs，覆核上限 365 天；B04-01～29 29／29＋PAR-01／02 2／2 PASS）；B05 快照欄位（migration 0012 user_favorites＋11 snapshot_* 欄，B05-01～19 19／19 PASS；snapshot_taken_at 例外為協調員定案）；B07 就地修 0001／0003／0004（F-09 was_accepted、F-10 guard_avatar_path、F-14 每日上限 posts 35／reports 10／conversations 15、F-18 is_admin search_path；B07 28／28＋PAR-01 PASS）；F-23＋B06（0008 redact_pii 國碼前綴修復＋0001／0002，F23-01～36＋LIM-01／02＋B06-01～05 43／43 PASS；F-23 已獲使用者批准）；R-52／R-82／R-102 測試期望更新、R-85 預期改為實測 16 個 SECURITY DEFINER。最終完整回歸 test_results 305／307 PASS（基線 126／126；證據 dbtest/stage-b/final-rebuild.log）。物件計數（0001–0012 全量重建實測）：表 18、政策 34（30 public＋4 storage）、觸發器 60 distinct（85 event 列）、函數 40、索引 49、外鍵 29、SECURITY DEFINER 16。正式遠端套用仍待使用者批准。
- 涉及檔案：supabase/migrations/0001–0004／0008–0012、supabase/functions/delete-account/index.ts、supabase/REMOTE_APPLY.md、dbtest/03-rls-tests.sql、08-round6-tests.sql、10-round6c-tests.sql、11-f23-tests.sql、12-b01-tests.sql、13-b02-tests.sql、14-b04-tests.sql、15-b05-tests.sql、16-b07-tests.sql、16-b07-concurrency.sh、dbtest/stage-b/（各線成果文件＋final-rebuild.sh＋final-rebuild.log＋consolidation-results.md）、DECISIONS.md、TEST_PLAN.md、TODO_LIST.md、HANDOFF.md、ROLLBACK.md、ARCHITECTURE.md、A02-EDGE-FUNCTION.md、STAGE-B-PREP.md。
- 2026-12-03 — V02-SEC-06 Final QA 完成（B-FINAL-01～06）：B-FINAL-01 夾具隔離（只改 `dbtest/13-b02-tests.sql`：E–L profiles upsert 前置、孤兒前綴改 `b3b3b3b3-…`），B02-06／B02-11 已修復；B-FINAL-02 完整回歸三輪皆 307／307 PASS（標準、重複、反序 13→12→11；基線 126／126；13 單獨 23／23；證據 `dbtest/stage-b/finalqa/`）；B-FINAL-03 delete-account 僅 1 處日誌修復（F-BFINAL03-01，P3：`getUser` 錯誤變數改名 `getUserError`、兩條日誌訊息對調），`deno check` exit 0（Deno 2.9.8），edge-func mock 測試 35／35 PASS（`dbtest/stage-b/edge-func/`）；B-FINAL-04 獨立審查結論 PASS、無缺陷（審查員親手重跑 307／307 標準＋反序、13 單獨 23／23、deno check exit 0、edge-func 35／35、自寫探針 6／6）；B-FINAL-05 `supabase/REMOTE_APPLY.md` 及 `ROLLBACK.md` 修正（三檔備份、`--db-url` 棄用改 `--remote`、pg_dump 至少 17、Q1–Q6 套用後預期、部署前停止點、Docker 待確認探針；審查員已親查 CLI 官方文件與 pg_dump 手冊核對屬實）；B-FINAL-06 文件更新（TEST_PLAN／HANDOFF／TODO_LIST／本檔）＋分批推送（測試批 6a06579e，文件批本輪推送）。新增決策卡 D-FINALQA-01（P3，16 號套件 B07-09b 依賴 10 號套件對話 `bbbbbbbb-0096`，僅基線後置順序 FAIL；審查員建議選項 A，**待用戶確認**）；`finalqa-results.md` §2.4 用詞更正（基線後置 6 項 FAIL 為基線套件 5 項＋16 號套件 1 項，非「全在基線套件」）。未決事項：D-FINALQA-01、F-14／F-09／F-18、F-23 前端遮罩提示、Resend 真實郵件驗證、全部 REMOTE TEST REQUIRED（皆 NOT RUN）。正式遠端套用仍待使用者批准。
- 2026-12-03 — V02-SEC-07 完成（產品政策定案與部署前影響評估）：八項政策已定案登記（DECISIONS.md）——D-FINALQA-01 選項 A（接受「基線先」為必要執行順序）、F-14 上限 posts 35／reports 10／conversations 15（UTC 日，與現有實作一致，無需修改）、F-14-PAIR 每對每日 1 條（計數及例外規則待定案）、F-09 暫收回 authenticated reviews INSERT（方案 A，新 migration 0013，待實作批准）、F-18 初期僅產品所有者本人任管理員（帳號待安全配置）、F-23 前端遮罩提示排 Stage C（C-F23-01～04）、開始評估 Resend（不購買／不配置／不啟用；最大阻斷為無自有寄件網域，未確認事項 U-01～U-14）、正式公開前收緊 CORS（白名單＋Vary: Origin＋補齊 Allow-Headers）；唯讀影響評估 P01–P07 及回歸測試計畫（目標 317／317 × 3 輪，約 0.75–1.0 × Final QA，約 6–10 人時）見 `branch/V02-SEC-07-IMPACT.md`；Mac 預檢文件修正（REMOTE_APPLY.md／ROLLBACK.md，P07 9 高／13 中／8 低，6 項待 Mac 探針確認）。本輪不改業務程式碼／migration／Edge Function／遠端資料庫。待決事項：F-14-PAIR 計數規則（10 項）、舉報申訴渠道、實作批次批准（migration 0013、夾具重設、CORS 收緊）、Resend 真實郵件驗證、全部 REMOTE TEST REQUIRED（皆 NOT RUN）。正式遠端套用、Edge Function 部署、Stage C、V0.3、付費服務均未批准。
- 涉及檔案：branch/V02-SEC-07-IMPACT.md（新增）、branch/DECISIONS.md、branch/TEST_PLAN.md、branch/TODO_LIST.md、branch/HANDOFF.md、branch/CHANGELOG.md（本檔）、supabase/REMOTE_APPLY.md、branch/ROLLBACK.md。
- 2026-12-03 — V02-SEC-08 完成（政策實作與部署前驗收）：migration 0013（SHA `2c4398f9…`，255 行：情境化 F-14-PAIR 守衛——`posts.event_id`、`conversations.context_key`、生成列 `party_lo`／`party_hi`、守衛函數 2 個、觸發器 2 個、索引 2 個——＋F-09 一句 `REVOKE INSERT ON public.reviews FROM authenticated`）；夾具重設（新增 `02c-pair-context.sql` 僅 B07 庫、03／05／07／08／10／16 改寫、00b 鏡像收回 tester 的 reviews INSERT、rebuild-b07.sh 迴圈參數化、12 號檔 B01-05 探針修復）；CORS 收緊（delete-account 白名單反射：正式僅 `https://laicheukwan.github.io` 精確比對、開發僅 8000 埠預設關、全部回應帶 `Vary: Origin`、OPTIONS 補齊四項標頭＋`Max-Age: 86400`）；UI V2 前端契約交付（`V02-SEC-08-UI-CONTRACT.md`，只交付契約、不改前端程式碼）。完整回歸三輪＋反序輪皆 333／333 PASS（基線 126／126；舊 317 目標作廢；新增 27 項）；`deno check` PASS、Edge Function mock 35→52 PASS；獨立審查 CONDITIONAL PASS（唯一缺陷 D-REV-01 文件行已修正）；物件計數函數 40→42、觸發器 distinct 60→62、SECURITY DEFINER 16→17、索引 51（遷移層）。0001–0012 凍結未動。D-7（0013 是否與 0001–0012 同批首次遠端套用）留待部署決策，未定；正式遠端套用、Edge Function 部署、Stage C、V0.3、付費服務均未批准。第一批推送 commit `4a27232d33f678473f91670c2bda4fa8b43b4523`。
- 涉及檔案：supabase/migrations/20261202000013_pair_limit_reviews_pause.sql、supabase/functions/delete-account/index.ts、dbtest/00b-grants.sql、dbtest/02b-fixtures.sql、dbtest/02c-pair-context.sql（新增）、dbtest/03-rls-tests.sql、dbtest/05-grant-check.sql、dbtest/07-s2-tests.sql、dbtest/08-round6-tests.sql、dbtest/10-round6c-tests.sql、dbtest/12-b01-tests.sql、dbtest/16-b07-tests.sql、dbtest/16-b07-concurrency.sh、dbtest/rebuild-b07.sh、dbtest/stage-b/edge-func/handler.mock.test.ts、dbtest/stage-b/edge-func/README.md、dbtest/stage-b/edge-func/sec08-04-deno-check.log、dbtest/stage-b/edge-func/sec08-04-test.log、sec08/01-context-model.md、sec08/02-f09-revoke-plan.md、sec08/03-fixture-scope.md、sec08/04-cors-design.md（以上新增）、dbtest/stage-b/sec08/（審查、回歸、日誌、探針，新增）、V02-SEC-08-UI-CONTRACT.md（新增）、branch/DECISIONS.md、branch/TEST_PLAN.md、branch/TODO_LIST.md、branch/HANDOFF.md、branch/CHANGELOG.md（本檔）、supabase/REMOTE_APPLY.md、branch/ROLLBACK.md。
- 2026-12-04 — V02-SEC-09 完成（service_role 統一判斷＋standalone 上限＋活動重新關聯版本化＋快照時間解析＋UTC 日邊界顯式錨定）：migration 0014（SHA `8d4ca54d6e730d961137961201c120e84f502ead`，1417 行；修復前 `cd060910…`、1367 行：`is_service_role()` 統一 helper——JWT role 或 session_user 雙條件，不讀 `current_role`；standalone 每對每日 K=2；`relink_post_event()` 唯一入口＋過渡別名表 `event_context_aliases`＋唯讀視圖 `v_context_key_audit`；快照三欄＋`snapshot_time_precision` 枚舉＋場館時區表 `venue_timezones`（31 列種子）＋解析器 `parse_snapshot_time`＋回填 v2；四函數日邊界雙重 `AT TIME ZONE 'UTC'`）；完整回歸（回歸工人親手 run3）standard／repeat 405／1（R-35，已知接受）／1 SKIP／2 NOT RUN、reverse 380／23（5 已知接受＋16 基線順序假象＋2 衍生元測試）、baseline-last 402／4，總數 333→409（＋76，無移除、無更名）；`deno check` PASS、Edge Function mock 52／52；獨立審查 CONDITIONAL PASS（唯一缺陷 D-REV-SEC09-01，P2，relink 別名鏈缺口，已修復：寫入前解析舊值 canonical 並寫入舊 canonical → 新 canonical 列；機制更正：審查報告 §6「PK 衝突丟棄」說法不準確，實為 `v_has_conv` 門檻跳過，結論屬實；附帶修復幽靈稽核列 MC-24 12／12 及 O-1 REVOKE ALL；新增 B07-14ae／14af／14ag）；複審 PASS（無缺陷；標準輪親手重跑 412 項＝408 PASS／1 FAIL（R-35）／1 SKIP／2 NOT RUN，未解釋 FAIL 零）；物件計數表 20、政策 35、觸發器 distinct 63（event 列 92）、函數 50、索引 56、外鍵 29、SECURITY DEFINER 20、視圖 1。0001–0013 凍結 13／13 未動。身份安全契約更新（對接 R02 §6 C1–C6，寫入 DECISIONS.md）＋UI V2 介面影響清單（`V02-SEC-09-UI-CONTRACT.md`，只交付契約、不改前端程式碼）。待決策：D-PEND-01～18、A5 §5 D-1～D-5、A3 §9 D-01／D-02／D-04／D-05／D-06／D-10、D-7／M-02（0013／0014 批次）、HQ-PM-D11 未批准。正式遠端套用、Edge Function 部署、Stage C、V0.3、付費服務均未批准。第一批推送 commit `84dc8a110ea1680ae4ae885c2666fa095c645bf9`。
- 涉及檔案：supabase/migrations/20261202000014_sec09_service_role_context_snapshot_timezone.sql（新增）、dbtest/02b-fixtures.sql、dbtest/02c-pair-context.sql、dbtest/08-round6-tests.sql、dbtest/15-b05-tests.sql、dbtest/16-b07-tests.sql、dbtest/rebuild-b07.sh、dbtest/17-sec09-context-tests.sql、dbtest/17-sec09-concurrency.sh、dbtest/18-sec09-sr-tests.sql、dbtest/19-sec09-snapshot-tests.sql、dbtest/20-sec09-tz-tests.sql、dbtest/21-sec09-mc-tests.sql、dbtest/21a-mc19-scale-setup.sql、dbtest/21a-mc19-scale-verify.sql、dbtest/21b-mc22-drill.sql、dbtest/21c-mc25-drill.sql、dbtest/21d-mc26-drill.sql、dbtest/21e-mc07-scenb.sql、dbtest/21f-mc08-prehash.sql、dbtest/21g-sec09-resolve-skips.sql、dbtest/rebuild-sec09.sh、dbtest/rebuild-sec09-run3.sh、dbtest/rebuild-sec09-fix.sh、dbtest/rebuild-sec09-review2.sh（以上新增）、sec09/01-servicerole-design.md、sec09/02-context-design.md、sec09/03-snapshot-design.md、sec09/04-migration-compat.md、sec09/05-timezone-analysis.md（以上新增）、dbtest/stage-b/sec09/（審查、回歸、日誌、探針，新增）、V02-SEC-09-UI-CONTRACT.md（新增）、branch/DECISIONS.md、branch/TEST_PLAN.md、branch/TODO_LIST.md、branch/HANDOFF.md、branch/CHANGELOG.md（本檔）、supabase/REMOTE_APPLY.md、branch/ROLLBACK.md。
- 待填：A02–A05 實作與驗收結果。

## V0.1 — 靜態站 + PWA + 自動抓取（已上線）

### 2026-12-01 — ebedf6a

- 清除演示數據：種子帖子／交易／對話／評價清空，頻道計數歸零，投票假百分比去掉；升數據版本至 2026-12-02-launch-clean。
- 涉及檔案：index.html。

### 2026-12-01 — f92c361

- 刪掉頂欄麵包屑裡的「我的追星空間」，只留當前頁名；頁面內「追星」字樣清零。
- 涉及檔案：index.html。

### 2026-12-01 — 12ef989

- 分享標題與 manifest 名稱改為 CHASING；頁面標題 `<title>CHASING</title>`。
- 涉及檔案：index.html、manifest.webmanifest。

### 2026-12-01 — ba2187d

- logo 改文字版：hero 與側欄 CHASING 用品牌藍斜體粗字渲染，解決白字圖片在淺色底上的毛邊；加全局報錯提示，出錯時提示刷新。
- 涉及檔案：index.html。

### 2026-12-01 — a6212f0

- PUBG 更新：補 12 月 2 日聽歌會時間（18:50–19:20 北京時間），新增 12 月 11 日伊斯坦布爾 PUBG UNITED 開幕式。
- 涉及檔案：data/curated-events.json（146→147 條）。

### 2026-11-30 — 8349668

- 日曆跟隨藝人篩選：藝人篩選改多選共享狀態，列表與日曆共用；日曆頁加藝人多選 chips。
- 涉及檔案：index.html。

### 2026-11-30 — 9e592f4

- 去掉頂欄重複的「+」發布按鈕，保留 FanHub 頁內的發布入口。
- 涉及檔案：index.html。

### 2026-11-30 — 99f2176

- FanHub：頻道官方頁改各團真實頁面（IVE→Berriz，其餘→Weverse 藝人頁）；補發布表單打開函數與類型切換（openPostModal、onPostKindChange），頻道加「發布情報」；升演示數據版本。
- 涉及檔案：index.html。

### 2026-11-30 — 0803ebf

- 「互助」改名 FanHub；周邊價格與預算改人民幣（¥）。
- 涉及檔案：index.html。

### 2026-11-30 — 52a72b0

- 地區篩選框改名：全球 · 全部範圍 → 全部地區。
- 涉及檔案：index.html。

### 2026-11-30 — effc581

- 網站內容調整（10 項）：標語換 logo、統計塊去掉、免費徽章去掉、頭像暱稱可改、簡化外觀、爬蟲按鈕改下拉刷新、隱藏 AI 同步、粉絲團與互助改 Fans In、提示卡移到底、頻道卡片改名。
- 涉及檔案：index.html。

### 2026-11-30 — b4432bb

- 修正 7 個早一天的日期（KGMA、NOL、5 場簽售會；Berriz 全日程 KST 換算）。
- 涉及檔案：data/curated-events.json。

### 2026-11-30 — 4b935be

- Berriz 日曆接入自動抓取（第 7 個來源，KST 日期換算）。
- 涉及檔案：scripts/fetch-events.mjs。

### 2026-11-30 — 918d5d6

- Berriz 公告接入自動抓取（第 6 個來源）。
- 涉及檔案：scripts/fetch-events.mjs。

### 2026-11-30 — 705bd0b

- 新增 ASEA 2027 首輪投票行程（Liz 最佳 Solo、IVE 最佳女團，12 月 13 日 22:59 CST 截止）。
- 涉及檔案：data/curated-events.json（145→146 條）。

### 2026-11-29 — cebf7bf

- Berriz 補錄 Batch 2：行程由 74 條增至 145 條（巡演、打歌、發售、頒獎等歷史檔）。
- 涉及檔案：data/curated-events.json。

### 2026-11-29 — a285711

- Berriz 補錄 Batch 1：新增 33 場簽售會＋出道五周年直播等 35 條；刪除錯誤的 AAA Day 1（元英不主持）條目。
- 涉及檔案：data/curated-events.json（40→74 條）。

### 2026-11-28 — e448f09、928b771

- 新增行程日期範圍篩選；新增簽售會與活動類型篩選。
- 涉及檔案：index.html。

### 2026-11-28 — 2751db2

- 補齊 13 場打歌舞台的固定播出時間與公開廳場館名。
- 涉及檔案：data/curated-events.json。

### 2026-11-28 — d641a0d

- 補錄 2026 年 IVE 全部行程 30 條（發售／打歌／演唱會／頒獎／快閃／展覽）。
- 涉及檔案：data/curated-events.json。

### 2026-11-28 — 45a6dd7

- 簽售會單獨打標籤，自動識別承辦平台記到 platform 欄位。
- 涉及檔案：scripts/fetch-events.mjs。

### 2026-11-28 — 4c24d89

- 新增 IVE x MINIVE 香港快閃店 2026-12-04～12-20（人工核實）。
- 涉及檔案：data/curated-events.json。

### 2026-11-28 — e3ddbeb、960b3ad

- 合併 2026-11-27 發布包與應用程式；部署合併版（logo #567ACE、PWA、共享行程）。
- 涉及檔案：index.html、manifest.webmanifest、sw.js、.github/workflows/update-events.yml。

### 2026-11-26 — c438e50

- 首次上傳專案檔案。

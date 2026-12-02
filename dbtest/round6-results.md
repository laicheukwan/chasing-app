# CHASING V0.2 第 6 輪修復結果（V02-SEC-06，F-01～F-08）

> 執行者：第一層修復工作者。分支 v0.2-accounts-sync（HEAD bbf62d0b，main c8bc2b1 未動）。
> 環境：本機隔離 PostgreSQL 17.12，叢集 /var/lib/postgresql/testdata，port 5433，
> 資料庫 chasing_test。測試 harness：dbtest/（00-setup.sql stub auth／storage；
> 無真實 JWT／Storage／Realtime／PostgREST——結果須標明此差異，見 §6）。
> 瀏覽器測試 NOT RUN（原因見 §6）；本輪不改前端 index.html。
> 證據：完整重建＋基線輸出全文見 `dbtest/round6-final.log`；
> 修復前基線重現（87／87）見 `/tmp/round6-baseline-rerun.log`；
> 中途一輪（含 R-84 失敗）見 `/tmp/round6-run2.log`。

## 1. 執行摘要

| 套件 | 項目 | 結果 |
| --- | --- | --- |
| RLS 03＋03c（R-01～R-55） | 54 | 54 PASS／0 FAIL |
| 授權 05（G-01～G-09） | 9 | 9 PASS／0 FAIL |
| S0 06（S0-00～S0-08） | 9 | 9 PASS／0 FAIL |
| S2 07（R-56～R-70，含 R-65 擴充版） | 15 | 15 PASS／0 FAIL |
| 第 6 輪 08（R-71～R-85） | 15 | 15 PASS／0 FAIL |
| 第 6 輪 08（G-10～G-14） | 5 | 5 PASS／0 FAIL |
| 並行上限 04（C3） | 1 | 通過（10 條，第二會話被拒） |
| **合計** | **107＋並行** | **107／107 PASS** |

- F-01～F-08 全部就地修正於既有 migration 檔，**未新增 migration**。
- 未修改 TEST_PLAN.md、DECISIONS.md、AGENTS.md、HANDOFF.md、TODO_LIST.md、
  CHANGELOG.md、A02-EDGE-FUNCTION.md、STAGE-B-PREP.md、TEST-ENV-README.md。
- 未推送 GitHub、未碰 main、未做遠端連線、未使用任何資料庫密碼。

## 2. 各項修復（F-01～F-08）

### F-01（P0，T-REV-04）：contact_revealed_at UPDATE 防偽造——已修復，已驗證 PASS

- 修復內容：0003 的 UPDATE 分支檢查已在檔內（前輪就地修正），本輪核實
  INSERT 分支（:150-151）與 UPDATE 分支皆在；無需再改 0003。
  0003 新 blob SHA：`5936db8c6a845918cd782cbb2e5cbbdc6b8af5e1`
  （因 F-02／F-03／F-04／F-05／F-08a 同檔修改而變；F-01 本身無新增改動）。
- 測試：
  - R-65 已擴充為完整版（07-s2-tests.sql）：發起人 C 與帖主 A 各自
    `UPDATE conversations SET contact_revealed_at = now()` 皆被明確拒絕、
    值仍為 NULL；post_id／initiator_id 改動被拒、三欄維持不變；
    四次錯誤訊息皆為「不允許修改此欄位」，無表名／欄位名。**PASS**
  - R-84（08 新增）：service_role 仍可寫入 contact_revealed_at（寫入後驗證
    非空，再還原為 NULL）；正常 decline／close 不受影響；
    accept 由 07 的 R-66 覆蓋。**PASS**
  - T-A01-01 conversations 相關項：RLS 54＋S2 15 重跑全過。**PASS**
- 證據：`dbtest/round6-final.log`（R-65、R-84）。

### F-02（P1，T-REV-02）：對話新增驗證 owner 與帖子作者一致——已修復，已驗證 PASS

- 修復內容：0003 就地修改——conversations insert 政策改為
  `auth.uid() = initiator_id AND EXISTS (posts：id = post_id
  AND author_id = owner_id AND status = 'published' AND deleted_at IS NULL)`；
  guard_conversation_status INSERT 分支同步加同一檢查
 （帖子未發布／已軟刪／作者已刪帳號時皆拒絕；查詢受 posts RLS 限制，
  未發布帖子對申請人不可見、查不到同樣拒絕，與政策層一致）。
  0003 新 blob SHA：`5936db8c6a845918cd782cbb2e5cbbdc6b8af5e1`。
- 測試：
  - R-71：owner 非作者（P1 作者 A、owner 寫 C）被拒、未寫入。**PASS**
  - R-72：對 pending（P7）／rejected／已軟刪帖子申請皆被拒、未寫入。**PASS**
  - R-73：帖子作者已刪帳號（author_id 為 NULL）時申請被拒、未寫入。**PASS**
  - R-74：正常申請（C→A，P2 已發布）通過，pending、揭露時間為空。**PASS**
  - 夾具同步修正（02b-fixtures.sql）：P1–P5 改為先由 service_role 發布再建對話；
    C1–C5 改為 initiator=B、owner=A（＝帖子作者）；舊夾具
    initiator=A／owner=B／帖子作者=A 在新規則下已不合法。
    03-rls-tests.sql 同步修正：C6 改為 B→A（P4，已發布，C4 已關閉故可再申請），
    R-47 的 C8 改為 B 申請、A 拒絕、B 再申請（唯一索引擋下）。
    既有 RLS 54／S2 15／S0 9 重跑全過。**PASS**
- 證據：`dbtest/round6-final.log`（R-71～R-74，RLS／S2 統計）。

### F-03（P1，T-REV-01）：禁止 pending 對話發送訊息——已修復，已驗證 PASS

- 修復內容：0003 就地修改——messages insert 政策的 EXISTS 子查詢加
  `c.status = 'accepted'`（按 T-REV-01 修復 SQL，僅改政策，未動守衛）。
  0003 新 blob SHA：`5936db8c6a845918cd782cbb2e5cbbdc6b8af5e1`。
- 測試：
  - R-75：pending／declined／closed 對話發訊息皆被拒、未寫入。**PASS**
    （只斷言被拒，不驗訊息結構：RLS 政策違規是 Postgres 原生訊息、本身含表名，
    與 R-24 同一既有做法。）
  - R-76：accepted 對話（C1）雙方皆可發。**PASS**
  - 10 條上限行為不變：C3 並行重跑通過（10 條，第二會話被拒）；
    G-06／G-13 仍以守衛訊息拒絕第 11 條。**PASS**
- 證據：`dbtest/round6-final.log`（R-75、R-76、並行結論、G-06、G-13）。

### F-04（P1，T-REV-07）：已發布帖子改內容後重新審核——已修復，已驗證 PASS

- 修復內容：按**已批准決策**（作者可以修改自己發布的帖子，修改後必須重新審核），
  **未用**審查員的拒絕 SQL。0003 guard_post_status UPDATE 分支新增：
  若 old.status='published' 且 new.status='published' 且 new.deleted_at 為空，
  且 title／body／kind／price／deal_type／venue／meet_where／meet_time／star_id
  任一改動 → 將 new.status 置為 'pending'（重新審核；狀態轉換本身就是決策規定的
  審核流程，作者看得到帖子變為 pending，不是 D014 禁止的靜默還原）。
  只改 status 為 closed／pending、設 deleted_at 時不受影響；
  正在下架（deleted_at 非空）時不轉 pending，避免已下架帖子復活為待審。
  「改為 published」與「轉移 author_id」仍明確拒絕；未引入版本管理架構。
  0003 新 blob SHA：`5936db8c6a845918cd782cbb2e5cbbdc6b8af5e1`。
- 測試：
  - R-77：已發布帖 P3 改標題→轉 pending、標題已改；匿名查 P3 為 0（公開列表
    只給 published）；作者直接改 status 為 published 被拒、改 author_id 被拒。**PASS**
  - R-78：正常下架（只改 status 為 closed、設 deleted_at）放行。**PASS**
  - 既有 R-12（自行發布被拒）、R-14／R-60（轉移作者被拒）、R-61（待審帖改標題放行）
    重跑全過。**PASS**
- 證據：`dbtest/round6-final.log`（R-77、R-78、R-12、R-14、R-60、R-61）。

### F-05（P1，T-REV-08）：禁止偽造 created_at——已修復，已驗證 PASS

- 修復內容：按 T-REV-08 修復 SQL——
  - 0001 protect_profile_server_fields 加 created_at 改動即拒絕；
    新 blob SHA：`e283b99e70bac30b83f5dbe052b2c2bdcd0b5055`。
  - 0005 protect_notification_fields 加 created_at 改動即拒絕；
    新 blob SHA：`1f06d50ac36dd992e0c75ffe955fdde7d3ee3ee3`。
  - 0003 guard_conversation_status UPDATE 分支加 created_at 改動即拒絕；
    新 blob SHA：`5936db8c6a845918cd782cbb2e5cbbdc6b8af5e1`。
  - posts 的 created_at 由 F-04 的 guard_post_status 覆蓋（改動即拒絕、不轉 pending；
    檢查置於轉 pending 邏輯之前）。
  - messages.created_at 因 M2 觸發器已受保護，不在此列；
    reviews／reports／claim_codes 無使用者 UPDATE 政策，不受影響。
- 測試：
  - R-79：改自己帖子（P6）／對話（C1）／通知／profile 的 created_at 皆被明確拒絕、
    四處值維持不變、訊息無結構資訊。**PASS**
  - R-80：正常寫入不受影響（待審帖改標題、標通知已讀、改 bio 皆成功）。**PASS**
- 證據：`dbtest/round6-final.log`（R-79、R-80）。

### F-06（P1，T-REV-09）：禁止偽造舉報處理狀態及處理人員——已修復，已驗證 PASS

- 修復內容：0004 新增 guard_report_fields()＋trg_reports_guard_fields——
  INSERT 時 status 非 'open' 或 handled_by／handled_at 非空 → 拒絕；
  UPDATE 時只有 service_role 或 is_admin() 可改，管理員只得改狀態與處理資訊
  （status／handled_by／handled_at），reporter_id／target_*／type／detail／
  created_at 不可改。
  **與字面解讀的差異（已記錄，見 §5 N-03）**：service_role 在 UPDATE 時全面放行，
  而非「只准改狀態與處理資訊」——S0 匿名化流程由 service_role 執行，須改寫
  reporter_id／target_user_id／handled_by／detail；若連 service_role 都只准改
  狀態與處理資訊，匿名化會被擋下，與任務 F-06(e) 要求衝突。此做法與 0003 各守衛
  的 service_role 提前放行一致，已在 0004 註解中說明。
  0004 新 blob SHA：`8dd91484336d2f979068bd2be46f893a1162b95f`。
- 測試：
  - R-81：(a) 帶 status='actioned'／handled_by 新增皆被拒；(b) 正常舉報（open）放行；
    (c) 非管理員 UPDATE 自己的舉報 0 列；(d) 管理員改 status／handled_by 放行，
    改 detail／reporter_id 被拒。**PASS**
  - (e) S0 9 項重跑全過；S0-02 覆蓋匿名化流程中 reports 經新守衛改寫（REP-D1／D2）。**PASS**
- 證據：`dbtest/round6-final.log`（R-81、S0 統計、S0-02）。

### F-07（P1，T-REV-10）：收緊 Storage 授權——已修復，已驗證 PASS

- 修復內容：0007 就地修改——storage 授權改為：anon 只讀全部 storage 表；
  authenticated／service_role 對 storage.objects 完整寫入、對 storage.buckets 只讀；
  刪除 storage 的 alter default privileges 四條（未來 storage 新表不自動授權，
  改由新增該表的 migration 顯式授權；public schema 預設授權保留，F-11 已定案）。
  0007 新 blob SHA：`915616a3c1755ea9a37cc9aee79151efc022a31f`。
- 測試：
  - 授權 9 項（G-01～G-09）重跑全過。**PASS**
  - G-10：authenticated 建 bucket 被權限拒絕（42501）、未寫入；讀 buckets 正常。**PASS**
    （以 stub 環境可測範圍為準：stub 的 storage.buckets 未開 RLS，拒絕來自權限層；
    真實 storage.buckets 政策核查 V-01 屬套用後唯讀核查，已列入 REMOTE_APPLY.md，本輪不做。）
  - G-11：authenticated 上傳／更新／刪除本人頭像檔案皆正常。**PASS**
  - G-14：匿名讀取頭像仍正常（讀到 A 的公開頭像 2 個）。**PASS**
  - 既有 R-39～R-43／G-07／G-08（頭像越權與授權）重跑全過。**PASS**
- 證據：`dbtest/round6-final.log`（G-01～G-14、R-39～R-43）。

### F-08（P1，T-REV-11）：封閉原始未遮罩內容的直接存取入口（V0.2 範圍）——已修復，已驗證 PASS

- 修復內容（兩部分，皆按已批准決策；完整訊息 Edge Function 屬 V0.3，**未做**）：
  - (a) 0007 收回 authenticated 對 messages 表的直接 SELECT
    （`revoke select on public.messages from authenticated;`）。
    連帶問題已處理：guard_message_limit 改為 SECURITY DEFINER 並鎖定
    search_path（見 0003），觸發器內部計數不受權限收回影響；
    寫入（INSERT／UPDATE 標已讀）仍保留，RLS 與守衛繼續把關。
    **更正（第 6 輪第二輪，F-24）**：「寫入（INSERT／UPDATE 標已讀）仍保留」
    的說法不成立——只對「不帶 RETURNING 的 INSERT」成立（G-13 證實）；
    UPDATE 標已讀因 PostgreSQL 要求 SELECT 權限而被 42501 拒絕（G-16 實測），
    PostgREST return=representation 的 INSERT 亦同，只有 return=minimal 可寫入。
    記錄為 V0.2 已知限制（直接 API 的標已讀已封閉，V0.3 由 Edge Function 負責）；
    不建議為此恢復 SELECT。詳見下方「第 6 輪第二輪修復結果」F-24。
    anon 的 SELECT 授權保留：anon 經 RLS 查 messages 恆為 0 列
    （select 政策要求參與者身份，匿名 auth.uid() 為 NULL），不構成存取入口
    （見 §5 N-02）。
    **更正（第二輪，N-02）**：anon 的 SELECT 已一併收回（0007 新 blob
    `9d1923f6e3777204ccb49341ade8a4232fbffd94`），收回後 anon 查 messages
    報 42501；零功能影響（V0.2 無前端讀訊息）。詳見下方第二輪章節。
    0007 新 blob SHA：`915616a3c1755ea9a37cc9aee79151efc022a31f`；
    0003 新 blob SHA：`5936db8c6a845918cd782cbb2e5cbbdc6b8af5e1`。
  - (b) 0008 新增 mask_contact_on_write()（SECURITY DEFINER，search_path 鎖定）＋
    trg_posts_mask_contact／trg_reviews_mask_contact：在寫入時以 redact_pii
    遮罩 posts（body／venue／meet_where／meet_time）與 reviews（body）中的聯絡方式。
    本函數須保留 EXECUTE 授權（0007 預設授權）：觸發器函數須由觸發使用者持有
    EXECUTE，收回會導致寫入失敗（F-11 流程規範）。
    NULL 保持 NULL（redact_pii 會把 NULL 轉為空字串，函數內先判斷）。
    0008 新 blob SHA：`0ab1b7e2e7c825f0b5310603fd139428503aa158`。
  - 限制（best-effort，與 redact_pii 相同）：只處理連續數字的手機（中／台／港）與郵箱；
    帶空格或橫線的手機、微信號、QQ 號、姓名等不在範圍，**不得對外宣稱已完全消除聯絡方式**。
- 測試：
  - G-12：authenticated 直接查 messages 被權限拒絕（42501）；守衛觸發器函數
    guard_message_limit／mask_contact_on_write 直接呼叫皆報錯
    （`trigger functions can only be called as triggers`，PL/pgSQL 拒絕編譯、不回傳資料）；
    redact_pii 直接呼叫被權限拒絕。**PASS**（任務要求的判斷已實測驗證，見 §5 N-05。）
  - G-13：收回 SELECT 後 accepted 對話發訊息仍正常，第 11 條仍被守衛拒絕。**PASS**
  - R-82：posts／reviews 寫入含手機號／郵箱 → 存入值已被遮罩、原文不可得；
    meet_time NULL 保持 NULL。**PASS**
  - R-83：正常帖子／評價寫入不受影響，內文原樣存入。**PASS**
  - R-85：public schema 無視圖；SECURITY DEFINER 函數恰為核准的 4 個
    （handle_new_user／anonymize_user／guard_message_limit／mask_contact_on_write），
    守衛函數皆非 SECURITY DEFINER。**PASS**
  - 0007 預設授權保留（public schema），未擅自收緊。**PASS**（R-85 覆蓋函數清單。）
- 證據：`dbtest/round6-final.log`（G-12、G-13、R-82、R-83、R-85）。

## 3. 完整基線重跑結果

- 執行：`bash dbtest/rebuild-pg17.sh`（重建＋全部套件），輸出全文見
  `dbtest/round6-final.log`。
- RLS 54／授權 9／S0 9／S2 15／第 6 輪 R 15／第 6 輪 G 5，共 **107／107 PASS**；
  並行 C3 通過（測試前 9 條，會話1 exit=0、會話2 exit=1，測試後 10 條）。
- 修復前基線重現：`bash dbtest/rebuild-pg17.sh`（改檔前）87／87 PASS，
  見 `/tmp/round6-baseline-rerun.log`。
- 中途記錄：第一次含 08 的完整重建（`/tmp/round6-run2.log`）為 106／107，
  唯一失敗 R-84 是測試檔本身的授權疏漏（tester 無權讀 service_role 建立的
  test_r84_sr 暫存表），已補 `grant select … to tester` 並重跑全過；
  產品程式碼未因此改動。

## 4. TEST_PLAN.md 併入清單（供協調員併入；本輪未直接改 TEST_PLAN.md）

以下逐條列出 T-REV-01～11 狀態更新的確切文字。「狀態」與「測試結果」欄依此改寫；
未列出的欄位不動。

- **T-REV-01（F-03）**：狀態改為「**已修復，已驗證**」。測試結果欄改為：
  「PASS——messages insert 政策已加 `c.status = 'accepted'`（0003 新 blob
  `5936db8c6a845918cd782cbb2e5cbbdc6b8af5e1`）；回歸 R-75（pending／declined／closed
  發送被拒）、R-76（accepted 雙方可發）PASS；10 條上限不變（C3 並行重跑通過、
  G-06／G-13 仍拒第 11 條）。證據：dbtest/round6-final.log。」
- **T-REV-02（F-02）**：狀態改為「**已修復，已驗證**」。測試結果欄改為：
  「PASS——0003 insert 政策＋guard INSERT 分支已加 owner＝作者／published／未軟刪檢查
  （0003 新 blob `5936db8c6a845918cd782cbb2e5cbbdc6b8af5e1`）；回歸 R-71（owner 非作者
  被拒）、R-72（pending／rejected／已軟刪申請被拒）、R-73（作者已刪帳號申請被拒）、
  R-74（正常申請通過）PASS；夾具 02b 已同步修正（先發布 P1–P5、C1–C5 改為 B→A）。
  證據：dbtest/round6-final.log。」
- **T-REV-03**：狀態維持「PASS」，但物件計數須更新為修復後實測值（見 §5 備註）：
  測試結果欄補一句：「第 6 輪修復後重計（PostgreSQL 17.12，chasing_test）：
  表 14（RLS 全開）、政策 32（28 public＋4 storage）、觸發器 20
  （原 17，＋trg_reports_guard_fields／trg_posts_mask_contact／
  trg_reviews_mask_contact）、函數 13（原 11，＋guard_report_fields／
  mask_contact_on_write）、索引 18（顯式建立者，不含主鍵／唯一自動索引）、
  外鍵 25（全 restrict）——其餘與 ROLLBACK.md 第 0 節一致。」
- **T-REV-04（F-01）**：狀態改為「**已修復，已驗證**」。測試結果欄改為：
  「PASS——0003 的 INSERT 與 UPDATE 分支檢查皆確認在檔；R-65 已擴充為完整版
  （任一參與方 UPDATE 偽造 contact_revealed_at 被明確拒絕、值仍為 NULL、
  錯誤訊息無表名／欄位名）PASS；R-84（service_role 仍可寫入、正常 decline／close
  不受影響）PASS；T-A01-01 conversations 相關項重跑全過（RLS 54＋S2 15）。
  證據：dbtest/round6-final.log。基線報告舊版「R-65 PASS」只覆蓋舊版案例，
  不代表 F-01 完整驗證，此處以擴充版為準。」
- **T-REV-05**：狀態維持「PASS」，測試結果欄補一句：「第 6 輪修復後備註：
  0007 的 storage 授權已收緊（F-07）、messages SELECT 已收回 authenticated（F-08a），
  授權模型仍與 RLS 一致；新增 2 個 SECURITY DEFINER 函數（guard_message_limit、
  mask_contact_on_write）皆有 search_path 鎖定；0007 的 alter default privileges
  只保留 public schema（F-11 流程規範）。」
- **T-REV-06（F-05 部分＋F-14 部分＋F-11）**：第 (1) 項狀態改為「**已修復，已驗證**」，
  改寫為：「(1) notifications 的 created_at 已隨 F-05 修復（0005
  protect_notification_fields 已加檢查，R-79 覆蓋）；(2) Storage／posts／reports／
  conversations 建立仍無數量／頻率上限（待辦，見 T-REV-16）；(3) is_admin()
  search_path 未動（待辦）；(4) 0007 的 alter default privileges：storage 四條已刪除
  （F-07），public 保留（F-11 流程規範）。」其餘文字不動。
- **T-REV-07（F-04）**：狀態改為「**已修復，已驗證（按已批准決策）**」。測試結果欄改為：
  「PASS——按已批准決策實作（作者可以修改自己發布的帖子，修改後必須重新審核），
  未用審查員的拒絕 SQL：guard_post_status UPDATE 分支在已發布帖子內容改動時將
  new.status 置為 'pending'（0003 新 blob `5936db8c6a845918cd782cbb2e5cbbdc6b8af5e1`）；
  回歸 R-77（改標題→pending、匿名不可見、自行發布／轉移作者被拒）、R-78（正常下架放行）
  PASS。證據：dbtest/round6-final.log。」
- **T-REV-08（F-05）**：狀態改為「**已修復，已驗證**」。測試結果欄改為：
  「PASS——0001 protect_profile_server_fields、0005 protect_notification_fields、
  0003 guard_conversation_status UPDATE 分支各加 created_at 改動即拒絕；
  posts 的 created_at 由 F-04 的 guard_post_status 覆蓋（改動即拒絕、不轉 pending）；
  回歸 R-79（四處 created_at 被拒、值不變）、R-80（正常寫入不受影響）PASS。
  新 blob：0001 `e283b99e70bac30b83f5dbe052b2c2bdcd0b5055`、0005
  `1f06d50ac36dd992e0c75ffe955fdde7d3ee3ee3`、0003
  `5936db8c6a845918cd782cbb2e5cbbdc6b8af5e1`。證據：dbtest/round6-final.log。」
- **T-REV-09（F-06）**：狀態改為「**已修復，已驗證**」。測試結果欄改為：
  「PASS——0004 新增 guard_report_fields()＋trg_reports_guard_fields
  （0004 新 blob `8dd91484336d2f979068bd2be46f893a1162b95f`）；回歸 R-81
  （(a) 帶 status='actioned'／handled_by 新增被拒、(b) 正常舉報放行、
  (c) 非管理員 UPDATE 0 列、(d) 管理員改狀態放行、改 detail／reporter 被拒）PASS；
  (e) S0 9 項重跑全過。注意：service_role 在 UPDATE 時全面放行（S0 匿名化須改寫
  reporter_id 等欄位），與字面「只准改狀態與處理資訊」不同，見 round6-results.md §5 N-03。
  證據：dbtest/round6-final.log。」
- **T-REV-10（F-07）**：狀態改為「**已修復，已驗證**」。測試結果欄改為：
  「PASS——0007 已按修復 SQL 修改（0007 新 blob
  `915616a3c1755ea9a37cc9aee79151efc022a31f`）；授權 9 項重跑全過；新增 G-10
  （authenticated 建 bucket 被權限拒絕）、G-11（本人頭像上傳／更新／刪除正常）、
  G-14（匿名讀頭像正常）PASS。V-01 真實 storage.buckets 政策核查仍待套用後唯讀核查。
  證據：dbtest/round6-final.log。」
- **T-REV-11（F-08）**：狀態改為「**已修復，已驗證（V0.2 範圍）**」。測試結果欄改為：
  「PASS（V0.2 範圍：封閉入口＋寫入遮罩；完整訊息 Edge Function 屬 V0.3，未做）——
  0007 收回 authenticated 對 messages 的直接 SELECT（0007 新 blob
  `915616a3c1755ea9a37cc9aee79151efc022a31f`）；guard_message_limit 改為 SECURITY DEFINER
  （0003 新 blob `5936db8c6a845918cd782cbb2e5cbbdc6b8af5e1`）；0008 新增
  mask_contact_on_write 寫入遮罩（0008 新 blob
  `0ab1b7e2e7c825f0b5310603fd139428503aa158`）；回歸 G-12（直接查 messages 被權限拒絕、
  守衛函數直接呼叫報錯不洩漏）、G-13（accepted 發送仍正常、上限仍生效）、R-82／R-83
  （寫入遮罩／正常寫入不受影響）、R-85（無視圖、SECURITY DEFINER 恰為核准的 4 個）PASS。
  遮罩為 best-effort，不得對外宣稱已完全消除聯絡方式。證據：dbtest/round6-final.log。」

## 5. 新發現（記錄，不擴大修復範圍；獨立審查接手）

- **N-01（P2）**：0002 的 user_follows／user_favorites／user_events／user_fanclubs
  有 created_at 欄位＋使用者 `for all` UPDATE 政策，且無任何守衛觸發器——
  同 F-05 類別，使用者可偽造自己集合資料的 created_at。T-REV-08 未列入，
  本輪未修。證據：`supabase/migrations/20261202000002_user_collections.sql`
  （四張表皆有 `created_at timestamptz not null default now()`，政策皆為
  `for all … using (auth.uid() = user_id) with check (auth.uid() = user_id)`，
  無對應 guard／protect 函數）。
  **（第 6 輪第二輪已修復，見下方第二輪章節 N-01；user_preferences.created_at
  同列修復。）**
- **N-02（資訊）**：anon 仍保留 messages 的 SELECT 授權（0007），僅靠 RLS 擋下；
  實測 anon 查 messages 得 0 列（G-12 探針）。任務範圍只收回 authenticated；
  是否一併收回 anon 待審查定案（收回後 anon 查 messages 會變 42501，前端行為不變，
  因本就查不到資料）。
  **（第 6 輪第二輪已修復：anon 的 SELECT 已收回，見下方第二輪章節 N-02。）**
- **N-03（解讀差異，已處理）**：F-06 字面解讀（service_role 也只准改狀態與處理資訊）
  與 S0 匿名化衝突——已按 S0 要求讓 service_role 在 UPDATE 時全面放行，
  並在 0004 註解中說明理由。請獨立審查確認此解讀。
- **N-04（P2）**：作者可把自己的待審帖 status 直接設為 'rejected'
  （guard_post_status UPDATE 分支只擋「改為 published」，未擋自行設為 rejected），
  屬既有缺口、非本輪範圍，記錄待辦。
- **N-05（驗證確認，非缺陷）**：任務描述稱守衛觸發器函數「無觸發器上下文時呼叫即報錯、
  不洩漏資料」——已實測確認屬實：以 authenticated 直接呼叫 guard_message_limit／
  mask_contact_on_write／guard_conversation_status 皆報
  `trigger functions can only be called as triggers`（PL/pgSQL 拒絕編譯），
  無資料回傳（G-12）。redact_pii 直接呼叫則為 42501。
- **備註（測試證據力變化，非缺陷）**：F-08b 實施後，S0-02 的 P8 body 與 R-D1 內文
  遮罩斷言已部分由寫入時遮罩滿足（service_role 寫入夾具時即遮罩）；anonymize 本身的
  遮罩能力仍由 M-D1（訊息，messages 無寫入遮罩）與 REP-D1（舉報，reports 無寫入遮罩）
  的斷言覆蓋證明。S0-02 仍 PASS，但 P8／R-D1 兩處不再能單獨證明 anonymize 的遮罩。

## 6. NOT RUN／BLOCKED 項與 stub 差異

- **瀏覽器測試 T-A06-01／02／04：NOT RUN**——puppeteer-core 隨 VM 消失、
  Chrome 須 WebGL 政策檔（政策檔已隨 VM 更換消失），本輪不重裝整套瀏覽器測試。
  先前已 PASS，且本輪不改前端 index.html；修復為 migration 層，以資料庫測試驗證為準。
- **V-01 真實 storage.buckets 政策核查：NOT RUN**——屬套用後唯讀核查，
  已列入 REMOTE_APPLY.md，本輪不做。stub 環境以 G-10（權限層拒絕）覆蓋可測範圍。
- **Stub 差異（本機測試未覆蓋，須留待遠端套用後驗證）**：
  真實 JWT（本機以 session 變數模擬 auth.uid()／auth.jwt()）、真實 Storage
  （本機只有空殼表；上傳、簽名 URL、MIME／大小限制未覆蓋）、Realtime、
  PostgREST／Data API 行為（本機直接以 SQL 連線驗證 RLS）。
  另：本機 migrations 以 service_role 執行，遠端以 postgres 套用；
  SECURITY DEFINER 函數的擁有者遠端為 postgres（超級使用者，BYPASSRLS 等效），
  行為與本機 service_role 擁有者一致；anonymize_user 的 OWNER TO service_role 不受影響。
- **未執行測試不得標記 PASS**：本文件所有 PASS 皆有對應測試執行紀錄，
  見 `dbtest/round6-final.log`；無 PATCHED／TEST BLOCKED 的修復項。

## 7. 檔案變更清單

- 修改（migration，就地修正，未新增檔案）：
  - `supabase/migrations/20261202000001_init_profiles_preferences.sql`
    → blob `e283b99e70bac30b83f5dbe052b2c2bdcd0b5055`（F-05）
  - `supabase/migrations/20261202000003_posts_conversations.sql`
    → blob `5936db8c6a845918cd782cbb2e5cbbdc6b8af5e1`（F-01 核實無新增改動；F-02／F-03／F-04／F-05／F-08a）
  - `supabase/migrations/20261202000004_claims_reviews_reports.sql`
    → blob `8dd91484336d2f979068bd2be46f893a1162b95f`（F-06）
  - `supabase/migrations/20261202000005_notifications_audit.sql`
    → blob `1f06d50ac36dd992e0c75ffe955fdde7d3ee3ee3`（F-05）
  - `supabase/migrations/20261202000007_api_grants.sql`
    → blob `915616a3c1755ea9a37cc9aee79151efc022a31f`（F-07／F-08a）
  - `supabase/migrations/20261202000008_account_deletion.sql`
    → blob `0ab1b7e2e7c825f0b5310603fd139428503aa158`（F-08b）
  - 未變動：0002（`096c7afd66a4839fbaf9e6228b655514cc33d008`）、
    0006（`7953a7083478841fbdb886e8af9db8c1715f9c1f`）。
  - 所有新增及修改程式碼皆附繁體中文註解。
- 修改（測試 harness）：
  - `dbtest/02b-fixtures.sql`（F-02 夾具同步：先發布 P1–P5、C1–C5 改為 B→A）
  - `dbtest/03-rls-tests.sql`（C6 改為 B→A／P4、R-47 身分對調）
  - `dbtest/07-s2-tests.sql`（R-62／R-63 改用已發布帖 P4；R-64／R-65 改為申請人 C；
    R-65 擴充為 F-01 完整版）
  - `dbtest/rebuild-pg17.sh`（加入 08 執行與第 6 輪統計分拆）
- 新增（測試）：
  - `dbtest/08-round6-tests.sql`（R-71～R-85、G-10～G-14，共 20 項）
  - `dbtest/round6-final.log`（完整重建＋基線輸出全文）
  - `dbtest/round6-results.md`（本文件）

---

# CHASING V0.2 第 6 輪第二輪修復結果（V02-SEC-06，F-21～F-24、N-01、N-02）

> 執行者：第一層修復工作者（第二輪）。分支 v0.2-accounts-sync（main 未動）。
> 範圍：只修獨立安全審查（第二層）發現的第一輪修復問題 1 項 P1（F-21）、
> 3 項 P2（F-22～F-24），外加審查員建議順手做的 2 項（N-01、N-02）。
> 不修項目 N-03／N-04 已定案（見下方 §5），只記錄。
> 環境：本機隔離 PostgreSQL 17.12，叢集 /var/lib/postgresql/testdata，port 5433，
> 資料庫 chasing_test。測試 harness 與第一輪相同（dbtest／00-setup.sql stub
> auth／storage；無真實 JWT／Storage／Realtime／PostgREST——結果須標明此差異，
> 見第一輪 §6）。
> 證據：完整重建＋基線輸出全文見 `dbtest/round6b-final.log`；
> 修復前基線重跑（107／107）見 `dbtest/round6b-baseline.log`；
> 中途一輪（含 G-16 誤判 FAIL）見 `/tmp/round6b-run1.log`。
> 本節只續寫、不覆蓋上方第一輪結果；上方 §2 F-08a 與 §5 N-01／N-02 已加
> 「更正／已修復」註記指向本節。

## 1. 執行摘要（第二輪）

| 套件 | 項目 | 結果 |
| --- | --- | --- |
| RLS 03＋03c（R-01～R-55） | 54 | 54 PASS／0 FAIL |
| 授權 05（G-01～G-09） | 9 | 9 PASS／0 FAIL |
| S0 06（S0-00～S0-08） | 9 | 9 PASS／0 FAIL |
| S2 07（R-56～R-70，含 R-65 擴充版） | 15 | 15 PASS／0 FAIL |
| 第 6 輪 08（R-71～R-85） | 15 | 15 PASS／0 FAIL |
| 第 6 輪 08（G-10～G-14） | 5 | 5 PASS／0 FAIL |
| 第 6 輪第二輪 09（R-86～R-90） | 5 | 5 PASS／0 FAIL |
| 第 6 輪第二輪 09（G-15～G-16） | 2 | 2 PASS／0 FAIL |
| 並行上限 04（C3） | 1 | 通過（10 條，第二會話被拒） |
| **合計** | **114＋並行** | **114／114 PASS** |

- F-21～F-24、N-01、N-02 全部就地修正於既有 migration 檔，**未新增 migration**。
- 未修改 TEST_PLAN.md、DECISIONS.md、AGENTS.md、HANDOFF.md、TODO_LIST.md、
  CHANGELOG.md、A02-EDGE-FUNCTION.md、STAGE-B-PREP.md、TEST-ENV-README.md。
- 未推送 GitHub、未碰 main、未做遠端連線、未使用任何資料庫密碼。
- 修復前探針（本輪親手重現，見 §2 各項）：F-21 兩步繞過、F-22 標題原文存入、
  F-23 bio 原文可被匿名讀到、N-01 五處 created_at 可改、F-24 標已讀 42501、
  F-25（新發現）INSERT 時自帶 created_at 可偽造——皆證實屬實。

## 2. 各項修復（第二輪）

### F-21（P1，必修）：F-04「改後重審」兩步繞過——已修復，已驗證 PASS

- 缺陷重現（修復前親手驗證）：作者對已發布帖先
  `UPDATE posts SET body='全新未審核內容', deleted_at=now()`（成功，status 仍
  published——因 guard_post_status 的 F-04 轉 pending 條件含
  `and new.deleted_at is null`，下架中改內容不轉 pending），再
  `UPDATE posts SET deleted_at=null`（成功，status 仍 published，body 已是
  未審核新內容，匿名可見）。
- 修復內容：0003 就地修改——刪除 F-04 條件中的 `and new.deleted_at is null`；
  已發布帖內容欄位任一改動即轉 pending，無論是否同時下架；純下架
  （無內容改動）仍不轉 pending（R-78 行為不變）。
  可選防禦縱深已一併做：已發布帖由已軟刪恢復為未刪除時亦轉 pending
  （0003 尚未套用遠端，現無遺留資料；附註解說明理由）。
  0003 新 blob SHA：`052fb925f2805447cf9f748f0bcb52746ee25471`。
- 測試：
  - R-86：改內容＋設 deleted_at → pending；再取消 deleted_at → 仍 pending；
    匿名查該帖為 0；純下架 → 仍 published（R-78 行為不變）；恢復顯示
    （無內容改動）→ pending（縱深防禦）；單步改內容 → pending
    （原 R-77 行為不變）。**PASS**
  - R-90：service_role 下架／恢復已發布帖不受守衛干預（狀態可恢復為
    published），管理流程不受影響。**PASS**
  - 既有 R-77／R-78／R-12／R-14／R-60／R-61 重跑全過。**PASS**
- 證據：`dbtest/round6b-final.log`（R-86、R-90）。

### F-22（P2）：寫入遮罩未覆蓋 posts.title——已修復，已驗證 PASS

- 缺陷重現（修復前親手驗證）：新增帖子 title 含手機號、body 乾淨 →
  標題原文存入，公開可讀。
- 修復內容：0008 就地修改——mask_contact_on_write 的 posts 分支加 title
  遮罩（`redact_pii`，NULL 判斷與其他欄位一致）；檔頭註解的遮罩欄位清單
  同步補上 title。
  0008 新 blob SHA：`df86aeb67f2df66c24a271cf20f0ef94d823df32`。
- 測試：
  - R-87：title 含手機（INSERT）與 body 含郵箱皆遮罩；UPDATE title 改為含
    台灣手機亦遮罩；正常標題／內文原樣存入。**PASS**
  - 既有 R-82／R-83 重跑全過。**PASS**
- 證據：`dbtest/round6b-final.log`（R-87）。

### F-23（P2）：寫入遮罩未覆蓋 profiles.bio／nickname——已修復，已驗證 PASS

- 缺陷重現（修復前親手驗證）：bio 含手機號 → 匿名查詢 profiles 讀到原文
  （profiles select 政策為 using (true)）。
- 修復內容：0008 就地修改——比照 F-08b 為 profiles 加寫入遮罩觸發器
  （mask_contact_on_write 新增 profiles 分支，bio／nickname 以 redact_pii
  遮罩；新增 trg_profiles_mask_contact，before insert or update）。
  依據註明：此為**協調員依已批准決策所做的實施決定**——已批准的 F-08
  「公開 posts、reviews 等欄位須有伺服器端防洩漏措施」中的「等欄位」涵蓋
  其他公開自由文字欄位；**供用戶最終確認**。函數內註解與本節皆已載明此依據。
  0008 新 blob SHA：`df86aeb67f2df66c24a271cf20f0ef94d823df32`（與 F-22 同檔）。
- 測試：
  - R-88：UPDATE bio（含手機＋郵箱）與 nickname（含手機）皆遮罩；正常
    bio／nickname 原樣存入；匿名只能讀到遮罩後的值；INSERT 路徑
    （service_role 直接 INSERT profiles）亦遮罩，測試帳號 E 已清理。**PASS**
  - 既有 R-56／R-57（改 bio 放行）、R-80（改 bio 對照組）、S0-03（暱稱顯示）
    重跑全過；S0 夾具暱稱「D測試暱稱」不含聯絡方式樣式，遮罩為無操作。**PASS**
- 證據：`dbtest/round6b-final.log`（R-88）。

### F-24（P2，文字更正＋記錄已知限制，不改程式碼）——已更正，已驗證 PASS

- 問題：第一輪報告 §2 F-08a「寫入（INSERT／UPDATE 標已讀）仍保留」的說法
  不成立——只對「不帶 RETURNING 的 INSERT」成立；PostgREST
  return=representation 的 INSERT 亦會 42501，只有 return=minimal 可寫入。
  原因：PostgreSQL 對啟用 RLS 的表執行 UPDATE 須具備 SELECT 權限；
  0007 已收回 authenticated 對 messages 的 SELECT，故直接 API 的標已讀
  同被 42501 拒絕（修復前探針親手驗證：authenticated
  `UPDATE messages SET read_at = now()` 報 `permission denied for table messages`；
  不帶 RETURNING 的 INSERT 仍成功）。
- 處置：已更正上方 §2 F-08a 相關文字（見該節「更正（第 6 輪第二輪，F-24）」註記）；
  記錄為 **V0.2 已知限制（直接 API 的標已讀已封閉，V0.3 由 Edge Function 負責）**；
  不建議為此恢復 SELECT；**未改任何程式碼**。
- 測試：
  - G-16：以 authenticated 角色驗證標已讀 → 預期 42501，目標訊息 read_at
    仍為 NULL、未被改寫；並記錄為已知限制。**PASS**
  - 對照：有 SELECT 權限的 tester 角色標已讀仍成功（07 的 R-70 重跑通過），
    證明限制只來自權限層、非 RLS／守衛；不帶 RETURNING 的 INSERT 仍可寫入
    （G-13 重跑通過）。**PASS**
- 證據：`dbtest/round6b-final.log`（G-16）。

### N-01（P2，順手修）：集合表＋偏好表 created_at 無守衛——已修復，已驗證 PASS

- 缺陷重現（修復前親手驗證）：使用者可改自己 user_follows／user_preferences
  的 created_at 為 2020-01-01（UPDATE 成功、值已改寫）。
- 修復內容：比照 F-05 加 created_at 改動即拒絕的守衛——
  - 0001 新增共用守衛函數 protect_created_at()（非 service_role 改動
    created_at 即明確拒絕，錯誤訊息與 F-05 一致、不含結構資訊）＋
    user_preferences 掛 trg_user_preferences_protect_created_at；
    0001 新 blob SHA：`f56d4f6d28cde246cda73fb16832cd64ceef15d7`。
  - 0002 四張集合表（user_follows／user_favorites／user_events／
    user_fanclubs）掛同一共用函數的觸發器
    （trg_user_*_protect_created_at）；正常關注／收藏／行程寫入不受影響；
    service_role 不受限；
    0002 新 blob SHA：`41bdc785a3a2074a8fa85dcef1eae050f7e7cdd5`。
- 測試：
  - R-89：改本人五處（follows／favorites／user_events／fanclubs／
    preferences）created_at 皆被明確拒絕、值維持不變、錯誤訊息無結構資訊；
    正常寫入不受影響（新增關注／收藏、改行程標題、改偏好主題皆成功）；
    service_role 改 created_at 不受限（已還原）。**PASS**
  - 既有 R-79／R-80（F-05 四處）重跑全過。**PASS**
- 證據：`dbtest/round6b-final.log`（R-89）。

### N-02（順手做）：收回 anon 對 messages 的 SELECT——已修復，已驗證 PASS

- 背景：審查員證實 anon 目前查 messages 得 0 列（RLS 擋下，無洩漏），收回零
  功能影響（V0.2 無前端讀訊息），屬縱深防禦（防日後政策誤改開口）。
- 修復內容：0007 就地修改——在收回 authenticated 的 SELECT 之後，加
  `revoke select on public.messages from anon;`，並更新註解說明理由與影響。
  0007 新 blob SHA：`9d1923f6e3777204ccb49341ade8a4232fbffd94`。
- 測試：
  - G-15：anon 查 messages → 42501；authenticated 直接查 → 42501（不變）；
    accepted 對話發訊息仍正常（G-13 重跑通過）。**PASS**
  - 既有 G-12／G-14／R-25（非參與者讀訊息為空）重跑全過；基線無 anon 讀
    messages 的測試受影響（03／05 皆無此案例）。**PASS**
- 證據：`dbtest/round6b-final.log`（G-15）。

## 3. 完整基線重跑結果（第二輪）

- 執行：`bash dbtest/rebuild-pg17.sh`（重建＋全部套件），輸出全文見
  `dbtest/round6b-final.log`。
- RLS 54／授權 9／S0 9／S2 15／第 6 輪 R 15／第 6 輪 G 5／
  第二輪 R 5／第二輪 G 2，共 **114／114 PASS**；
  並行 C3 通過（測試前 9 條，會話1 exit=0、會話2 exit=1，測試後 10 條）。
- 修復前基線重跑：`bash dbtest/rebuild-pg17.sh`（改檔前）107／107 PASS，
  見 `dbtest/round6b-baseline.log`。
- 中途記錄：第一次含 09 的完整重建（`/tmp/round6b-run1.log`）為 113／114，
  唯一失敗 G-16 是測試檔本身的疏漏——補充驗證段以 tester 連線讀 messages
  時未設 app.current_user，RLS 把訊息全部藏起、count 恆為 0 而誤判
  「目標訊息不存在」；已補 `set_config('app.current_user', 'A', ...)` 並重跑全過；
  產品程式碼未因此改動。
- 物件計數（第二輪修復後重計，PostgreSQL 17.12，chasing_test）：
  表 14（產品；另 3 張測試 harness 表 test_results／test_r84_sr／test_s0_result）、
  政策 32（28 public＋4 storage）、觸發器 26（25 public＋1 auth；原 20，
  ＋trg_profiles_mask_contact、trg_user_preferences_protect_created_at、
  trg_user_follows／user_favorites／user_events／user_fanclubs_protect_created_at）、
  函數 14（原 13，＋protect_created_at）、索引 18（顯式建立者，不含主鍵／唯一自動索引）、
  外鍵 25（全 restrict）；SECURITY DEFINER 函數仍恰為核准的 4 個
  （handle_new_user／anonymize_user／guard_message_limit／mask_contact_on_write，
  R-85 覆蓋）。

## 4. TEST_PLAN.md 併入清單（第二輪增補，供協調員併入；本輪未直接改 TEST_PLAN.md）

以下逐條列出 T-REV-03／07／08／11 狀態更新的確切文字。「狀態」與「測試結果」欄依此改寫；
未列出的欄位不動。F-22／F-23／N-01／N-02 在既有 T-REV 項下增補，不另立編號；
新發現 F-25 建議協調員編入 T-REV-08 或新立 T-REV-21（見下方）。

- **T-REV-03**：狀態維持「PASS」，測試結果欄補一句：「第 6 輪第二輪修復後重計
  （PostgreSQL 17.12，chasing_test）：表 14（產品；另 3 張測試 harness 表）、
  政策 32（28 public＋4 storage）、觸發器 26（25 public＋1 auth；原 20，
  ＋trg_profiles_mask_contact、trg_user_preferences_protect_created_at、
  trg_user_follows／user_favorites／user_events／user_fanclubs_protect_created_at）、
  函數 14（原 13，＋protect_created_at）、索引 18、外鍵 25——其餘與 ROLLBACK.md
  第 0 節一致。」
- **T-REV-07（F-04＋F-21）**：狀態維持「**已修復，已驗證（按已批准決策）**」，
  測試結果欄補一段：「第二輪 F-21（P1）：第一輪的 F-04 條件含
  `and new.deleted_at is null`，作者可用兩次 UPDATE 繞過重審（先改內容＋下架、
  再取消下架，未審核內容即以 published 公開；審查員親手重現、修復者修復前
  探針證實）。已刪除該條件（0003 新 blob
  `052fb925f2805447cf9f748f0bcb52746ee25471`），已發布帖內容改動即轉 pending、
  無論是否同時下架；另加縱深防禦：已發布帖由已軟刪恢復顯示時亦轉 pending。
  回歸 R-86（改內容＋下架→pending、取消下架→仍 pending、匿名不可見、
  純下架→仍 published、恢復顯示→pending、單步改內容→pending）、R-90
  （service_role 下架／恢復不受限）PASS。證據：dbtest/round6b-final.log。」
- **T-REV-08（F-05＋N-01）**：狀態維持「**已修復，已驗證**」，測試結果欄補一段：
  「第二輪 N-01（P2）：0002 四張集合表（user_follows／user_favorites／
  user_events／user_fanclubs）與 0001 user_preferences 的 created_at 先前
  無守衛、同 F-05 類別可偽造；已比照 F-05 掛共用 protect_created_at
  （改動即明確拒絕；0001 新 blob
  `f56d4f6d28cde246cda73fb16832cd64ceef15d7`、0002 新 blob
  `41bdc785a3a2074a8fa85dcef1eae050f7e7cdd5`）。回歸 R-89（五處改寫皆被拒、
  值不變、訊息無結構資訊；正常寫入不受影響；service_role 不受限）PASS。
  證據：dbtest/round6b-final.log。新發現 F-25（INSERT 時自帶 created_at
  可偽造）見 round6-results.md 第二輪 §5，待協調員定案。」
- **T-REV-11（F-08＋F-22／F-23／F-24／N-02）**：狀態維持
  「**已修復，已驗證（V0.2 範圍）**」，測試結果欄補三段：
  「第二輪 F-22（P2）：寫入遮罩未覆蓋 posts.title，標題含手機號會原文存入；
  mask_contact_on_write 的 posts 分支已補 title 遮罩（0008 新 blob
  `df86aeb67f2df66c24a271cf20f0ef94d823df32`）；回歸 R-87（INSERT 與 UPDATE
  路徑皆遮罩、正常標題原樣存入）PASS。」
  「第二輪 F-23（P2）：寫入遮罩未覆蓋 profiles.bio／nickname，bio 含手機號
  可被匿名讀到原文（profiles select 政策為 using (true)）；已比照 F-08b
  加寫入遮罩觸發器 trg_profiles_mask_contact（0008 新 blob 同上）。依據：
  協調員依已批准的 F-08「公開 posts、reviews 等欄位須有伺服器端防洩漏措施」
  中的「等欄位」所做的實施決定，供用戶最終確認。回歸 R-88（UPDATE 與
  INSERT 路徑皆遮罩、匿名只讀到遮罩後的值、正常 bio／nickname 原樣存入）PASS。」
  「第二輪 F-24（P2，文字更正＋已知限制）：第一輪報告『寫入（INSERT／UPDATE
  標已讀）仍保留』的說法不成立——只對『不帶 RETURNING 的 INSERT』成立；
  UPDATE 標已讀因 PostgreSQL 要求 SELECT 權限而被 42501 拒絕（G-16 實測），
  PostgREST return=representation 的 INSERT 亦同，只有 return=minimal 可寫入。
  已更正 round6-results.md §2 F-08a 文字；記錄為 V0.2 已知限制（直接 API 的
  標已讀已封閉，V0.3 由 Edge Function 負責）；不建議為此恢復 SELECT；未改程式碼。
  回歸 G-16（authenticated 標已讀預期 42501、目標訊息 read_at 仍為 NULL）PASS。」
  「第二輪 N-02（縱深防禦）：anon 對 messages 的 SELECT 已一併收回（0007 新 blob
  `9d1923f6e3777204ccb49341ade8a4232fbffd94`）；anon 查 messages 恆為 0 列
  （RLS 擋下，無洩漏），收回零功能影響，防日後政策誤改開口。回歸 G-15
  （anon 查 messages → 42501；authenticated 直接查 → 42501 不變；
  accepted 發送仍正常由 G-13 重跑覆蓋）PASS。證據：dbtest/round6b-final.log。」

## 5. 不修項目（已定案）與新發現（記錄，不擴大修復範圍；獨立審查接手）

- **N-03（已定案，不修）**：審查員確認修復者做法正確（service_role 在 F-06
  UPDATE 全面放行是唯一解）——非缺陷，不動。
- **N-04（已定案，不修）**：作者自設 rejected 屬撤回語義——記錄為已知行為，不修。
- **F-25（P2，新發現，記錄待定案，本輪未修）**：INSERT 時自帶 created_at 可偽造——
  F-05／N-01 的批准修復範圍只覆蓋 UPDATE 的改動；INSERT 路徑未設防。
  證據（修復前探針親手驗證，本機 PostgreSQL 17.12，chasing_test）：
  使用者 A `insert into user_follows (user_id, star_id, created_at) values
  (A, 'PROBE-STAR', '2020-01-01')` 成功、存入值即為 2020-01-01；
  `insert into posts (id, author_id, kind, title, created_at) values
  (..., A, 'free', 'F25 探針帖', '2020-01-01')` 同樣成功。
  影響：同 F-05 的頂帖／偽造加入時間向量，但須在 INSERT 當下指定，事後無法再改；
  適用所有含 created_at 且使用者可 INSERT 的表（posts、conversations、集合表等；
  profiles／notifications 由伺服器端建立，不受影響）。
  建議定案方向（供協調員／審查員決定，本輪不擅自修）：INSERT 分支以
  `new.created_at := now()` 強制覆寫，或明確拒絕自帶 created_at 的 INSERT；
  覆寫與拒絕的取捨須先定案（覆寫較寬鬆、拒絕較嚴格但可能擋下合法匯入）。
  **（第三輪已定案並修復：審查員評為 P1，採覆寫修法——0001 新增共用函數 force_created_at_now，九張表各掛 BEFORE INSERT 觸發器；回歸 R-91～R-102 PASS，完整基線 126／126 PASS，獨立審查驗證結案。見 round6c-results.md §2、TEST_PLAN.md T-REV-08。）**
- **備註（測試證據力變化，非缺陷）**：F-23 實施後，S0-02 的匿名化遮罩斷言
  與第一輪 §5 備註所述一致（profiles 遮罩由寫入時遮罩滿足）；anonymize 本身的
  遮罩能力仍由 M-D1／REP-D1 的斷言覆蓋證明。S0-02 仍 PASS。

## 6. NOT RUN／BLOCKED 項與 stub 差異（第二輪沿用第一輪 §6）

- **瀏覽器測試 T-A06-01／02／04：NOT RUN**——理由同第一輪 §6；本輪不改前端
  index.html；修復為 migration 層，以資料庫測試驗證為準。
- **V-01 真實 storage.buckets 政策核查：NOT RUN**——理由同第一輪 §6。
- **Stub 差異**：同第一輪 §6（真實 JWT／Storage／Realtime／PostgREST 未覆蓋，
  留待遠端套用後驗證）。
- **未執行測試不得標記 PASS**：本節所有 PASS 皆有對應測試執行紀錄，
  見 `dbtest/round6b-final.log`；無 PATCHED／TEST BLOCKED 的修復項。

## 7. 檔案變更清單（第二輪）

- 修改（migration，就地修正，未新增檔案）：
  - `supabase/migrations/20261202000001_init_profiles_preferences.sql`
    → blob `f56d4f6d28cde246cda73fb16832cd64ceef15d7`（N-01：新增共用
    protect_created_at＋user_preferences 觸發器）
  - `supabase/migrations/20261202000002_user_collections.sql`
    → blob `41bdc785a3a2074a8fa85dcef1eae050f7e7cdd5`（N-01：四張集合表掛守衛）
  - `supabase/migrations/20261202000003_posts_conversations.sql`
    → blob `052fb925f2805447cf9f748f0bcb52746ee25471`（F-21）
  - `supabase/migrations/20261202000007_api_grants.sql`
    → blob `9d1923f6e3777204ccb49341ade8a4232fbffd94`（N-02；F-24 註解更正）
  - `supabase/migrations/20261202000008_account_deletion.sql`
    → blob `df86aeb67f2df66c24a271cf20f0ef94d823df32`（F-22／F-23）
  - 未變動：0004（`8dd91484336d2f979068bd2be46f893a1162b95f`）、
    0005（`1f06d50ac36dd992e0c75ffe955fdde7d3ee3ee3`）、
    0006（`7953a7083478841fbdb886e8af9db8c1715f9c1f`）。
  - 所有新增及修改程式碼皆附繁體中文註解。
- 修改（測試 harness）：
  - `dbtest/rebuild-pg17.sh`（加入 09 執行；統計區間收緊為 R-71～R-85／G-10～G-14，
    新增第二輪 R-86～R-90／G-15～G-16 統計）
  - `dbtest/round6-results.md`（上方 §2 F-08a 與 §5 N-01／N-02 加更正／已修復註記；
    本節為續寫新節）
- 新增（測試）：
  - `dbtest/09-round6b-tests.sql`（R-86～R-90、G-15～G-16，共 7 項）
  - `dbtest/round6b-final.log`（完整重建＋基線輸出全文）
  - `dbtest/round6b-baseline.log`（修復前基線重跑 107／107）

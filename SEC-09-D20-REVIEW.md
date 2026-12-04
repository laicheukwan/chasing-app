# SEC-09 恢復交付＋D20 安全核查報告

> 分支 `v0.2-accounts-sync`｜報告日期 2026-12-04｜基準 HEAD `bc5a58b6` → 交付後 HEAD `14cfc0fb`
> 性質：恢復交付（兩批原樣推送）＋ D20 聯合安全唯讀核查。本輪未修碼、未套用 migration、未部署、未合併 main。
> 完整報告同時以獨立提交推送至同一分支（`SEC-09-D20-REVIEW.md`），與兩批原有 manifest 及內容無重疊。

## 0. 結論摘要

- **兩批推送全部交付並核對通過**：第一批 182 檔 commit `84dc8a11`、第二批 8 檔 commit `14cfc0fb`；50/50 blob SHA 分支＝本地一致；0001–0013 凍結 13/13 未動；0014 SHA `8d4ca54d…`（1417 行）。
- **DECISIONS.md 整合正確**：D19–D21 已保留，本地 SEC-09 登記一字未刪，雙向 diff 驗證乾淨。另發現任務字面描述的出入：遠端 D19–D21 一節實際為 L396–401（L401 還有一行 D11 繼續凍結的收尾行），已全數插入。
- **D20 核查：未發現須立即修正的安全缺陷（程式缺陷 0 項），但確認 1 項缺陷 G-4（中低風險）與 6 項 P3 疑慮／草稿缺陷**，皆已列入待決策，不得在部署前默認通過。
- **部署前最大阻斷仍是遠端實證**：SR-API-01～04、CORS R-01～R-06、遠端套用、回填等 23 項皆 NOT RUN；D-7／M-02、HQ-PM-D11、K=2 等 18＋4 項參數皆未批准。
- **D11 凍結，Supabase 部署未批准。** 正式遠端套用、Edge Function 部署、Stage C、V0.3、付費服務均未批准。

## 1. 基準及推送前核對（全部 VERIFIED）

| 檢查項 | 結果 |
|---|---|
| 分支 HEAD（推送前 `git ls-remote`） | `bc5a58b6f8de91f05ae89e38b72c9c816e689643`，與任務給的新基準一致 |
| 0a3b82c9 → bc5a58b6 差異 | 僅 1 個提交、只改 DECISIONS.md，提交訊息 `docs: synchronize approved HQ PM decisions D19-D21` |
| main | `fc473354`，僅 chasing-bot 例行採集，無人工衝突 |
| D19–D21 定義（遠端 DECISIONS.md L396–400） | 與任務一致：D19 恢復兩批推送、D20 聯合安全唯讀核查、D21 InstaBox 暫停新開發保留 RES-008 |
| 原 manifest | `push-manifest-sec09-batch1` 182 檔、`push-manifest-sec09-batch2` 8 檔，皆存在 |
| 0001–0013 凍結 SHA | 13/13 分支＝本地一致 |
| 0014 預期 blob | `8d4ca54d6e730d961137961201c120e84f502ead`，1417 行，與本地一致 |
| 快照 | `push-src-sec09/` 190 檔 |

## 2. 兩批推送交付（VERIFIED）

### 2.1 第一批（182 檔）

- Commit：`84dc8a110ea1680ae4ae885c2666fa095c645bf9`；父提交 `bc5a58b6`；作者黎卓赟；2026-12-04 14:31:30 +0800
- Message 原樣：`V02-SEC-09 第一批：migration 0014＋測試＋sec09 設計／證據（完整回歸 412、mock 52/52、獨立審查 PASS）`
- Diff：182 檔（176 新增、6 修改），+99093／−94；修改的 6 檔為 `dbtest/02b-fixtures.sql`、`02c-pair-context.sql`、`08-round6-tests.sql`、`15-b05-tests.sql`、`16-b07-tests.sql`、`rebuild-b07.sh`
- **Blob SHA 核對：182/182 一致**（遠端 `ls-tree` vs 本地 `git hash-object`）；diff 檔案集合與 manifest 完全相同；manifest 不含任何共享文件
- 兩次推送授權均一次通過，無超時、無重試、無異常

### 2.2 DECISIONS.md 整合（第二批推送前完成，VERIFIED）

- 問題：本地 `push-src-sec09/DECISIONS.md`（531 行）含 SEC-09 實作登記，但缺少遠端已有的 HQ-PM-D19–D21 一節；原樣推送會把 D19–D21 寫掉。
- 處置：將遠端 D19–D21 一節完整插入本地副本對應位置（本地 L393「前置關卡」段落之後、`### HQ-PM-D05～D10 實作狀態` 一節之前）；整合後 539 行，本地全部 SEC-09 登記內容一字未動。
- 驗證 (b) 整合後 vs 整合前本地副本：唯一一個 hunk `394a395,402`，僅新增 8 行，零刪除。
- 驗證 (a) 整合後 vs 遠端 `bc5a58b6`：僅兩個 hunk——`302c302`（L302 的 SEC-09 更新）與 `401a402,539`（138 行 SEC-09 新增區塊）；全 diff 中唯一的 `<` 行就是 L302 的舊版，其餘全為新增。
- **與任務字面描述的出入（已正確處理）**：任務稱 D19–D21 一節為遠端 L396–400，但遠端實際文件 L401 還有一行 `- D11 繼續凍結；D12 不變。禁止合併 main、部署、遠端 migration、正式採集變更、付費及擴大範圍。Supabase 部署未批准。`，是該節的收尾行。已將 L396–401 全數插入；若只插到 L400，驗證 (a) 會多出一行遠端有、整合後無的刪除。
- 遠端新 HEAD 上的 DECISIONS.md 已再確認：539 行，含 D19–D21 標題及 D19／D20／D21／D11 各行。
- 證據：`dbtest/stage-b/sec09/` 外另存於 `sec09-merge-evidence/`（整合前本地備份、遠端原檔、兩份 diff）

### 2.3 CHANGELOG.md 填 SHA（VERIFIED）

- 僅改一處：SEC-09 條目（L51）`第一批推送 commit ``（待填：第一批推送完成後填入完整 SHA）` → `` `84dc8a110ea1680ae4ae885c2666fa095c645bf9` ``；佔位文字已消失，SEC-08 條目的 `4a27232d33f678473f91670c2bda4fa8b43b4523` 未動。
- 遠端新 HEAD 上的 CHANGELOG.md 已確認含第一批 SHA 且無佔位文字。

### 2.4 第二批（8 檔）

- Commit：`14cfc0fbe2b0ce45908d15a5a5605523c3ccdfb1`；父提交 `84dc8a11`；作者黎卓赟；2026-12-04 14:33:13 +0800
- Message 原樣：`V02-SEC-09 第二批：共享文件＋UI V2 介面影響清單＋契約更新`
- 檔案：DECISIONS.md、TEST_PLAN.md、TODO_LIST.md、HANDOFF.md、CHANGELOG.md、ROLLBACK.md、supabase/REMOTE_APPLY.md、V02-SEC-09-UI-CONTRACT.md
- Diff：8 檔（1 新增 `V02-SEC-09-UI-CONTRACT.md`、7 修改），+539／−69
- **Blob SHA 核對：8/8 一致**，diff 檔案集合與 manifest 完全相同
- 追加檢查：第一批 182 檔在新 HEAD 下仍 182/182 一致，第二批未波及其他檔案
- **現 HEAD：`14cfc0fbe2b0ce45908d15a5a5605523c3ccdfb1`**（協調員以 `git ls-remote` 親自核對）

## 3. D20 核查結果 A：service_role／F-14／declined 索引／canonical 合併

核查報告：`sec09/d20-a-findings.md`（226 行，唯讀，未改檔、未執行 SQL、未推送）。

### 3.1 service_role／session_user 及稽核 — 通過（程式碼層 VERIFIED；生產 API 路徑 UNVERIFIED）

- `is_service_role()` 雙條件（JWT role 或 session_user，不讀 `current_role`）正確；D-CORR-07 修正經驗證——設計文件原稱 `current_role` 不受 DEFINER 影響是錯的，初版三分支致 28 項基線 FAIL（run1 日誌旁證），SR-LOCAL-01 四值探針＋SR-LOCAL-02 真值表 PASS。
- Pattern B 8 處替換完整無遺漏（0013×3、0003×2、0004、0001、0011）；Pattern C 10 處與 Pattern A 未替換符合設計（D-PEND-11 待批）；`audit_log.actor_role`／`detail`、`conversations.created_by_role` 皆落實，SR-LOCAL-01～13 13/13 PASS。
- R02 §5.3：3a 程式碼層已解決，但真實 PostgREST 行為仍待遠端實證（SR-API-01～04 NOT RUN）；3b 部分解決——`actor_id` 仍恆為 NULL（DB 層無法修復），角色級稽核可行（Q-SR-1／Q-SR-2），但歸屬到具體管理員仍開放（須呼叫方補寫第二列，Edge Function 未建）。

### 3.2 F-14 情境限額 — 通過（VERIFIED）

- 派生（canonical 化＋standalone fallback）、凍結、雙向共用、四態計數、關閉不退額度、未成功不消耗、跨日阻擋、15 條總上限、鎖順序 20261218→20261217→20261216→20261214 與原子性，皆經程式碼＋測試驗證（B07-14f～14t、14u～14ag、PAR-06～09 全 PASS）；0013→0014 函數 diff 僅含設計載明的改動。
- `evt` 前綴混淆風險未解決（D11 未批准，僅評估）：無直接字串碰撞（`evt:` vs `evt-`），風險在人與程式層面；0014 無越權定案，MC-23 閘門 9/9 PASS。

### 3.3 declined 唯一索引（G-4）— 缺陷屬實（VERIFIED，程式碼層；中低風險）

- 機制確認：`uq_conversations_open`（0003，`status <> 'closed'`，見下註）擋下被拒未關閉者的次日重申請（同日先被 `[F14_CTX_DAILY]` 擋下）；UI 契約按 SQLSTATE 一律把任何 23505 對映為 `[F14_CTX_OPEN]`，不區分約束名——訊息與事實不符（並無未結束對話），且未引導正確出路（先關閉再申請；逃生口存在，B07-14k 驗證）。
- 測試缺口：該路徑本身無專屬測試；R-47 註解稱跨日覆蓋「另見 B07-14s」並不準確（14s 測的是另一索引 `uq_conversations_context_open`）。
- 修正方向三選一待定（按約束名分流對映／收窄索引謂詞／被拒時引導關閉）。
- **註（協調員更正）**：工人報告稱該索引在 0003 L248–251，親查實為 **L216**（`create unique index if not exists uq_conversations_open on public.conversations (post_id, initiator_id) where status <> 'closed'`）。機制結論不變，僅行號引用更正。

### 3.4 canonical 多次合併 — 通過（VERIFIED）

- D-REV-SEC09-01 修復經獨立複審探針＋標準輪驗證（14ae／14af／14ag 真斷言 PASS，MC-24 12/12）；成環檢查、幽靈列修復、視圖 `v_context_key_audit`（傳遞解析，D-CORR-09）皆驗證。
- 回歸證據引用：修復後標準輪 412 項＝408 PASS／1 FAIL（R-35，已知接受）／1 SKIP／2 NOT RUN，獨立複審重跑一致、PASS、缺陷 0。

## 4. D20 核查結果 B：幽靈稽核／未批准參數／遠端缺口／選項 A vs B

核查報告：`sec09/d20-b-findings.md`（283 行，唯讀，測試結果皆引用 run3／複審既有日誌並註明出處）。

### 4.1 並行幽靈稽核 — 通過（循序已修復）＋疑慮（P3）

- 循序修復 VERIFIED：兩處寫入皆先查存在性再寫入（0014:634-640、650-656）；MC-24 PASS，別名列 12 筆＝稽核列 12 筆、視圖異常 0 筆。
- 更正：「12／12」是筆數相等，不是 12 項測試（MC-24 是單一 test_id）。
- 並行落敗者殘留屬實：兩處寫入保留的 `ON CONFLICT DO NOTHING` 在並行下仍會觸發 BEFORE 觸發器留 1 筆幽靈列（0014 註解自承「未覆蓋」；複審 O-R2-2 同款）。發生條件窄：須不同帖子共享同一舊別名並行 relink（同帖會被 20261218 帖子鎖序列化）。**無任何測試覆蓋「兩個 relink 並行」**（PAR-08 只有單一 relink vs 建對話），實際發生 NOT RUN。
- 附加發現：MC-24 在重建腳本中跑在並行腳本之前，且 21g 只在 SKIP 時重評，同一輪內並行腳本產生的幽靈列不會被該輪 MC-24 抓到（偵測時序缺口，低）。

### 4.2 未批准參數 — 疑慮（中）

- D-PEND-01～18 親手核對程式碼後確認皆屬實、皆未批准。K=2（0014:902-913）是唯一直接改變使用者可見限額的數值，測試 B07-14u／PAR-06 測的都是建議值。
- 清單外另發現 4 項未批准建議值：別名鏈 10 跳上限（0014:489、513；10 vs 11 的邊界無專項測試）、快照精度 7 值枚舉、場館時區表 31 列種子（40 筆非 UTC+9 城市的覆蓋完整性無全量斷言）、B05-18 計數改寫 filled=3／errors=3（既有測試預期改寫）。
- 35／10／15、鎖 20261214／16、保留 90 天等皆為已批准／繼承值，已分開列出。

### 4.3 遠端測試缺口 — 23 項皆 NOT RUN（中；SR-API-01 最高優先）

- 遠端套用 0001–0014（D-7／M-02 未定）、SR-API-01～04、CORS R-01～R-06、回填×3（B01 金鑰／B05 v2／0013 已有對話列）、Vault 金鑰、A02 端到端 T-V02-03／T-S0-02、Resend 階段一真實郵件（BLOCKED）、T-F18-REMOTE-01、T-F23-FE-01、S09SNAP-18／20、A5 D-5 時區核查、A3 D-10 封口等。
- 本地無法驗證的結構性原因：雲端出口攔截 Postgres、本地 auth stub 無真實 JWT／PostgREST 路徑、須使用者操作或未建成的服務（A03）。

### 4.4 選項 A vs B — 說法屬實（VERIFIED）

- 0013 實作 A（`evt:<event_id>`／`standalone:<post_id>`，0013:132-136），草案 R07-03 首選 B（`f14-ctx:evt:<event_uuid>`…）；0014 全文 `f14-ctx` 0 命中，仍為 A。
- 兩點不相容皆成立：(1) 命名空間分離——`evt:` 與 Registry 別名 `evt-<slug>` 僅以 `:`／`-` 區分，目前「機器可分」成立（0013 內無前綴匹配程式碼），風險是流程／紀律層面；(2) 後綴永久身份——後綴仍是不穩定現行 `event_id`，0014 的別名表只緩解 relink 路徑，抓取器重發新 id 與管理員筆誤兩條拆分路徑仍在。
- 改選 B 的範圍已列出（構造處一處＋Registry 前置＋雙軌過渡＋測試全改＋完整回歸重跑）；本輪未定案。

## 5. 新發現的缺陷與疑慮總表

| 編號 | 內容 | 嚴重程度 | 狀態 |
|---|---|---|---|
| G-4 | declined 未關閉者次日重申請被 `uq_conversations_open` 擋下；23505 一律對映 `[F14_CTX_OPEN]`，訊息與事實不符且無正確出路指引；該路徑無專屬測試 | 中低 | 缺陷屬實，修正方向三選一待定 |
| O-D20-A-1（新） | 兩帖並行 relink 同一家族至不同目標時等價關係靜默丟失（只取單帖鎖），視圖與 Q-02 皆無法發現 | P3，低 | 建議 V0.3 加家族級序列化或稽核補查 |
| 並行幽靈殘留 | 並行 relink 落敗者留 1 筆幽靈列；無「兩個 relink 並行」測試覆蓋 | P3 | 接受為已知風險，或另立任務補測試＋修復 |
| MC-24 偵測時序缺口 | 並行腳本產生的幽靈列不會被同一輪 MC-24 抓到 | P3，低 | 待修復任務一併處理 |
| Q-02 草稿缺陷 | 一跳別名查找，多跳鏈（A→B→C）的等價未結束對話檢不出；與視圖傳遞解析不一致 | P3 | 草稿修正待定 |
| Q-03／Q-05 草稿缺陷 | `created_at::date` 依 session 時區，與 A5 UTC 錨定原則不一致 | P3 | 草稿修正待定 |
| Q-05 草稿缺陷 | `body` 為 NULL 時正規化值為 NULL，`GROUP BY` 視 NULL 為同組，誤報重複內容 | P3 | 草稿修正待定 |
| U-01～U-04（新） | 別名鏈 10 跳上限、快照精度 7 值枚舉、場館時區表 31 列種子、B05-18 計數改寫 | 中 | 未批准參數，須補登記並定案 |
| 附帶觀察 | relink 原因含聯絡方式／UUID 會觸發 0009 守衛致 relink 失敗；service_role 代發列計入使用者當日額度（0013 既有語義，待 PM 確認） | P3 | 待 PM 確認 |

**缺陷總計：程式缺陷 0 項須立即修正；缺陷屬實 1 項（G-4，中低）；P3 疑慮／草稿缺陷 6 項。**

## 6. 部署前必要決策（待批准事項）

- **PM 待定**：D-PEND-01（K=2）、D-PEND-02（14o 翻轉）、D-PEND-03（過渡別名表）、D-PEND-04（新錯誤前綴）、D-PEND-11（Pattern C 第二階段硬化）、D-PEND-12（`created_by_role` 欄位）、D-PEND-16（C6-5 跨系統對帳）、D-PEND-17／18；其餘 D-PEND-05～08、10、13、15；補登記 U-01～U-04；D-07-09＋HQ-PM-D11（A/B 三選一）、D-07-11（M-01～M-08）。
- **G-4**：修正方向三選一＋補回歸測試、S6 定案。
- **SR-API-01～04**：遠端實證，首次管理員代發前必須完成。
- **月度稽核**：Q-01～Q-05 執行責任（P-07）及 Q-02／Q-03／Q-05 草稿修正。
- **O-D20-A-1**：處置方向（V0.3）。
- **部署批次**：D-7／M-02（0013／0014 是否與 0001–0012 同批首次遠端套用）、A5 D-2（批准 0014 為正式 migration）未定。

## 7. 阻斷項

1. D-7／M-02 未定——遠端套用批次未定，dry-run 預期檔數未定（13 或 14）。
2. SR-API-01～04 未經真實路徑實證——首次管理員代發前必須完成。
3. G-4 缺陷屬實——修正方向未定，部署前須定案。
4. K=2 等 18＋4 項參數未批准——皆為建議值，不得視為已定案部署。
5. HQ-PM-D11 未批准——F-14 統一身份契約任務繼續暫緩。
6. 23 項遠端測試缺口皆 NOT RUN——正式部署前須逐項驗證或明確接受。

## 8. Mac 預檢清單（新基準）

- **新基準：HEAD `14cfc0fbe2b0ce45908d15a5a5605523c3ccdfb1`、migration 0001–0014**（舊基準 `0b92fa7a`／`0a3b82c9`／0001–0013 已失效）。
- 待用戶在 Mac 上執行：確認工具（CLI v3.5.0、pg_dump 17.x、12→14 個 migration 檔案）→ `supabase db dump --remote --dry-run` 探針（裁定是否需 Docker）→ `supabase link` → 備份（三檔或 pg_dump -F c 整庫）→ Q1–Q6 唯讀查詢 → `supabase db push --remote --dry-run`（預期 14 檔，D-7／M-02 未定前以 14 檔為預期；若改分批，預期改為 13＋1）。
- dry-run 是否產生 migration metadata 仍待 Mac 探針確認；正式套用仍須用戶另行批准。
- 備份完整性、SHA-256、試還原、TLS 一律 `verify-full`、密碼互動輸入不進歷史／日誌／聊天（見 REMOTE_APPLY.md／ROLLBACK.md）。

## 9. 檔案核對表與證據路徑

| 項目 | SHA／結果 |
|---|---|
| 基準 HEAD（推送前） | `bc5a58b6f8de91f05ae89e38b72c9c816e689643` |
| 第一批 commit | `84dc8a110ea1680ae4ae885c2666fa095c645bf9`（182 檔，182/182 blob 一致） |
| 第二批 commit | `14cfc0fbe2b0ce45908d15a5a5605523c3ccdfb1`（8 檔，8/8 blob 一致） |
| 現 HEAD | `14cfc0fbe2b0ce45908d15a5a5605523c3ccdfb1` |
| main | `fc473354`（僅 chasing-bot 例行採集） |
| 0001–0013 凍結 | 13/13 一致 |
| 0014 | `8d4ca54d6e730d961137961201c120e84f502ead`（1417 行） |
| 完整回歸（保留證據，未重跑） | 標準輪 412 項＝408 PASS／1 FAIL（R-35，已知接受）／1 SKIP／2 NOT RUN；`deno check` PASS；mock 52/52 |
| D20 核查報告 A | `sec09/d20-a-findings.md`（226 行） |
| D20 核查報告 B | `sec09/d20-b-findings.md`（283 行） |
| DECISIONS 整合證據 | `sec09-merge-evidence/`（整合前本地備份、遠端原檔、兩份 diff） |
| 推送 blob 清單 | `push-verify-sec09-batch1-localblobs.txt`、`push-verify-sec09-batch2-localblobs.txt` |
| 本報告 GitHub 檔 | `SEC-09-D20-REVIEW.md`（獨立提交，見 §10） |

## 10. 本報告的 GitHub 交付

- 本報告以獨立提交推送至同一分支 `v0.2-accounts-sync`，檔案 `SEC-09-D20-REVIEW.md`，明確標記為 D20 核查報告；不動兩批原有 manifest 及內容。
- 目標檔案副本：`~/workspace/goals/chasing-idol-itinerary-website/files/SEC-09-D20-安全核查報告.md`（本檔案）。

## 11. VERIFIED／UNVERIFIED／NOT RUN 總表

- **VERIFIED**：基準 HEAD、D19–D21 定義、兩批推送及 SHA、182＋8 blob 一致、0001–0013 凍結、0014 SHA、DECISIONS 整合雙向 diff、CHANGELOG 填 SHA、service_role 程式碼層、F-14 程式碼層、G-4 機制、canonical 合併、循序幽靈修復、選項 A vs B 說法、完整回歸及 Deno 既有證據。
- **UNVERIFIED**：service_role 真實 PostgREST 行為（SR-API-01～04）、`actor_id` 歸屬到具體管理員、並行 relink 落敗者實際發生、MC-24 偵測時序缺口實際發生、K=2 等 18＋4 項參數的批准狀態（皆未批准，非技術未驗證）。
- **NOT RUN**：23 項遠端測試缺口（見 §4.3）、「兩個 relink 並行」測試、G-4 專屬測試、首次管理員代發。

---
*本輪未修碼、未套用 migration、未部署、未合併 main、未新增功能。D11 凍結，Supabase 部署未批准。完成後停止，等待用戶下一步授權。*

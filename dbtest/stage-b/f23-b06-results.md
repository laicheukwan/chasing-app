# 階段 B 成果：F-23 落實＋B06（N-06）修正

> 第一層（開發）成果文件。分支 `v0.2-accounts-sync`，HEAD `06f76b39`（2026-12-02 19:05 已核對，遠端一致）；main 未動、未合併、未 force push。
> 測試環境：本機 PostgreSQL 17.12 叢集（`/var/lib/postgresql/testdata`，port 5433，socket `/tmp`）；自有隔離庫 `chasing_test_f23`（未跑 `dbtest/rebuild-pg17.sh`，未碰共用庫 `chasing_test`）。
> 本文件為第一層成果，須經第二層獨立審查複核；本層不得單獨宣布安全驗收通過。

## 1. 改了哪些檔案

| 檔案 | 改動 | `git hash-object` SHA（修後） | 修前 SHA |
| --- | --- | --- | --- |
| `supabase/migrations/20261202000001_init_profiles_preferences.sql` | B06：新增 `trg_user_preferences_force_created_at`（BEFORE INSERT，共用 `force_created_at_now`），附繁體中文註解 | `486dafb483178ced2b3e12510428c0736adcd53e` | `61228506805bcdd195c0066dda522db128f16749`（TEST_PLAN.md T-REV-08 記載） |
| `supabase/migrations/20261202000002_user_collections.sql` | B06：修正 F-25 註解——將 `user_preferences` 移出「無使用者 INSERT 路徑」清單，說明其覆寫觸發器已補在 0001 | `aaa03983d3927917d627610c468e79a89b172925` | `1e51004d7bda01cc63029f1d843d0257ed871a84`（同上） |
| `dbtest/11-f23-tests.sql`（新建） | F-23 誤判＋正向＋端到端測試 24 項、已知限制行為確認 1 項、B06 回歸測試 5 項，共 30 項 | `0893213981fb761a5f32b95322349cd9e5b9b82b` | —（新建） |
| `dbtest/stage-b/f23-b06-results.md`（本文件） | 成果文件 | — | — |
| `dbtest/stage-b/f23-b06-setup.log` | 建庫＋套用 0001–0008＋夾具的執行日誌 | — | — |
| `dbtest/stage-b/f23-b06-baseline.log` | 基線套件 03／03c／05／06／07／08／09／10 執行日誌 | — | — |
| `dbtest/stage-b/f23-b06-newtests.log` | 新測試檔 11 執行日誌 | — | — |

未改動的 migration 核對（本輪實測，與階段 A 記載一致，證明只動了上述兩檔）：
0003 `09bf58c5eeabd9c15eceb743f5a5b3fa53ef261f`、0004 `72d40761fda3e7d80a1635862ffdced1702e8f27`、0005 `1f06d50ac36dd992e0c75ffe955fdde7d3ee3ee3`、0007 `9d1923f6e3777204ccb49341ade8a4232fbffd94`、0008 `df86aeb67f2df66c24a271cf20f0ef94d823df32`。
0006 本輪實測 `7953a7083478841fbdb886e8af9db8c1715f9c1f`（未改動；先前文件未引用其 blob，故只列現值）。
共享文件（DECISIONS.md、TEST_PLAN.md、TODO_LIST.md 等）皆未直接修改；待合併文字見 §7。

## 2. F-23 落實（使用者 2026-12-02 19:04 已正式批准）

### 2.1 補充要求 1：防誤判——檢查結果：現有偵測模式已夠窄，無需收窄

檢查對象：`redact_pii`（0008，約 106–128 行）＋ `mask_contact_on_write` 的 profiles 分支＋ `trg_profiles_mask_contact`。

四條偵測模式皆要求「定長數字串＋前後非數字邊界」，不吃散落數字：

| 模式 | 條件 | 誤判分析 |
| --- | --- | --- |
| 郵箱 | 含 `@`＋`.TLD` | 藝人名稱／暱稱／粉絲用語不含 `@`；無 `@` 即不觸發 |
| 大陸手機 | 連續 11 碼、`1[3-9]` 開頭、前後非數字 | 生日（8 碼 `19960901` 或帶分隔符）長度不足；年份／計數遠不足 11 碼；更長數字串因邊界條件亦不觸發（例如 18 碼證件號內含的子串前後皆為數字，不匹配） |
| 台灣手機 | 連續 10 碼、`09` 開頭、前後非數字 | 同上；`1996-09-01` 各段皆不足 10 碼 |
| 香港手機 | 連續 8 碼、`5／6／9` 開頭（可含 `+852` 前綴）、前後非數字 | `20260901`（首位為 2）、`19960901`（首位為 1）皆不觸發 |

結論：**未發現過度遮罩，故未收窄偵測模式、未改 0008**。下列案例全部以真實測試驗證（§5），非僅紙面分析。
已接受的殘留權衡（best-effort，與 F-20 一致）：任一與手機格式完全相同的數字串無法與真手機區分——例如 8 位 `5／6／9` 開頭數字、11 位 `1[3-9]` 開頭數字、10 位 `09` 開頭數字寫入 bio／nickname 時會被遮罩；此為規則式遮罩的固有邊界，不得對外宣稱已完全消除聯絡方式。

### 2.2 補充要求 2：誤判測試案例——新建 `dbtest/11-f23-tests.sql`，30／30 PASS

| 類別 | 案例 | 結果 |
| --- | --- | --- |
| 誤判（直接呼叫 `redact_pii`，原文須一字不改） | F23-01「96」；F23-02 年份 2026／計數 10000；F23-03 生日 `1996-09-01`；F23-04 生日 `96.09.01`；F23-05 生日 `19960901`／`1996年9月1日`；F23-06 藝人名稱 IVE／安俞真／YUJIN／LEESEO／가을／리즈／元英；F23-07 多語言暱稱 안유진／Yujin96／元英小分隊；F23-08 粉絲用語 DIVE／應援／6週年；F23-09 `D+96`；F23-10 日期時間 `2026-12-02 19:04`；F23-11 預設暱稱 `No.1`；F23-12 八位日期 `20260901`；F23-13 十位數字 `1381234567`（11 碼邊界）；F23-14 九位數字 `091234567`（10 碼邊界） | 14／14 PASS |
| 正向（直接呼叫 `redact_pii`，聯絡方式須消失＋出現 `[已移除的聯絡方式]`） | F23-15 大陸手機；F23-16 台灣手機；F23-17 香港手機（`91234567`／`+852 91234567`）；F23-18 郵箱；F23-19 手機＋郵箱混合 | 5／5 PASS |
| 已知限制行為確認 | F23-LIM-01 帶空格手機 `138 1234 5678` 目前原文保留（F-20 已記載的 best-effort 範圍外） | 1／1 PASS（行為與記載一致；非缺陷斷言，未來擴充遮罩模式時須改為要求遮罩） |
| 端到端（`profiles` 寫入觸發器） | F23-20 INSERT 分支（service_role 新增列含手機 bio → 遮罩）；F23-21 UPDATE 分支 bio 含手機＋郵箱 → 遮罩；F23-22 UPDATE 分支 nickname 含郵箱 → 遮罩；F23-23 正常 bio（藝人名稱／生日／D+96）原樣存入；F23-24 匿名讀取只看到遮罩後的值 | 5／5 PASS |
| B06（見 §3） | B06-01～B06-05 | 5／5 PASS |

新案例合計 **30 項，30 PASS／0 FAIL**（`test_results` 全表共 156 項，156 PASS／0 FAIL，含基線 126 項）。

### 2.3 補充要求 3：前端遮罩提示——本輪未寫前端，待辦文字已備妥

見 §7「待合併文件文字」之 TODO_LIST.md 段落（前端須在使用者編輯 bio／nickname 時提供內容被遮罩的明確提示），供協調員併入 TODO_LIST.md／DECISIONS.md。本輪未寫任何前端程式碼。

### 2.4 補充要求 4：profiles SELECT 政策及欄位授權核查（本輪實測於 `chasing_test_f23`）

- **SELECT 政策**：`profiles 公開可讀`，`using (true)`——確認屬實（0001）。RLS 已啟用（`relrowsecurity = true`）。
- **欄位逐欄核查**（共 9 欄）：`user_id`（uuid）、`nickname`（text）、`avatar_path`（text）、`bio`（text）、`credit_score`（numeric）、`deals_count`（integer）、`is_new`（boolean）、`created_at`、`updated_at`（timestamptz）。**無 `email` 欄位**——郵箱只在 `auth.users`，不在 `profiles`。
- **email 絕不對外公開**：`auth.users` 表對 `anon`／`authenticated` **零授權**（`information_schema.role_table_grants` 查無任何列）；`auth` schema 只授 `usage`＋函數 `execute`（供 RLS 政策內呼叫 `auth.uid()`／`auth.jwt()`）。無任何 view 可繞過（public schema view 數為 0）。
- **bio／nickname 遮罩後才公開**：寫入觸發器 `trg_profiles_mask_contact` 已掛載且啟用；本輪 F23-20～F23-24 驗證 INSERT／UPDATE 兩路徑皆遮罩，且匿名（`anon` 角色實測）只能讀到遮罩後的值，原文手機號不可得。
- **其餘公開欄位**：`credit_score`／`deals_count`／`is_new` 屬公開可讀的信譽／狀態欄位，設計如此；寫入端受 S2 守衛保護（`protect_profile_server_fields`：非 service_role 改動 `credit_score`／`deals_count`／`created_at` 即明確拒絕，觸發器已掛載）。`avatar_path` 公開可讀，但其值不受驗證（見 §6 範圍外觀察 F-10，未在本輪修復）。
- **授權（0007）**：`anon` 對 profiles 僅 SELECT；`authenticated` 為 CRUD（仍受 RLS 把關；無 INSERT／DELETE 政策，故實際上使用者無法新增／刪除 profiles 列——INSERT 由註冊觸發器執行，DELETE 無路徑）。與 RLS 一致，無越權缺口。
- **SECURITY DEFINER 函數**：恰為核准的 4 個（`anonymize_user`、`guard_message_limit`、`handle_new_user`、`mask_contact_on_write`），無新增。

### 2.5 補充要求 5：DECISIONS.md 更新——未直接改檔，待合併文字見 §7

F-23 已獲使用者批准（2026-12-02）的完整文字（含批准日期及上述補充要求落實情形）已寫進 §7，供協調員併入 DECISIONS.md。

## 3. B06 — N-06 修正（P3，TEST_PLAN.md T-REV-21）

- **問題確認**：`user_preferences` 實有使用者 INSERT 政策（0001 約 152–154 行「preferences 只能新增自己的列」，`with check (auth.uid() = user_id)`），但未掛 `force_created_at` 觸發器；0002 約 125 行註解稱其「無使用者 INSERT 路徑」說法錯誤。已按使用者指示**補觸發器**（未只改註解）。
- **修復**（0001）：新增 `trg_user_preferences_force_created_at`（BEFORE INSERT，共用既有 `force_created_at_now`；非 service_role 的 INSERT 一律覆寫 `created_at` 為 `now()`，service_role 豁免；與 0002 四張集合表、0003／0004 各表同一修法）。
- **註解修正**（0002）：F-25 註解改為只列「profiles／notifications／audit_log／claim_codes 無使用者 INSERT 路徑（無 INSERT 政策）」，並加註更正說明：`user_preferences` 實有 INSERT 政策，其覆寫觸發器已補在 0001（B06／N-06）。
- **覆蓋完整性複核**：全部使用者可 INSERT 的表現皆已掛覆寫觸發器——`user_preferences`（0001，本輪補）、`user_follows`／`user_favorites`／`user_events`／`user_fanclubs`（0002）、`posts`／`conversations`／`messages`（0003）、`reviews`／`reports`（0004）；無使用者 INSERT 政策的表（`profiles`、`notifications`、`audit_log`、`claim_codes`）無需觸發器；`storage.objects` 為 Storage 代管，不屬 F-25 範圍。
- **測試**：併入 `dbtest/11-f23-tests.sql`（B06-01～B06-05），5／5 PASS——過去日期 `2020-01-01` 與未來日期 `2030-06-01` 皆被覆寫為 `now()`；service_role 豁免正確（原值存入）；觸發器物件檢查通過；正常不帶 `created_at` 的 INSERT 不受影響。
- **物件計數變化**：觸發器 35 → **36**（僅 ＋1，即本輪新增的 `trg_user_preferences_force_created_at`）；表 14、政策 32（28 public＋4 storage）、函數 15、索引 18、外鍵 25 皆與階段 A 基線一致。

## 4. 測試環境與執行方式

- 叢集：共用 PostgreSQL 17.12（`/var/lib/postgresql/testdata`，port 5433，socket `/tmp`，運行中）；自有庫 `chasing_test_f23`（owner `service_role`），未碰 `chasing_test`。
- 建庫流程（照 `rebuild-pg17.sh` §4，僅 DB 名改為自有庫）：`00-setup.sql` → migrations 0001–0008 → `00b-grants.sql` → `02a-users.sql` → `02b-fixtures.sql` → `03b-storage-admin.sql`，全數成功（日誌 `dbtest/stage-b/f23-b06-setup.log`；夾具 6 帖／5 對話／21 訊息／1 舉報）。
- 基線套件執行用 `/tmp/f23-run/` 副本（將 `chasing_test` 字串置換為 `chasing_test_f23`），原始 `dbtest/` 檔案未改動。並行測試同理（`04-concurrency.sh` 副本，`PGDATABASE=chasing_test_f23`）。

## 5. 測試結果

### 5.1 新測試（`dbtest/11-f23-tests.sql`）

**30／30 PASS，0 FAIL**（F23-01～F23-24 共 24 項、F23-LIM-01 1 項、B06-01～B06-05 共 5 項；明細見 §2.2）。

### 5.2 回歸套件（自有庫 `chasing_test_f23` 上重跑，皆為受影響套件）

| 套件 | 範圍 | 結果 |
| --- | --- | --- |
| RLS（03＋03c） | R-01～R-55（含 R-46b） | 54 PASS／0 FAIL |
| 授權（05） | G-01～G-09 | 9 PASS／0 FAIL |
| S0（06） | S0-00～S0-08 | 9 PASS／0 FAIL |
| S2（07） | R-56～R-70 | 15 PASS／0 FAIL |
| 第 6 輪（08） | R-71～R-85、G-10～G-14 | 15＋5 PASS／0 FAIL |
| 第 6 輪第二輪（09） | R-86～R-90、G-15～G-16 | 5＋2 PASS／0 FAIL |
| 第 6 輪第三輪（10） | R-91～R-102 | 12 PASS／0 FAIL |
| 並行上限（04-concurrency.sh） | C3：上限 10 條，第二會話被拒 | 通過（測試後 10 條，會話2 exit=1，`每人每會話最多 10 條訊息`） |
| **合計** | **階段 A 基線** | **126／126 PASS，無回歸** |

`test_results` 全表：156 列皆 PASS（含新測 30 項）。證據日誌：`dbtest/stage-b/f23-b06-baseline.log`、`f23-b06-newtests.log`。

### 5.3 未執行（NOT RUN）

- 瀏覽器測試 T-A06-01／02／04：本輪未改前端，依階段 A 慣例不重跑，標 NOT RUN。
- 真實 Supabase 驗證：見 §6 REMOTE TEST REQUIRED。

## 6. REMOTE TEST REQUIRED（須真實 Supabase 才能驗證，本機 stub 未覆蓋）

1. 遠端套用 0001–0008（含本輪修正後的 0001／0002）後，核對 `trg_user_preferences_force_created_at` 確實存在且啟用；以兩個獨立測試帳號驗證 user_preferences INSERT 自帶 `created_at` 被覆寫。
2. 以 publishable key（anon）經 Data API 讀取含聯絡方式的 profiles：確認只能讀到遮罩後的值；以 authenticated 身份寫入含手機／郵箱的 bio／nickname 後再以 anon 讀取，確認原文不可得。
3. 遠端核查 `auth.users` 的 email 不可經 Data API 取得（無任何公開讀取路徑）。
4. 遠端核查 0007 授權與 RLS 一致（profiles 公開讀、其餘依政策）。

## 7. 待合併文件文字（供協調員併入共享文件；本輪未直接改檔）

### 7.1 DECISIONS.md——F-23 批准標記（接在 F-08 決策的 F-23 實施補充之後）

> （使用者批准，2026-12-02：）F-23 正式獲使用者批准。profiles.bio／nickname 列入伺服器端聯絡方式遮罩範圍，寫入遮罩觸發器 `trg_profiles_mask_contact`（0008）維持不變。補充要求落實情形（階段 B，2026-12-02）：（1）防誤判——檢查 `redact_pii` 四條偵測模式（郵箱／大陸 11 碼／台灣 10 碼／香港 8 碼，皆要求定長數字串＋前後非數字邊界），普通數字、生日（`1996-09-01`、`96.09.01`、`19960901` 等格式）、藝人名稱（IVE、安俞真、YUJIN、LEESEO 等中／韓／英文）、多語言暱稱、粉絲用語（DIVE、應援）皆不觸發，模式已夠窄、無需收窄；（2）誤判測試案例——新建 `dbtest/11-f23-tests.sql`，F23-01～F23-24 共 24 項全數通過，另 F23-LIM-01 確認帶空格手機不在遮罩範圍（F-20 已記載的 best-effort 限制）；（3）前端遮罩提示——後續前端須提供內容被遮罩的明確提示，見 TODO_LIST.md 待辦；（4）profiles 核查——SELECT 政策確為 `using (true)`；9 個公開欄位不含私人資訊，`email` 不在 profiles 表內、只在 `auth.users` 且對 anon／authenticated 零授權；bio／nickname 經寫入遮罩後才公開，匿名實測只能讀到遮罩後的值；（5）本批准文字即為 DECISIONS.md 標記。證據：`dbtest/stage-b/f23-b06-results.md`。

### 7.2 TODO_LIST.md——前端遮罩提示待辦（新增）

> - [ ] 前端遮罩提示（F-23 後續，A02／前端實作時）：使用者編輯 profiles.bio／nickname 時，若內容含聯絡方式被伺服器端遮罩，前端須提供明確提示（例如在儲存後顯示「你的簡介／暱稱中疑似聯絡方式的內容已被移除」或即時標示被遮罩的部分），不得讓使用者誤以為原文已成功儲存。來源：使用者 2026-12-02 批准 F-23 時的補充要求；後端遮罩已於階段 B 驗證（`dbtest/11-f23-tests.sql` F23-20～F23-24）。本輪只留待辦，不寫前端程式碼。

### 7.3 TEST_PLAN.md——T-REV-21（N-06／B06）狀態更新

> T-REV-21（N-06）已修復，已驗證：依使用者指示採「補觸發器」修法（未只改註解）——0001 新增 `trg_user_preferences_force_created_at`（BEFORE INSERT，共用 `force_created_at_now`；0001 新 blob `486dafb483178ced2b3e12510428c0736adcd53e`）；0002 的錯誤註解同步修正（0002 新 blob `aaa03983d3927917d627610c468e79a89b172925`）。回歸 B06-01～B06-05 全數通過（過去／未來日期皆被覆寫為 `now()`、service_role 豁免正確、正常 INSERT 不受影響、觸發器物件檢查通過）；基線 126／126 重跑無回歸、並行 C3 通過。物件計數：觸發器 35→36，其餘不變（表 14、政策 32、函數 15、索引 18、外鍵 25）。證據：`dbtest/stage-b/f23-b06-results.md`、`dbtest/11-f23-tests.sql`。原「實際影響極低、不可利用」（註冊即建列、PK 撞號、無 DELETE 路徑、created_at 不參與排序）仍為縱深背景，但不再作為不修復的理由；全部使用者可 INSERT 的表現皆已掛覆寫觸發器。

## 8. 剩餘風險／阻斷項

1. **遠端尚未套用**：0001–0008（含本輪修正）仍待使用者在 Mac 上執行 link→備份→dry-run 後批准正式套用；本輪未做任何遠端操作、未索取密碼。
2. **遮罩為 best-effort**（F-20 已承認）：帶空格或橫線的手機（如 `138 1234 5678`）、微信號、QQ 號、姓名等不在 `redact_pii` 範圍；不得對外宣稱已完全消除聯絡方式。殘留權衡見 §2.1（與手機格式完全相同的數字串無法區分）。
3. **範圍外觀察，未修復**：F-10（P2，`profiles.avatar_path` 未經驗證，可設為他人頭像路徑或外部 URL）仍屬待修復，見 TEST_PLAN.md T-REV-13；本輪依任務邊界未動。
4. **平行工作線檔案**：建庫時 `supabase/migrations/` 只有 0001–0008（建庫日誌可證）；工作期間目錄新增 `0009_audit_pseudonym.sql`、`0010_account_deletion_jobs.sql`、`0012_favorite_snapshots.sql`（應為其他階段 B 工作線的檔案），本輪未讀、未改、未套用；我的測試庫不含它們。遠端套用清單整理時，協調員須注意最終 migration 清單已超出 0001–0008。
5. **本層未宣布安全驗收通過**：須待第二層獨立審查複核。

## 9. 交付清單

- 修改：`supabase/migrations/20261202000001_init_profiles_preferences.sql`、`supabase/migrations/20261202000002_user_collections.sql`
- 新建：`dbtest/11-f23-tests.sql`、`dbtest/stage-b/f23-b06-results.md`（本文件）、`dbtest/stage-b/f23-b06-setup.log`、`dbtest/stage-b/f23-b06-baseline.log`、`dbtest/stage-b/f23-b06-newtests.log`
- 未動：main、遠端 Supabase、共享文件（DECISIONS.md／TEST_PLAN.md／TODO_LIST.md／HANDOFF.md 等）、其他任務檔案（0009／0010／0012 等）、共用測試庫 `chasing_test`

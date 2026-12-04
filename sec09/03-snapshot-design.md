# SEC-09 任務 3：收藏快照時間解析、KST 假設及 A03 更新路徑 — 修復設計

> 任務編號：SEC-09 A3（任務 3）｜設計工人 A3
> 日期：2026-12-04｜分支：`v0.2-accounts-sync`，HEAD `0a3b82c9`，工程基線 `0b92fa7a`
> 性質：**唯讀分析＋修復設計**。不改任何程式碼、不跑測試寫入、不推送。
> 凍結範圍：migration 0001–0013 凍結；新修復一律進新 migration **0014（`20261202000014_…`）**。
> 決策邊界：HQ-PM-D05（Artist UUID 永久關聯鍵）、D06（獨立永久 Event UUID，具體契約須 PM 聯合審批後實作）、D07（先核實 Berriz 條款，不得自行修改正式採集）、D08（限隔離環境、限已批准任務）、D11（F-14 結構化欄位或前綴選擇**尚未批准**，涉及 F-14 統一身份契約的任務暫緩）。
> 核心原則：**保留原始時間、來源時區及 UTC；未知時間不得猜測。**

## 0. 結論先行

1. **A03 更新路徑不存在。** 倉庫／分支／Actions／Edge Function 四處皆無任何快照狀態更新程式（見 §1 證據表）。0012 檔頭與 STAGE-B-PREP.md 定案的「每小時抓取流程以 service_role 直寫」只是定案文字，從未落地。`snapshot_status` 的 `changed`／`cancelled` 目前**沒有任何寫入者**；`removed` 亦只有回填函數在一次性回填時會寫。F-17 要求防止的情形（舊快照被誤顯示為有效最新資訊）目前無任何機制攔截。
2. **回填時間解析實質失效（K1）。** 現行 147 筆人工行程中，純 `HH:MM` 為 **0 筆**；34 筆帶時間者全為自由文字（含時區標示）；Berriz 日曆產出的 `HH:MM KST`（半形空格）同樣不符回填正則。`backfill_favorite_snapshots` 對現行全部活動都會把 `snapshot_starts_at` 存為 **NULL**。快照的機器可讀時間在回填路徑上不存在，只剩 `snapshot_date_text` 原文。
3. **KST 假設是錯時風險而非空值風險（K2）。** 純 `HH:MM` 一律以 `Asia/Seoul` 換算；一旦未來任一非 UTC+9 場館活動寫入純 `HH:MM`，即存錯（台北／香港／高雄錯 1 小時，洛杉磯錯 16–17 小時），且狀態仍為 `active`——**有資料但錯，比缺資料更易誤導**。現行資料中此情形尚未發生（台北 6 筆、高雄 1 筆皆為「未公布」），但城市分布顯示風險面很廣（見 §4）。
4. **新增路徑與回填路徑語義不一致（K4）。** 新增收藏的快照內容由客戶端原樣寫入，資料庫不做時區換算、不驗證；回填路徑則由 0012 函數以 KST 規則換算。兩路徑可對同一活動產出不同語義的 `snapshot_starts_at`。前端實際寫入方式無法核實——分支版 `index.html` 內**零個** `snapshot_` 字串、**零個** Supabase 呼叫，收藏 UI 目前只是 toast 示意（見 §1）。
5. **修復分兩層，0014 只做資料庫層。** 0014：三欄保留方案（原文＋來源時區＋UTC）＋時間精確度標示＋場館時區表＋新解析器＋回填 v2＋守衛補強＋窄幅修正機制。A03（Edge Function＋定時觸發＋前端寫入統一）另立任務，不屬 0014（見 §5.6）。
6. **正式環境目前零快照列。** 0001–0013 尚未遠端套用（待使用者批准），故正式庫 `user_favorites` 尚無任何快照資料；§7 的回填相容性針對的是「首次套用＋隔離測試庫既有列」，不是已上線的正式資料。

---

## 1. A03 路徑核查結果：不存在

核查要求源自 RES-006 **F-KST-04**：批准任何快照修復前，先核查 A03 狀態更新路徑是否真實存在（遠端 Supabase 函數呼叫紀錄、Edge Function 清單、Actions 執行紀錄三者擇一核實）；若不存在，須另立任務實作，不得假設每小時抓取已涵蓋此路徑。

### 1.1 證據表（本輪親自核實）

| # | 核查點 | 結果 | 證據 |
|---|---|---|---|
| E-01 | 每小時抓取 workflow 是否寫資料庫 | **否**。`merged-2026-11-27/.github/workflows/update-events.yml` 全文無 `supabase`／`service_role`／`postgres` 字串；步驟只有 `node scripts/fetch-events.mjs` → `git add data/events.json data/state.json` → 有變化才提交 | 本輪直接讀取 workflow 檔＋grep（零命中） |
| E-02 | Edge Function 是否有 A03 相關函數 | **否**。`supabase/functions/` 僅有 `delete-account` 一個函數 | 本輪 `ls supabase/functions/` |
| E-03 | 分支前端是否有快照寫入／同步程式 | **否**。`branch/index.html` 全文零個 `snapshot_`、零個 `supabase`、零個 `user_favorites` | 本輪 grep（零命中） |
| E-04 | 分支前端「收藏」UI 實際行為 | 僅兩處文字：L1200「綁定手機後可同步收藏與提醒」（登入提示）；L1825 按鈕 `onclick="toast('已收藏并设置开票提醒')"`——**按即彈 toast，無任何寫入** | 本輪 grep `收藏`＋行號核對 |
| E-05 | A03 任務狀態 | **TODO，未開始**。TODO_LIST.md A03 列狀態 TODO；HANDOFF.md「A03、A04、A05 依序執行」；TEST_PLAN.md T-V02-05／T-V02-06 皆 BLOCKED，備註「須 A03」 | 文件核對 |
| E-06 | 回填函數呼叫者 | 0012 檔頭第 4 點明言「由同步流程（A03）以當時 events.json 的 events 陣列呼叫一次」；該呼叫者不存在，故回填**從未被任何程式呼叫過**（僅測試套件 15-b05-tests.sql 呼叫過） | 0012 原文＋E-01～E-05 |
| E-07 | 遠端核查（函數呼叫紀錄／Edge Function 清單／Actions 紀錄） | **未核實，須補**。本任務為隔離環境唯讀分析，無遠端唯讀查詢授權與途徑，無法查詢正式專案紀錄 | 見 §1.2 |

### 1.2 判定

**A03 狀態更新路徑不存在（倉庫內證據確鑿）。** 唯一未封口的是遠端紀錄核查（E-07）：理論上可能存在一個「未進倉庫、直接部署在遠端的函數」。但依 AGENTS.md「GitHub-first」規則（GitHub 為唯一權威來源，副本與分支不一致時以 GitHub 為準），一個未進倉庫的遠端函數即使存在，也屬於未受控部署，不能作為設計前提。**建議協調員在批准 0014 前補做一次遠端三項核查（Supabase Dashboard → Edge Functions 清單、Database → 函數呼叫紀錄、GitHub Actions 執行紀錄），預期結果為「皆無」，屆時即封口。**

連帶判定：

- `snapshot_status` 的 `changed`／`cancelled` **自 0012 誕生起就沒有寫入者**；`removed` 只有回填函數在一次性回填時會寫，且回填從未執行過。
- 「每小時抓取流程比對 events.json 時更新 snapshot_status」（0012 檔頭、STAGE-B-PREP.md §2.3／§2.6）是**未落地的定案文字**，不是現況描述。STAGE-B-PREP.md §4.2 同稱「A03 已實作」，與倉庫實證矛盾，應視為文件錯誤，0014／A03 任務應順手更正（不屬程式碼修改，列入 §9 待決策 D-09）。
- RES-006 resume-B 的 K-LOC-9／K-LOC-10 與本輪核查一致（獨立複核通過）。

### 1.3 若路徑不存在，應新建的最小路徑（屬 A03 階段，非 0014）

見 §5.6。此處只定性：最小路徑為 **一個 Edge Function `sync-favorite-snapshots`＋一個定時觸發**，由 service_role 執行；0014 只準備資料庫側條件（新欄位、解析器、回填 v2、守衛補強），不建 Edge Function、不設定時、不碰 Actions workflow（workflow 加 Supabase 金鑰屬新的金鑰存放決策，須另行批准）。

---

## 2. 現況：0012 收藏快照實作摘要

檔案：`supabase/migrations/20261202000012_favorite_snapshots.sql`（凍結，不得修改）。
測試：`dbtest/15-b05-tests.sql`，B05-01～B05-19 共 19／19 PASS（2026-12-02，PostgreSQL 17.12）。
決策：DECISIONS.md F-17（APPROVED，2026-12-02）；設計 STAGE-B-PREP.md §2。

### 2.1 欄位（`user_favorites` 新增 11 個 `snapshot_*` 欄）

| 欄位 | 類型 | 約束 | 用途 |
|---|---|---|---|
| `snapshot_title` | text | nullable | 活動名稱（收藏時） |
| `snapshot_star` | text | nullable | 藝人 |
| `snapshot_starts_at` | timestamptz | nullable | 活動開始時間（換算後 UTC 瞬時） |
| `snapshot_date_text` | text | nullable | 日期／時間原文（`date`＋`time` 拼接） |
| `snapshot_location` | text | nullable | 場館 |
| `snapshot_city` | text | nullable | 城市 |
| `snapshot_address` | text | nullable | 地址 |
| `snapshot_source_url` | text | nullable | 來源連結（`ticket_url`） |
| `snapshot_tags` | text[] | nullable | 標籤 |
| `snapshot_taken_at` | timestamptz | NOT NULL，default `now()` | 快照建立時間 |
| `snapshot_status` | text | NOT NULL，default `'active'`；CHECK 四值 `active`／`cancelled`／`changed`／`removed` | 快照狀態 |

索引：`idx_user_favorites_snapshot_status`（僅狀態欄）。

### 2.2 守衛與正規化

- `protect_favorite_snapshot()`（觸發器 `trg_user_favorites_protect_snapshot`）：使用者改任一快照欄即明確拒絕；service_role 可隨時改 `snapshot_status`，其餘 9 個內容欄僅舊值為 NULL 時可填（逐欄粒度，F-RV-01 修復後）；**`snapshot_taken_at` 例外：service_role 可寫**（協調員定案：NOT NULL 欄舊值永不為 NULL，「只填 NULL 欄」無從適用；回填須改寫為 `created_at`）。
- `force_favorite_snapshot_defaults()`（INSERT 觸發器）：非 service_role 新增時，`snapshot_taken_at` 強制 `now()`、`snapshot_status` 強制 `'active'`；**快照內容欄位（含 `snapshot_starts_at`）照客戶端所傳寫入，資料庫不做時區換算、不驗證**。
- `backfill_favorite_snapshots(p_events jsonb)`：SECURITY DEFINER，僅 service_role 可執行（REVOKE public／anon／authenticated＋函數內 JWT 守衛）；只處理 `snapshot_title IS NULL` 的列；找得到活動且 title 有效者填入，`snapshot_taken_at` 取該列 `created_at`；找不到活動者 `snapshot_status='removed'`、其餘欄留 NULL；單列解析失敗計入 `errors`／`error_event_ids`，不中斷整批；重跑冪等（filled 歸零）。

### 2.3 時間換算規則（0012 現行，§3 的檢討對象）

```sql
-- 0012 L285–292（回填函數內）
v_starts_at := null;
if (v_ev ->> 'date') ~ '^\d{4}-\d{2}-\d{2}$'
  and (v_ev ->> 'time') ~ '^\d{1,2}:\d{2}(:\d{2})?$' then
  v_starts_at := ((v_ev ->> 'date') || ' ' || (v_ev ->> 'time'))::timestamp
                 at time zone 'Asia/Seoul';
end if;
```

即：**只有 `date` 為 `YYYY-MM-DD` 且 `time` 為純 `HH:MM`（或 `HH:MM:SS`）時才換算，一律以 `Asia/Seoul` 為活動當地時區；其餘一律存 NULL，原文保留在 `snapshot_date_text`**。檔頭註解自承：「韓／日活動皆為 UTC+9，Asia/Seoul 換算數值一致；UTC+9 以外場館的純時間換算可能差時區，顯示時以 `snapshot_date_text` 原文為準」——此殘留已登記為 **F-RV-04**（DECISIONS.md F-17、TEST_PLAN.md）。

---

## 3. 時間解析缺陷清單

### 3.1 缺陷總表

| ID | 缺陷 | 位置 | 嚴重度 | 現行資料是否已發生 |
|---|---|---|---|---|
| D-01 | **回填正則零命中**：純 `HH:MM` 在現行 147 筆人工行程中為 0 筆；Berriz 日曆產出的 `HH:MM KST` 亦不符正則。回填對全部活動存 NULL，快照機器可讀時間實質不存在 | 0012 回填函數 L285–292 | 高 | **已發生**（§4 實證） |
| D-02 | **KST 全域假設**：純 `HH:MM` 一律當 KST（UTC+9）換算，無場館時區輸入。非 UTC+9 場館存錯且狀態仍 `active`，誤導性大於缺值 | 同上 | 高 | 未發生（現行非 UTC+9 場館活動皆為「未公布」），但未來任一筆純 `HH:MM` 即觸發 |
| D-03 | **時區資訊越明確、快照越不完整**（K3）：標 `（KST）`／`（JST）`／`（HKT）`／`（CST）` 的 34 筆時間全數因格式不符而存 NULL；反之時區資訊最弱的純 `HH:MM` 是唯一可換算格式 | 同上 | 高 | **已發生** |
| D-04 | **無來源時區欄位**：schema 沒有任何欄位記錄 `snapshot_starts_at` 是以哪個時區換算的。事後無法稽核、無法區分「KST 換算」與「台北時間誤當 KST」 | schema（0012 §1） | 高 | **已發生**（結構性） |
| D-05 | **NULL 語義混雜**：`snapshot_starts_at IS NULL` 同時代表「時間未公布」「自由文字無法解析」「全日程無時間」「日期非法」「回填未執行」五種情形，前端與同步流程無法區分 | schema＋回填函數 | 中 | **已發生** |
| D-06 | **新增路徑與回填路徑語義不一致**（K4）：INSERT 內容欄照客戶端原樣寫入，DB 不換算、不驗證；回填路徑則以 KST 換算。同一活動兩路徑可產出不同 `snapshot_starts_at`；前端實際寫入方式在分支內無從核實（E-03／E-04） | 0012 INSERT 正規化＋前端（缺失） | 高 | 未核實（UNVERIFIED；前端無快照程式） |
| D-07 | **狀態更新路徑缺失**（K5）：`changed`／`cancelled` 無寫入者；`removed` 只有一次性回填會寫。活動變更／取消後快照永久停在 `active`，正是 F-17 要求防止的情形 | A03（不存在，見 §1） | 高 | **已發生**（結構性） |
| D-08 | **跨日邊界**：`snapshot_starts_at` 為 timestamptz（UTC 瞬時）。KST 凌晨時段（如 00:30 KST）存為 UTC 前一日 15:30；任何以 UTC（或非來源時區）讀取日期的消費者會把日期讀錯一天。`snapshot_date_text` 雖保留原文，但無欄位標明「日期應以哪個時區讀」 | schema＋回填函數 | 中 | 潛在（現行回填零命中，故尚未寫入任何此類值） |
| D-09 | **`24:00` 靜默跨日**：PostgreSQL `::timestamp` 接受 `24:00`，回填將其存為次日 00:00（KST），即 UTC 當日 15:00。`snapshot_date_text` 寫 `2026-12-20 24:00`，`snapshot_starts_at` 卻是 12-21 00:00 KST——日期差一天，且無任何標示。B05-18 將此行為斷言為 PASS，屬「測試把實作現況合法化」，非設計決策 | 回填函數＋B05-18 | 中 | 未發生（現行資料無 `24:00`；但規則已寫死，未來觸發即靜默跨日） |
| D-10 | **`snapshot_taken_at` 例外削弱稽核**：service_role 可改寫已建立快照列的 `taken_at`（B05-16 斷言為設計決定）。`taken_at` 是「首次快照為準／最早者勝出」衝突規則的唯一排序證據；改寫後無法區分「回填補寫」與「事後改動」。另回填把 `taken_at` 改寫為 `created_at`（收藏當下），與 INSERT 預設 `now()` 語義不同（收藏當下 vs 寫入當下），同一欄位兩種語義 | 0012 守衛 (b) 例外＋回填函數 | 低 | 結構性（正式庫零列，尚未造成實際混淆） |
| D-11 | **回填 `removed` 重計且無歷史**：`snapshot_title IS NULL` 的 `removed` 列每次重跑回填都會被重計（B05-08 已記錄為預期行為）；且 `removed`→重上架→`active` 的狀態翻轉無稽核軌跡 | 回填函數 | 低 | 未發生（回填從未執行） |
| D-12 | **日期本身的時區語義未標明**：events.json 的 `date` 對 Berriz 條目是 KST 日期（`kstDate` 換算，isAllDay 條目 `startDate` 固定 15:00Z、真實 KST 日期＝UTC 日期＋1 天），對人工條目是場館當地日期（未標明）；回填一律把 `date` 當 KST 日期。場館當地日期與 KST 日期在午夜前後可差一天 | `fetch-events.mjs`（採集側）＋回填函數 | 中 | 潛在；採集側改動受 D07 約束，0014 不得自行改採集 |

### 3.2 各輸入形態現行處理（逐項核對）

| 輸入形態 | 例 | 現行回填結果 | 評價 |
|---|---|---|---|
| 純 `HH:MM`／`HH:MM:SS`＋合法 `YYYY-MM-DD` | `09:30`（首爾） | 以 Asia/Seoul 換算存入 | 首爾正確；非 UTC+9 場館錯（D-02） |
| 純 `HH:MM`＋非法日期 | `2026-13-45`＋`10:00` | `::timestamp` 轉型拋錯 → 單列計入 errors，不中斷整批 | 行為可接受，但靠例外控制流程；新解析器應改為先驗證後轉換（見 §5.3） |
| `HH:MM KST`（半形空格，Berriz 日曆產出） | `15:10 KST` | **NULL**（正則不符） | 錯：這是全站最有時區根據的時間之一（D-01／D-03） |
| `HH:MM（KST）`（全形括號，人工檔） | `18:00（KST）` | **NULL** | 錯（D-03） |
| `HH:MM（JST）`／`（HKT）` | `18:30（JST）`、`11:00–21:00（HKT）` | **NULL** | 錯（D-03）；其中 HKT 為區間，起訖皆不應單取一端（見 §5.3） |
| `HH:MM（CST）` | `22:59（CST）` | **NULL** | 目前存 NULL 是對的，但理由是錯的（格式不符而非語義判斷）：CST 同時可指中國標準時間（UTC+8）與美國中部標準時間（UTC-6），縮寫本身有歧義，**不得僅憑縮寫換算**（見 §5.3） |
| 多時刻自由文字 | `红毯 15:00 · 颁奖礼 17:00（当地时间）` | **NULL**，原文保留 | 對（不得任選其一）；但 NULL 語義須標示（D-05） |
| 「未公布」 | `2026-12-23 未公布` | **NULL**，原文保留 | 對；須標示為「時間未知」而非「解析失敗」（D-05） |
| 全日程（Berriz isAllDay） | `time` 缺失 → `未公布`；`date` 為 KST 日期（正確） | **NULL**，`date_text` 僅有日期 | 時間存 NULL 是對的（全日程無時刻，不得編造午夜）；但須標示為「僅日期」（D-05），否則與「未公布」無異 |
| 無 `date`／`date` 非 `YYYY-MM-DD` | `11.20 18:00 · 11.21 15:00（JST）`（日期在 time 字串內） | **NULL** | 對（不得猜年份／日期）；但此例顯示人工檔有「日期寫在 time 內」的形態，解析器須明確拒絕，不得嘗試抽取 |
| `24:00` | B05-18 夾具 | 存為次日 00:00 KST | 靜默跨日（D-09）；新設計須明文規定＋測試斷言，見 §5.3 |

### 3.3 UTC 轉換是否正確

- **轉換本身正確**：`((date || ' ' || time)::timestamp AT TIME ZONE 'Asia/Seoul')` 是標準寫法，B05-01／B05-07 斷言 KST 17:00＝UTC 08:00、KST 09:30＝UTC 00:30 皆正確。問題不在算術，在**前提**（一律假設 Asia/Seoul）與**覆蓋率**（零命中）。
- **Berriz 日曆換算正確**：`kstDate`／`kstTime` 以 `Intl.DateTimeFormat`＋`timeZone: 'Asia/Seoul'` 取值；isAllDay 條目 `startDate` 固定 15:00Z 時 KST 日期＝UTC 日期＋1 天，六例已核實（MMA、AAA、SBS 歌謠大戰、Liz 生日、KGMA、NOL，見 `fetch-events.mjs` L68–75 註解）。採集側此段**不得在 0014 動**（D07 約束）；0014 只處理快照層如何消費它產出的 `date`／`time` 字串。
- **顯示側未驗證**：0012 檔頭稱「顯示時以 `snapshot_date_text` 原文為準」，但前端無快照顯示程式（E-03），此規則目前無執行者；A03 前端實作時須落實（見 §5.6）。

---

## 4. 資料實證：現行時間格式普查

本輪親自普查 `deploy-staging/data/curated-events.json`（147 筆，人工維護檔，最新）及 RES-006 resume-B 的合併檔計數（148 筆，含自動抓取）。本地 `pwa/data/events.json` 與 `merged-2026-11-27/data/events.json` 僅 9 筆（2026-11-27 舊合併包），已過期，不採用。

### 4.1 人工檔 147 筆（本輪普查）

| `time` 形態 | 筆數 | 備註 |
|---|---|---|
| 純 `HH:MM`（回填正則唯一接受的形態） | **0** | 回填零命中（D-01）的直接證據 |
| `HH:MM KST`（半形空格） | **0** | 人工檔無此形態；此形態只出現在合併檔的 Berriz 自動條目 |
| 「未公布」 | 113 | 回填存 NULL（正確） |
| 含時區標示的自由文字 | 34 | `（KST）`28、`（JST）`3、`（HKT）`1、`（當地時間）`1、`（CST）`1；全數回填存 NULL（D-03） |
| 其他 | 0 | 無缺失 `time` 者（缺失時 `makeAutoEvent` 預設為「未公布」，見 K-LOC-2） |

### 4.2 城市分布（與 D-02 風險面相關）

首爾 53、台北 6、香港 5、線上 21、未公布 25；另有高雄 1、廣州 1、上海 2、洛杉磯 2、東京 3、大阪 3、埼玉 1、吉隆坡 1、馬尼拉 1、新加坡 1、澳門 2、青島 1、雪梨 1、墨爾本 1、奧克蘭 1、多倫多 1、蒙特婁 1、紐瓦克 1、紐約 1、奧斯汀 1、奧克蘭（美國）1、西雅圖 1、溫哥華 1、大邱 1、釜山 1、高陽 1、龍仁 2、仁川 1、伊斯坦堡 1。

重點：**非 UTC+9 城市共約 40 筆**（台北、香港、高雄、廣州、上海、洛杉磯及北美各城、東南亞、澳洲等）。現行這些活動的時間全為「未公布」（故 D-02 尚未造成錯誤值），但只要其中任一筆未來補上純 `HH:MM`，回填即存錯。場館時區表（§5.2）必須覆蓋全部已出現城市，不得只列韓／日。

### 4.3 合併檔 148 筆（RES-006 resume-B §2.2–2.3，本輪引用＋人工檔普查佐證）

- 純 `HH:MM` 同樣為 **0 筆**；人工檔 28 筆帶 KST 時間的活動同樣存 NULL（比 R06-02 §3.3 所稱「僅 Berriz 條目受影響」更嚴重）。
- Berriz 日曆帶真實時間的條目寫成 `"15:10 KST"` 字串，不符回填正則，快照時間存 NULL。
- 全日程條目 KST 日期正確，但時間資訊被丟棄（`makeAutoEvent` 預設為「未公布」）。

---

## 5. 最小修復設計

設計約束：(a) 0001–0013 凍結，全部變更進 0014；(b) 不動正式採集（D07：`fetch-events.mjs`、workflow、curated-events.json 皆不動）；(c) 不碰 F-14 身份契約（D11 未批准：不改 `context_key`／`event_id` 派生、不引入 Event UUID——D06 契約須 PM 聯合審批後實作）；(d) 不新增正式環境的寫入者（A03 Edge Function 另立任務）；(e) 未知時間存 NULL＋標示，絕不猜測。

修復順序（沿用 RES-006 F-KST-08，調整後）：**場館時區表（§5.2）→ 時間模型與回填 v2（§5.1／§5.3／§5.4）→ A03 路徑核查封口（§1.2，協調員補遠端核查）→ A03 路徑新建＋兩路徑統一（§5.6，另立任務）**。F-KST-06（採集側 UTC 午夜／UTC 年邊界）屬採集側，受 D07 約束，本設計不含，列入 §10。

### 5.1 三欄保留方案：原始時間＋來源時區＋UTC

`snapshot_starts_at`（timestamptz，即 UTC 瞬時）已存在，保留；新增兩欄，組成三欄：

| 欄 | 欄位 | 類型／約束 | 語義 |
|---|---|---|---|
| 原始時間 | `snapshot_date_text`（既有） | text，nullable | **永遠保留原文**，一字不改（`date`＋`time` 拼接；`time` 缺失時只存 `date`）。顯示層的權威文字 |
| 來源時區 | `snapshot_timezone`（**新增**） | text，nullable；值須為 IANA 時區名（如 `Asia/Seoul`）或 NULL | `snapshot_starts_at` 換算所用的時區。NULL＝「來源時區未知／未確認」，此時 `snapshot_starts_at` 必須為 NULL（見規則 R-3） |
| UTC 瞬時 | `snapshot_starts_at`（既有） | timestamptz，nullable | 可確認的開始瞬時；**無法確認時為 NULL**，不得編造 |
| 精確度標示 | `snapshot_time_precision`（**新增**） | text，nullable；CHECK 枚舉（見 §5.1.1） | 消解 D-05 的 NULL 語義混雜；NULL＝legacy 列（0014 前已建立的快照，精確度未知——須以 §7 規則標示，不得預設為 exact） |

規則：

- **R-1（原文為準）**：`snapshot_date_text` 永遠是顯示權威；任何換算錯誤都不得污染它。
- **R-2（無時區不換算）**：來源時區無法確認時，`snapshot_starts_at` 必須為 NULL，即使 `time` 看似純 `HH:MM`。刪除 0012 的「無條件 Asia/Seoul」預設。
- **R-3（時區與瞬時一致）**：`snapshot_starts_at IS NOT NULL` ⟺ `snapshot_timezone IS NOT NULL` 且 `snapshot_time_precision = 'exact'`（或 legacy `'assumed_kst'`，見 §7）。資料庫以 CHECK 約束強制（`starts_at IS NULL OR (timezone IS NOT NULL AND precision IN ('exact','assumed_kst','client_supplied'))`，見 §6）。
- **R-4（顯示規則）**：只有 `precision='exact'` 的列可用 `snapshot_starts_at` 做排序／提醒／倒數；其餘一律只顯示 `snapshot_date_text`。`assumed_kst` 列顯示時須附註「時間以首爾時間推算，未經場館核實」（或由產品決定文案，見 §9 D-07）；`client_supplied` 列同理標示未經伺服器核實。
- **R-5（日期讀取）**：任何取「活動日期」的邏輯必須以 `snapshot_timezone`（或 `snapshot_date_text` 原文）為準，不得以 UTC 或伺服器時區讀取 `snapshot_starts_at` 的日期部分（D-08）。

#### 5.1.1 `snapshot_time_precision` 枚舉

| 值 | 意義 | `starts_at` | `timezone` |
|---|---|---|---|
| `exact` | 開始時刻已確認（時區標示明確，或場館時區表查得且與標示無衝突） | 非 NULL | 非 NULL（IANA） |
| `date_only` | 僅日期已知（全日程 Berriz 條目、`time` 缺失） | NULL | NULL（日期本身無時刻時區可言；日期語義見 `date_text`） |
| `time_unknown` | 日期已知、時間未公布 | NULL | NULL |
| `unparseable` | 有時間文字但無法安全解析（多時刻、區間、日期寫在 time 內、非法日期、縮寫歧義等） | NULL | NULL |
| `tz_unknown` | 時間形態可解析（如純 `HH:MM`）但場館時區未知 | NULL | NULL |
| `assumed_kst` | **legacy 專用**：0012 回填以 Asia/Seoul 假設寫入的值，未經場館核實（見 §7） | 非 NULL | `'Asia/Seoul'` |
| `client_supplied` | 新增路徑客戶端原樣寫入，未經伺服器核實（見 §5.5） | 非 NULL（若客戶端有傳） | 客戶端所傳或 NULL；NULL 時須以 CHECK 允許此例外（見 §6 註） |

### 5.2 場館時區表（F-KST-03，先行）

0014 新增表 `venue_timezones`（artist 無關，D10 多藝人共用無衝突）：

| 欄位 | 類型 | 說明 |
|---|---|---|
| `city` | text，PK | 城市名（以 events.json `city` 欄位寫法為準，須做正規化，見下） |
| `timezone_iana` | text，NOT NULL | IANA 時區（如 `Asia/Taipei`） |
| `aliases` | text[]，NOT NULL，default `'{}'` | 別名／異體寫法（如 `首爾`／`首尔`、`奧克蘭`／`奥克兰`；美國奧克蘭與紐西蘭奧克蘭須以不同 city 字串區分，不得合併） |
| `source` | text | 時區依據來源（人工核實記錄，如 `IANA tzdb`） |
| `updated_at` | timestamptz，NOT NULL，default `now()` | 最後核實時間 |

要點：

- **城市字串正規化**：人工檔同時出現簡繁異體（`首爾`／`首尔`、`奧克蘭`／`奥克兰`），比對前須統一（建議以 `aliases` 覆蓋，不在 0014 做簡繁轉換函數——最小改動）。
- **種子資料**：0014 以 INSERT 寫入 §4.2 已出現的全部城市（至少：首爾 `Asia/Seoul`、台北 `Asia/Taipei`、香港 `Asia/Hong_Kong`、高雄 `Asia/Taipei`、廣州／上海／青島／澳門 `Asia/Shanghai`、東京／大阪／埼玉 `Asia/Tokyo`、吉隆坡 `Asia/Kuala_Lumpur`、馬尼拉 `Asia/Manila`、新加坡 `Asia/Singapore`、雪梨 `Australia/Sydney`、墨爾本 `Australia/Melbourne`、奧克蘭（紐西蘭）`Pacific/Auckland`、洛杉磯 `America/Los_Angeles`、多倫多 `America/Toronto`、蒙特婁 `America/Montreal`、紐約／紐瓦克 `America/New_York`、奧斯汀 `America/Chicago`、西雅圖 `America/Los_Angeles`、溫哥華 `America/Vancouver`、伊斯坦堡 `Europe/Istanbul`、大邱／釜山／高陽／龍仁／仁川 `Asia/Seoul`；`線上`／`未公布` **不建列**——無所在地即無時區）。
- **查表優先順序**（解析器內，見 §5.3）：(1) time 字串內的明確時區標示（KST／JST／HKT 等無歧義縮寫）優先；(2) 其次查場館時區表（以 `city`，其次 `location` 內含城市名——後者為備援，須謹慎，見 §9 D-08）；(3) 兩者皆無 → `tz_unknown`，存 NULL。
- **標示與查表衝突時**：以標示為準（公告文字最接近來源），但須記錄——解析器回傳 `precision='exact'` 且 `timezone` 取標示值；若兩者差異 ≥ 1 小時，建議由 A03 同步流程寫入稽核列（待決策，見 §9 D-08）。0014 不做衝突告警表（最小改動）。
- **維護**：新城市出現時，回填／解析走 `tz_unknown`（安全預設），由人工在後續 migration 補種子列；不得在解析器內猜測城市時區。

### 5.3 解析器：`parse_snapshot_time`（新函數，0014）

新建 **IMMUTABLE、非 SECURITY DEFINER** 純函數（不讀表外資料除場館時區表——故實際為 STABLE；見 §6 註）：

```text
parse_snapshot_time(p_date text, p_time text, p_city text, p_location text)
  returns (starts_at timestamptz, timezone_iana text, precision text)
```

解析規則（按優先順序；任一步驟「無法確認」即停在 NULL＋對應 precision，絕不往下猜）：

| # | 規則 | 結果 |
|---|---|---|
| P-01 | `p_date` 非 `^\d{4}-\d{2}-\d{2}$` 或非真實日期（如 2026-13-45） | 全部 NULL，`precision='unparseable'`（日期非法／缺失時，連 `date_only` 都不給——日期本身不可信） |
| P-02 | `p_time` 為 NULL／空／「未公布」（含前後空白） | `starts_at` NULL，`precision='time_unknown'`；全日程（`p_time` 缺失且來源為 Berriz isAllDay——呼叫方須傳入旗標，見 §6 註）則 `precision='date_only'` |
| P-03 | `p_time` 為純 `HH:MM`／`HH:MM:SS`（正則同 0012） | 查場館時區表（§5.2）：查得 → 以該時區換算，`precision='exact'`；查無 → NULL，`precision='tz_unknown'`。**刪除 Asia/Seoul 預設** |
| P-04 | `p_time` 為 `HH:MM KST`（半形空格，Berriz 日曆產出） | 以 `Asia/Seoul` 換算，`precision='exact'`，`timezone='Asia/Seoul'` |
| P-05 | `p_time` 為 `HH:MM（KST）`／`（JST）`／`（HKT）`（全形括號，單一時刻） | 按括號標示換算：KST→`Asia/Seoul`、JST→`Asia/Tokyo`、HKT→`Asia/Hong_Kong`，`precision='exact'` |
| P-06 | `p_time` 含 `（CST）` | **NULL，`precision='unparseable'`**（CST 歧義：中國 UTC+8 vs 美國中部 UTC-6；不得僅憑縮寫換算。未來若 `city` 可消歧——如城市為上海／廣州——可由 PM 批准後放寬，見 §9 D-06） |
| P-07 | `p_time` 為區間（如 `11:00–21:00（HKT）`）或多時刻（如 `红毯 15:00 · 颁奖礼 17:00`）或日期寫在 time 內（如 `11.20 18:00 · 11.21 15:00（JST）`） | **NULL，`precision='unparseable'`**（不得任選一端／一時；區間起點是否可存，待產品決策，見 §9 D-05） |
| P-08 | `p_time` 為 `24:00`（或 `24:00:00`） | **接受為次日 00:00**（沿用 B05-18 已斷言的行為，避免無謂推翻既有測試）：以來源時區換算為 `date + 1 天 00:00`，`precision='exact'`，並在設計文件明文記載跨日事實。來源時區未知時 → NULL，`precision='tz_unknown'`。**此為本設計中唯一保留的「約定」，須 PM 確認**（見 §9 D-04） |
| P-09 | 其餘自由文字 | NULL，`precision='unparseable'` |
| P-10 | 換算一律以 `((date || ' ' || time)::timestamp AT TIME ZONE <來源時區>)`；轉型前先以正則＋日期合法性檢查把關，**不得靠例外控制流程**（0012 現行靠每列 exception handler 兜底；新解析器須為全函數（total），非法輸入回傳 NULL 而非拋錯） |

### 5.4 回填 v2：`backfill_favorite_snapshots_v2(jsonb)`

0012 凍結，舊函數不得修改。0014 新建 `backfill_favorite_snapshots_v2(p_events jsonb)`，權限模式沿用舊函數（SECURITY DEFINER＋僅 service_role＋函數內 JWT 守衛＋擁有者 service_role），回傳 `{filled, removed, errors, error_event_ids}` 擴充為 `{filled, removed, errors, error_event_ids, filled_exact, filled_null_time}`（精確時刻填入數／僅原文填入數，供驗收核對）。

- 只處理 `snapshot_title IS NULL` 的列（與舊函數相同）；已有快照者不動。
- 每列呼叫 `parse_snapshot_time(date, time, city, location)`，寫入 `snapshot_starts_at`／`snapshot_timezone`／`snapshot_time_precision` 三欄＋其餘快照欄（沿用舊函數欄位對應：`title`／`star`／`date_text`／`location`／`city`／`address`／`source_url=ticket_url`／`tags`）。
- 找不到活動：`snapshot_status='removed'`、其餘內容欄留 NULL、`snapshot_time_precision` 留 NULL（未建立快照，無精確度可言）；`snapshot_taken_at` 取 `created_at`（沿用舊函數）。
- title 缺失／空白：計入 errors，不寫入（沿用 F-RV-02）。
- **呼叫方須傳入合併後的 `data/events.json` 的 events 陣列**（148 筆，含 Berriz 自動條目），不是僅人工檔（147 筆）。REMOTE_APPLY.md §「套用後執行回填」步驟所稱「當前活動 JSON」應明確為合併檔（文件更新見 §9 D-09）。
- **舊函數處置**：0014 不刪除舊函數（避免破壞已文件化的遠端步驟與測試引用），但在 0014 檔頭註解＋本設計文件標記為 **已棄用（deprecated）**；協調員決策是否於 0014 以 `REVOKE EXECUTE ... FROM service_role` 停用舊函數（見 §9 D-02）。建議：停用——正式套用尚未發生，舊函數從未在正式環境執行過，停用無既有依賴；不停用則留下「誤呼叫舊函數即寫入 KST 假設值」的活口。

### 5.5 新增路徑統一（F-KST-05，屬 A03，不屬 0014；此處只定契約）

- 前端／A03 新增收藏時寫入 `snapshot_starts_at` 的換算規則，須與回填 v2 **同一套**（同一場館時區表、同一解析規則、同一「無法確認存 NULL」原則），並以測試覆蓋「同一活動兩路徑產出一致」。
- 在統一完成前，INSERT 路徑寫入的 `snapshot_starts_at` 一律標 `precision='client_supplied'`（0014 的 INSERT 觸發器補充：非 service_role 新增且自帶 `snapshot_starts_at` 非 NULL 時，`snapshot_time_precision` 強制為 `'client_supplied'`；未帶時區者 `snapshot_timezone` 留 NULL）。此舉不驗證客戶端值，只標示其未經核實——最小改動，且為日後 A03 核實 job 留下可查詢的集合。
- 前端寫入方式目前在分支內無從核實（K-LOC-8／E-03），A03 須先補前端快照寫入文件（寫入點、換算函數、顯示規則），再談統一驗收。
- **D06 邊界**：快照比對鍵仍為 `event_id` 字串（`e ->> 'id' = event_id`）；Event UUID 契約未批准前，不得在 0014／A03 引入新的事件身份欄位。event_id 改名／合併會使快照對不上（R02 §5.4 已提），屬已知殘留，待 D06 契約批准後由 Event Registry 任務處理。

### 5.6 A03 更新路徑修正：新建最小路徑（另立任務，非 0014）

**判定**：路徑不存在，故無「修正」，只有「新建」。新建路徑屬 A03 階段，須另立任務批准後實作；本節只給最小設計，供立項用。

| 項目 | 最小設計 |
|---|---|
| 元件 | 新 Edge Function `sync-favorite-snapshots`（沿用 `delete-account` 模式：Deno、service_role 執行、寫入前驗證呼叫者身份）。**不**擴充每小時 Actions workflow（該 workflow 無資料庫寫入步驟、無 Supabase 金鑰；加金鑰屬新的金鑰存放決策，須另行批准） |
| 觸發 | 定時每小時。觸發方式待核實後選定：首選 Supabase Scheduled Edge Functions／pg_cron（須核實 Free 方案可用性）；備選 GitHub Actions 定時呼叫 Edge Function（須另批金鑰存放方式）。**在觸發方式核實前，不得寫「每小時執行」為既定事實** |
| 輸入 | 公開的合併 `data/events.json`（GitHub Pages URL）；函數內比對，不經前端 |
| 比對邏輯（每列 `snapshot_status='active'` 者） | 活動已從 events.json 消失 → `'removed'`；title／時間／場館任一與快照不同 → `'changed'`（比對以 `snapshot_date_text` 原文＋`snapshot_starts_at`＋`snapshot_location` 三者為準；`changed` 不覆寫快照內容欄——守衛本就禁止覆寫，狀態翻轉即全部效果）；活動仍在且一致 → 不動 |
| `cancelled` | **v1 不寫**。目前無「官方公告取消」的機器可讀信號源（Berriz 公告／日曆無取消旗標；抓取腳本無取消偵測）。寫 `cancelled` 須先定義信號源（另立決策），否則寧可維持 `active`＋`changed`，不得猜測取消 |
| 回填 | 首次部署時呼叫一次 `backfill_favorite_snapshots_v2`（service_role），為 0014 前已存在的收藏列補快照；其後新收藏由 INSERT 路徑＋定期同步覆蓋 |
| 冪等／安全 | 單次執行只改 `snapshot_status`（守衛恆可寫）；絕不寫內容欄；批次上限、分頁處理（收藏量未知，須防單次全表掃描超時）；失敗不中斷整批，逐列記錄；執行結果回傳 `{checked, changed, removed, errors}` |
| 驗收 | `REMOTE TEST REQUIRED`：真實抓取流程＋遠端驗證（沿用 0012 檔頭標記）；T-V02-06 完整驗收須 A03＋遠端套用後執行，現維持 BLOCKED |
| 階段 | A03（V0.2）。不在 SEC-09 0014 內實作 |

### 5.7 KST 假設移除清單

| # | 位置 | 現行假設 | 0014 動作 |
|---|---|---|---|
| K-01 | 0012 回填函數 L285–292 | 純 `HH:MM` 一律 `AT TIME ZONE 'Asia/Seoul'` | 舊函數凍結不動；v2 改呼叫 `parse_snapshot_time`，無時區不換算 |
| K-02 | 0012 檔頭註解「韓／日活動皆為 UTC+9…顯示時以原文為準」 | 以註解合理化全域 KST | 0014 檔頭註解明言取代：場館時區表為唯一事實來源；舊註解隨舊函數棄用 |
| K-03 | DECISIONS.md F-17「純 HH:MM 時間以 Asia/Seoul（KST）轉換」 | 決策文字 | **須 PM／協調員更新決策文字**（0014 不可自行改決策文件；列入 §9 D-01） |
| K-04 | STAGE-B-PREP.md §2.6「純 HH:MM 時間以 Asia/Seoul 轉換」 | 設計文字 | 同上，文件更新（§9 D-01） |
| K-05 | B05-01／B05-07 測試（KST 換算斷言） | 以 KST 換算為正確期望 | 測試更新（見 §8）：保留首爾案例為 `exact`，新增非 UTC+9 案例；B05-01 高雄案例須改標 `client_supplied`（見 §8.1） |
| K-06 | `fetch-events.mjs` 的 `kstDate`／`kstTime`（採集側） | **不移除**。Berriz 日曆來源確為 KST 語義，換算正確；且 D07 禁止自行修改正式採集 | 不動；F-KST-06（UTC 午夜／UTC 年邊界）列入 §10 範圍外 |

---

## 6. SQL 草案（0014，草案——以實作任務的最終檔為準）

> 草案原則：只增不改（0012 檔不動）；`CREATE OR REPLACE` 僅用於守衛函數與 INSERT 觸發器函數（物件演進，非修改舊檔）；全部新物件附繁體中文註解（AGENTS.md 要求）。

```sql
-- 0014：收藏快照時間解析修復（SEC-09 A3）
-- 前置：0001–0013 已套用；0001–0013 檔不動。
-- 內容：(1) 場館時區表 venue_timezones＋種子；(2) user_favorites 新增
--   snapshot_timezone／snapshot_time_precision；(3) 解析器
--   parse_snapshot_time；(4) 回填 v2；(5) 守衛補強（新欄＋修正旗標）；
--   (6) INSERT 正規化補充（client_supplied 標示）。

-- ---------- (1) 場館時區表 ----------
create table if not exists public.venue_timezones (
  city text primary key,
  timezone_iana text not null,
  aliases text[] not null default '{}',
  source text,
  updated_at timestamptz not null default now()
);
-- 種子（§5.2；城市名以 curated-events.json 寫法為準，簡繁異體進 aliases）。
-- 例（完整清單見 §5.2）：
-- insert into public.venue_timezones (city, timezone_iana, aliases, source) values
--   ('首爾', 'Asia/Seoul', array['首尔'], 'IANA tzdb'),
--   ('台北', 'Asia/Taipei', array['臺北'], 'IANA tzdb'),
--   ('香港', 'Asia/Hong_Kong', array['Hong Kong'], 'IANA tzdb'),
--   ('高雄', 'Asia/Taipei', array['Kaohsiung'], 'IANA tzdb'),
--   ('洛杉磯', 'America/Los_Angeles', array['洛杉矶','Los Angeles'], 'IANA tzdb')
--   ...（其餘城市依 §5.2 逐筆列入；線上／未公布不建列）;
-- RLS：公開讀取（場館時區為公開知識）；寫入僅 service_role／管理員
--   （政策由實作任務補，沿用既有 RLS 風格；本草案不展開）。

-- ---------- (2) 新欄位 ----------
alter table public.user_favorites
  add column if not exists snapshot_timezone text,
  add column if not exists snapshot_time_precision text;

alter table public.user_favorites
  add constraint chk_user_favorites_snapshot_precision
  check (snapshot_time_precision is null or snapshot_time_precision in
    ('exact','date_only','time_unknown','unparseable','tz_unknown',
     'assumed_kst','client_supplied'));

-- 時區與瞬時一致（R-3；client_supplied 允許 timezone 為 NULL 的例外，
-- 因客戶端可能只傳瞬時不傳時區——此例外須在實作審查時再確認，見 §9 D-03）：
alter table public.user_favorites
  add constraint chk_user_favorites_snapshot_tz_consistent
  check (snapshot_starts_at is null
         or (snapshot_timezone is not null
             and snapshot_time_precision in ('exact','assumed_kst'))
         or snapshot_time_precision = 'client_supplied');

-- ---------- (3) 解析器 ----------
-- STABLE（讀 venue_timezones），非 SECURITY DEFINER，全函數（非法輸入回傳 NULL，不拋錯）。
create or replace function public.parse_snapshot_time(
  p_date text, p_time text, p_city text, p_location text, p_is_all_day boolean default false)
returns table (starts_at timestamptz, timezone_iana text, precision text)
language plpgsql stable as $$
declare
  v_tz text; v_time text; v_hh int; v_mi int; v_ss int;
begin
  -- P-01：日期非法／缺失 → unparseable。
  if p_date is null or p_date !~ '^\d{4}-\d{2}-\d{2}$'
     or (p_date::date is null) then  -- 須以 to_date＋例外捕捉或正則＋範圍檢查實作，此為草案示意
    return query select null::timestamptz, null::text, 'unparseable'::text; return;
  end if;
  -- P-02：時間缺失／未公布。
  if p_time is null or btrim(p_time) = '' or btrim(p_time) = '未公布' then
    if p_is_all_day then
      return query select null::timestamptz, null::text, 'date_only'::text;
    else
      return query select null::timestamptz, null::text, 'time_unknown'::text;
    end if;
    return;
  end if;
  v_time := btrim(p_time);
  -- P-06：CST 歧義 → unparseable（優先於一般自由文字，避免誤判）。
  if v_time ~ '（CST）|\(CST\)|\bCST\b' then
    return query select null::timestamptz, null::text, 'unparseable'::text; return;
  end if;
  -- P-04：HH:MM KST（半形空格）。
  if v_time ~ '^\d{1,2}:\d{2}(:\d{2})? KST$' then
    v_tz := 'Asia/Seoul';
  -- P-05：全形括號單一時刻（KST／JST／HKT）。
  elsif v_time ~ '^\d{1,2}:\d{2}(:\d{2})?（(KST|JST|HKT)）$' then
    v_tz := case when v_time ~ '（KST）$' then 'Asia/Seoul'
                 when v_time ~ '（JST）$' then 'Asia/Tokyo'
                 else 'Asia/Hong_Kong' end;
  -- P-03：純 HH:MM → 查場館時區表（無時區不換算）。
  elsif v_time ~ '^\d{1,2}:\d{2}(:\d{2})?$' then
    select timezone_iana into v_tz from public.venue_timezones
      where city = p_city or p_city = any (aliases) limit 1;
    if v_tz is null then
      return query select null::timestamptz, null::text, 'tz_unknown'::text; return;
    end if;
  -- P-08：24:00（須先有時區；時區判定沿用 P-03～P-05 流程，草案略——實作時須把
  --   24:00 納入同一時區判定分支，不得另寫一套）。
  -- P-07／P-09：區間、多時刻、日期寫在 time 內、其餘自由文字 → unparseable。
  else
    return query select null::timestamptz, null::text, 'unparseable'::text; return;
  end if;
  -- 換算（24:00 由 PostgreSQL timestamp 轉型自然跨日，見 D-09／§9 D-04）。
  return query select
    ((p_date || ' ' || substring(v_time from '^\d{1,2}:\d{2}(:\d{2})?'))::timestamp
       at time zone v_tz),
    v_tz, 'exact'::text;
end;
$$;
-- 註：草案未展開 24:00 分支與日期合法性檢查（不得用 (p_date::date is null)
--   寫法——轉型失敗會拋錯；實作須以正則＋月份／日期範圍檢查或 BEGIN/EXCEPTION
--   在函數內捕捉）。最終檔以實作任務＋獨立審查為準。

-- ---------- (4) 回填 v2（權限模式沿用舊函數；簽名與舊函數相同，名稱加 _v2） ----------
-- create or replace function public.backfill_favorite_snapshots_v2(p_events jsonb)
--   returns jsonb language plpgsql security definer set search_path = public as $$
--   -- 僅 service_role（JWT 守衛同舊函數）；只處理 snapshot_title IS NULL 的列；
--   -- 每列呼叫 parse_snapshot_time 寫入 starts_at／timezone／precision；
--   -- 回傳 {filled, removed, errors, error_event_ids, filled_exact, filled_null_time}；
--   -- 單列失敗計 errors 不中斷整批；重跑冪等。
--   $$;
-- alter function public.backfill_favorite_snapshots_v2(jsonb) owner to service_role;
-- revoke execute on function public.backfill_favorite_snapshots_v2(jsonb) from public, anon, authenticated;
-- grant execute on function public.backfill_favorite_snapshots_v2(jsonb) to service_role;

-- ---------- (5) 守衛補強 ----------
-- CREATE OR REPLACE public.protect_favorite_snapshot()：在既有 11 欄檢查之外，
--   加入 snapshot_timezone／snapshot_time_precision 兩欄（使用者一律拒絕；
--   service_role 僅舊值為 NULL 時可填，逐欄粒度，與 9 個內容欄同規則）。
--   另加修正模式（見 §7.3）：當 set_config('app.snapshot_correction','0014')
--   且該列 snapshot_time_precision='assumed_kst' 時，service_role 可覆寫
--   snapshot_starts_at／snapshot_timezone／snapshot_time_precision 三欄
--   （僅此三欄、僅此條件、僅此會話旗標）；其餘情形維持原守衛。
--   修正函數 correct_legacy_snapshot_times(p_events jsonb)（service_role 專用，
--   同回填權限模式）在函數內 set_config 後逐列修正，函數結束即失效
--   （set_config 第 3 參數為 true＝僅當下交易有效）。

-- ---------- (6) INSERT 正規化補充 ----------
-- CREATE OR REPLACE public.force_favorite_snapshot_defaults()：既有強制
--   （taken_at=now()、status='active'）不變；新增：非 service_role 新增且
--   自帶 snapshot_starts_at 非 NULL 時，snapshot_time_precision 強制為
--   'client_supplied'（標示未經伺服器核實）；自帶 starts_at 為 NULL 時
--   precision 不強制（留 NULL，待 A03 核實 job 補填）。

---

## 7. 回填相容性：既有快照如何處理

### 7.1 前提：正式庫目前零快照列

0001–0013 尚未遠端套用（正式套用待使用者批准），故正式庫 `user_favorites` 尚無任何快照資料。0014 的回填 v2 在正式環境首次執行時，實質是**初始載入**，不是「修正既有快照」。以下相容規則針對 (a) 隔離測試庫既有列（B05 夾具、B05-07／B05-08／B05-17／B05-18 建立的列）、(b) 未來 0014 套用後、回填 v2 首次執行前已由舊函數或 INSERT 路徑建立的快照。

### 7.2 既有列分類處置（不得以猜測值覆寫）

| 既有列情形 | 處置 | 理由 |
|---|---|---|
| `snapshot_title IS NULL`（未建立快照） | 回填 v2 正常處理（§5.4） | 無歷史可破壞 |
| 已有快照且 `snapshot_starts_at IS NULL` | **不動**。v2 只處理 title 為 NULL 的列；precision 留 NULL（legacy，未知） | 無時刻可修正；NULL 已是安全值 |
| 已有快照且 `snapshot_starts_at IS NOT NULL`、由 0012 回填寫入（KST 假設） | **不動內容，僅標示**：0014 以單次 metadata 更新將其 `snapshot_time_precision` 設為 `'assumed_kst'`、`snapshot_timezone` 設為 `'Asia/Seoul'`（僅當兩欄皆為 NULL 時；此更新不觸及 9 個內容欄，見 §7.3 註）。顯示時按 R-4 附註，未經場館核實 | 不以猜測值覆寫；標示即處置 |
| 已有快照且由 INSERT 客戶端寫入 | **不動**；0014 不回溯標示（INSERT 當下無 precision 欄，事後無法區分「客戶端傳 KST 換算值」與「客戶端傳原文」）。自 0014 起的新 INSERT 按 §5.5 標 `client_supplied` | 無法區分即不標示，寧可留 NULL |
| `snapshot_status='removed'` 且 title 為 NULL | v2 重跑時沿用舊函數行為：活動重上架即重填（title 仍 NULL 故符合處理條件），狀態回 `active`；活動仍缺失則重計 removed（B05-08 已記錄為預期） | 沿用已驗證行為；狀態翻轉無稽核軌跡屬已知殘留（D-11），A03 同步流程應補執行紀錄（見 §5.6） |
| 既有快照含 K2 錯時（未來才可能出現） | **不得以常規 UPDATE 修正**（守衛禁止覆蓋，K6）。唯一修正途徑為 §7.3 的窄幅修正機制；若該機制未獲批准，則維持 `assumed_kst` 標示＋顯示附註，不修正數值 | 守衛即契約；繞過守衛等於廢棄不變性 |

### 7.3 窄幅修正機制（0014 內，須協調員批准）

- 機制：0014 `CREATE OR REPLACE protect_favorite_snapshot()`，加入修正模式——僅當 (a) 會話級旗標 `app.snapshot_correction = '0014'`（`set_config(..., true)`，僅當下交易有效）、(b) 該列 `snapshot_time_precision = 'assumed_kst'`、(c) 呼叫者為 service_role 三者同時成立時，允許覆寫 `snapshot_starts_at`／`snapshot_timezone`／`snapshot_time_precision` 三欄；其餘欄位、其餘條件一律維持原守衛。
- 修正函數：`correct_legacy_snapshot_times(p_events jsonb)`（service_role 專用，權限模式同回填函數），函數內設旗標、逐列以 `parse_snapshot_time` 重算、僅修正 `assumed_kst` 列、回傳 `{corrected, still_unknown, errors}`；函數結束旗標即失效。
- 若修正機制未獲批准：退回 §7.2「僅標示、不修正數值」方案（C 方案），`assumed_kst` 值永久凍結，顯示附註即全部處置。**正式庫零列，故此選擇目前無實際影響**，純為隔離庫與未來防護。
- 修正完成後：`snapshot_time_precision` 由 `'assumed_kst'` 改為 `'exact'`（時區已核實）或 `'tz_unknown'`（時區仍未知，`starts_at` 改回 NULL——**以 NULL 覆寫錯值是修正，不是猜測**）。

### 7.4 回填執行順序（遠端套用後）

1. 套用 0014（含種子時區表）。
2. 執行一次標示更新（§7.2 第三列，僅當存在 legacy 非 NULL 時刻列；正式庫首次套用時此集合為空）。
3. 執行一次 `backfill_favorite_snapshots_v2(合併 events.json 的 events 陣列)`（service_role），核對回傳 `filled_exact`／`filled_null_time`／`errors=0`。
4. 其後 A03 同步流程接手（§5.6）；在 A03 上線前，**不得以手動重複呼叫回填代替同步**（回填只處理 title 為 NULL 的列，無法更新既有列狀態）。

---

## 8. 測試計畫

### 8.1 受影響的既有測試（B05-01～B05-19，`dbtest/15-b05-tests.sql`）

完整回歸 333／333 的基線包含 B05 套件；0014 實作後須全數重跑。預期影響：

| 測試 | 預期處置 |
|---|---|
| B05-01（收藏寫入快照，KST 17:00 高雄） | **須更新**。夾具為高雄場館＋客戶端直傳 `17:00:00+09:00`：在新規則下此值未經伺服器核實，應斷言 `snapshot_time_precision='client_supplied'`（新增），其餘值斷言不變。此測試原意為「寫入正確」，不因新標示而改值 |
| B05-02（「未公布」→ NULL） | **須擴充斷言**：加 `snapshot_time_precision='time_unknown'`、`snapshot_timezone IS NULL` |
| B05-03／B05-04（使用者改快照／狀態被拒） | 不變；另須確認新兩欄亦在拒絕範圍（由新增測試覆蓋，見 §8.2） |
| B05-05（service_role 可改狀態） | 不變 |
| B05-06（他人／匿名不可讀） | 不變（新欄隨列受既有 RLS 保護；不得新增他人可讀政策） |
| B05-07（回填規則） | **須更新為 v2**：舊函數呼叫改為 `backfill_favorite_snapshots_v2`；`09:30` 首爾案例加斷言 `timezone='Asia/Seoul'`、`precision='exact'`；「未公布」／自由文字案例加斷言 `precision='time_unknown'`／`'unparseable'`；回傳 JSON 加 `filled_exact`／`filled_null_time` 斷言 |
| B05-08（重跑不覆蓋） | 不變（v2 同樣只處理 title 為 NULL 的列）；回傳 JSON 欄位擴充須同步斷言 |
| B05-09（資料隔離） | 不變；結構檢查須確認無 `desc`／`guide`／`route` 欄（新表 `venue_timezones` 不在檢查範圍，但須確認其無個人資料欄） |
| B05-10（INSERT 正規化） | **須擴充斷言**：自帶 `snapshot_starts_at` 者加 `precision='client_supplied'` 斷言 |
| B05-11（service_role 不可改已有快照） | 不變；新兩欄須納入「已有快照不可改」檢查（由新增測試覆蓋） |
| B05-12（回填函數權限） | **須複製為 v2 版**：舊函數權限測試保留（舊函數仍存在）；v2 函數須同等三層測試（authenticated 42501、JWT 守衛、anon 42501）。若協調員批准停用舊函數（§9 D-02），舊函數測試改為「service_role 呼叫亦被拒」 |
| B05-13（狀態 CHECK） | 不變 |
| B05-14（合法操作不受影響） | 不變 |
| B05-15／B05-16／B05-17（分句寫入／逐欄拒絕／部分補完） | **須擴充**：分句寫入清單加入 `snapshot_timezone`／`snapshot_time_precision` 兩欄（B05-15 的 10 句改為 12 句）；B05-16 逐欄拒絕清單加入兩欄（9 欄改為 11 欄）；B05-17 補完流程加入兩欄 |
| B05-18（filled 只計 title 成功者） | **須更新**：`24:00` 案例保留（D-09，見 §9 D-04），加斷言 `precision='exact'`＋`timezone='Asia/Seoul'`＋跨日值（2026-12-21 00:00 KST＝2026-12-20 15:00 UTC）；其餘 errors 案例加 precision 斷言（皆為 NULL／未寫入） |
| B05-19（使用者逐欄寫入 11 欄全被拒） | **須更新**：11 欄改為 13 欄（加入 `snapshot_timezone`／`snapshot_time_precision`），blocked 計數 11→13 |
| R-85（SECURITY DEFINER 枚舉，`dbtest/08-round6-tests.sql`） | **須更新**：`backfill_favorite_snapshots_v2` 為 SECURITY DEFINER，枚舉 17→18；若修正函數亦為 SECURITY DEFINER，18→19。`parse_snapshot_time` 為非 SECURITY DEFINER（STABLE），不計入 |

### 8.2 新增測試計畫（新套件，建議檔名 `dbtest/16-sec09-snapshot-tests.sql`）

編號字首 `S09SNAP`；全部以隔離庫執行，沿用 B05 測試風格（tester／service_role／anon 切換、固定 UUID、test_results 寫入）。**本設計不跑測試；以下為計畫，執行狀態 NOT RUN。**

| ID | 案例 | 輸入 | 預期 |
|---|---|---|---|
| S09SNAP-01 | 純 `HH:MM`＋首爾場館 | date `2026-12-20`、time `09:30`、city 首爾 | `starts_at`＝2026-12-20 00:30 UTC、`timezone='Asia/Seoul'`、`precision='exact'` |
| S09SNAP-02 | 純 `HH:MM`＋台北場館 | date `2026-01-10`、time `19:00`、city 台北 | `starts_at`＝2026-01-10 11:00 UTC（Asia/Taipei）、`precision='exact'`（K2 修正的直接證據：舊規則會存 10:00 UTC，錯 1 小時） |
| S09SNAP-03 | 純 `HH:MM`＋未知城市 | date、time `19:00`、city `未公布`（或時區表無此城） | `starts_at` NULL、`precision='tz_unknown'`（不得猜 KST） |
| S09SNAP-04 | `HH:MM KST`（Berriz 產出） | time `15:10 KST`、city 首爾 | `starts_at`＝該日 06:10 UTC、`timezone='Asia/Seoul'`、`precision='exact'`（D-01 修正證據） |
| S09SNAP-05 | 全形括號 KST／JST／HKT | `18:00（KST）`、`18:30（JST）`、`11:00（HKT）`（單一時刻） | 各按標示時區換算，`precision='exact'`（D-03 修正證據） |
| S09SNAP-06 | CST 歧義 | time `22:59（CST）` | `starts_at` NULL、`precision='unparseable'`（不得僅憑縮寫換算） |
| S09SNAP-07 | 多時刻自由文字 | `红毯 15:00 · 颁奖礼 17:00（当地时间）` | NULL、`precision='unparseable'`（不得任選其一） |
| S09SNAP-08 | 區間 | `11:00–21:00（HKT）` | NULL、`precision='unparseable'`（不得單取一端；待 §9 D-05 決策） |
| S09SNAP-09 | 全日程（isAllDay） | date 合法、time 缺失、`p_is_all_day=true` | NULL、`precision='date_only'`；`date_text` 僅日期 |
| S09SNAP-10 | 時間未公布 | time `未公布` | NULL、`precision='time_unknown'` |
| S09SNAP-11 | 跨日邊界：KST 凌晨 | date `2026-12-20`、time `00:30`、city 首爾 | `starts_at`＝2026-12-19 15:30 UTC（UTC 日期為前一日）；以 `Asia/Seoul` 讀取日期須為 12-20（D-08 證據：UTC 讀日期會錯一天） |
| S09SNAP-12 | 跨日邊界：`24:00` | date `2026-12-20`、time `24:00`、city 首爾 | `starts_at`＝2026-12-20 15:00 UTC（＝12-21 00:00 KST）、`precision='exact'`；`date_text` 保留 `2026-12-20 24:00`（D-09 明文行為，待 §9 D-04 確認） |
| S09SNAP-13 | 非法日期 | date `2026-13-45`、time `10:00` | NULL、`precision='unparseable'`；解析器不拋錯（全函數） |
| S09SNAP-14 | 日期寫在 time 內 | time `11.20 18:00 · 11.21 15:00（JST）` | NULL、`precision='unparseable'`（不得抽取日期） |
| S09SNAP-15 | 回填 v2 冪等＋不覆蓋 | 同一批 events 呼叫 v2 兩次；第二次 filled=0；已有快照列值不變 | 與 B05-08 同標準，另斷言 `timezone`／`precision` 不變 |
| S09SNAP-16 | 回填 v2 混合計數 | 夾具含 exact／time_unknown／unparseable／tz_unknown／removed 各至少一列 | 回傳 `filled_exact`／`filled_null_time`／`removed`／`errors` 與實際列數一致 |
| S09SNAP-17 | 守衛覆蓋新欄 | 使用者逐欄改 `snapshot_timezone`／`snapshot_time_precision` 被拒；service_role 改已有快照的兩欄被拒；service_role 補填未快照列的兩欄成功 | 與 B05-03／B05-11／B05-16／B05-19 同標準 |
| S09SNAP-18 | 修正機制（僅當 §7.3 獲批准） | 構造 `assumed_kst` 列 → 無旗標 UPDATE 被拒 → 呼叫修正函數 → 值改為正確時區換算、`precision='exact'`；非 `assumed_kst` 列呼叫修正函數不動 | 旗標僅當下交易有效；修正函數權限同回填（authenticated／anon 被拒） |
| S09SNAP-19 | CHECK 約束 | `starts_at` 非 NULL 但 `timezone` 為 NULL 的寫入被拒；非法 precision 值被拒 | 約束層防護（R-3） |
| S09SNAP-20 | 兩路徑一致（A03 階段，NOT RUN） | 同一活動分別經 INSERT 路徑與回填 v2 寫入 | `starts_at`／`timezone`／`precision` 三者一致；**須 A03 前端實作後執行，本輪僅登記** |

回歸要求：0014 實作後，B05 套件（更新後）＋S09SNAP-01～19＋既有完整回歸（333／333 基線，含 R-85 更新）全數 PASS；S09SNAP-20 維持 NOT RUN（待 A03）。測試執行者須與實作者不同（AGENTS.md 三層品質控制）。

---

## 9. 風險與待決策事項

| ID | 事項 | 建議／狀態 |
|---|---|---|
| D-01 | DECISIONS.md F-17 與 STAGE-B-PREP.md §2.6 的「純 HH:MM 以 Asia/Seoul 轉換」決策文字須更新 | 0014 不可自行改決策文件。請協調員／PM 更新為「來源時區以場館時區表／時區標示為準，未知時存 NULL」；在更新前，0014 實作以本設計為準，但須在實作任務中標註決策文字待同步 |
| D-02 | 舊回填函數 `backfill_favorite_snapshots` 是否停用 | 建議停用（`REVOKE EXECUTE FROM service_role`，0014 內執行；正式套用尚未發生，無既有依賴）。若不批准，須在 REMOTE_APPLY.md 明確標示舊函數已棄用、遠端步驟改呼叫 v2。決策者：協調員 |
| D-03 | CHECK 約束中 `client_supplied` 的 timezone 例外 | 草案允許 `client_supplied` 時 `timezone` 為 NULL（客戶端可能只傳瞬時）。實作審查時再確認：若要求嚴格一致，應改為「INSERT 自帶 `starts_at` 時必須同時帶 `timezone`，否則拒絕」——較嚴格，但可能擋掉現有前端寫入（前端現無快照程式，實際影響為零）。決策者：實作審查員＋協調員 |
| D-04 | `24:00` 接受為次日 00:00（P-08） | 本設計沿用 B05-18 已斷言的行為，避免無謂推翻既有測試。替代方案為改列 `unparseable`（須同步更新 B05-18）。須 PM 確認其一。決策者：PM |
| D-05 | 區間時間（如 `11:00–21:00`）是否可存起點 | 本設計：NULL＋`unparseable`。替代方案：存起點＋新增 precision 值 `range_start`。決策者：PM（產品語義：區間起點是否等同「開始時間」） |
| D-06 | `（CST）` 未來是否可憑城市消歧 | 本設計：NULL＋`unparseable`。若城市為上海／廣州等中國城市，理論上可解為 UTC+8；但須 PM 批准「城市→CST 語義」對照表後才可放寬，不得由實作自行決定 |
| D-07 | `assumed_kst` 列的顯示附註文案 | 建議文案「時間以首爾時間推算，未經場館核實」；最終文案由 PM 定。正式庫目前零列，此為防護性決策 |
| D-08 | 時區標示與場館時區表衝突時 | 本設計以標示為準；衝突是否寫稽核列、是否以 `location` 內含城市名做備援查表，皆待 A03 任務決定。0014 不做衝突告警表 |
| D-09 | 文件更正 | (a) REMOTE_APPLY.md 回填步驟：「當前活動 JSON」明確為**合併後的 `data/events.json`**（含 Berriz 自動條目），呼叫改為 v2；(b) STAGE-B-PREP.md §4.2「A03 已實作」為錯誤陳述，應更正為「A03 未實作，路徑不存在（SEC-09 A3 核查）」；(c) 0012 檔頭「由同步流程（A03）呼叫」在 0012 凍結的前提下不改檔，但 REMOTE_APPLY.md 須加註「A03 尚未實作，回填首次執行為手動觸發」 |
| D-10 | 遠端核查封口（§1.2 E-07） | 協調員補做遠端三項核查（Edge Functions 清單、函數呼叫紀錄、Actions 紀錄），預期皆無；結果寫入 HANDOFF.md／TEST_PLAN.md。未封口前，A03 立項文件須標註「倉庫內無路徑，遠端待核實」 |
| R-01 | 0014 套用順序依賴 D-7 | 0013 是否與 0001–0012 同批首次遠端套用（D-7）尚未定案；0014 須排在 0013 之後套用。若 0013 另批，0014 的遠端套用與驗收亦順延 |
| R-02 | `venue_timezones` 種子不完整 | 新城市出現時解析走 `tz_unknown`（安全預設，不錯存），但該城市活動將長期無機器可讀時間。須建立「新城市→補種子列」的維護流程（後續 migration），否則 `tz_unknown` 會靜默累積。建議 A03 同步流程在遇到 `tz_unknown` 時計數並回報（不屬 0014） |
| R-03 | `client_supplied` 值未經驗證 | 在 A03 統一完成前，INSERT 路徑的 `snapshot_starts_at` 可能是任意值（客戶端偽造只影響寫入者自己的顯示，0012 既有評估）；顯示層須按 R-4 只信任 `exact`，否則 `client_supplied` 的錯值會出現在提醒／排序中 |
| R-04 | 修正機制（§7.3）的旗標模式是新權限形態 | `set_config` 旗標＋守衛分支是本專案首次使用的模式，須獨立審查員重點審查（旗標是否可由非 service_role 設定——`set_config` 本身不限角色，但守衛分支同時要求 `current_user='service_role'`，故使用者設旗標亦無效；審查須驗證此點） |
| R-05 | 本設計未跑測試 | 全部測試計畫為 NOT RUN；0014 實作後須按 §8 執行，實作者不得兼任審查者（AGENTS.md 三層品質控制） |

---

## 10. 範圍外事項（本設計不含）

- **正式採集修改（D07）**：`fetch-events.mjs`（含 `kstDate`／`kstTime`、Berriz 日曆取月、UTC 午夜／UTC 年邊界 F-KST-06）、workflow、curated-events.json——一律不動。採集側的 KST 語義（Berriz 日曆確為 KST）是正確的，不屬缺陷。
- **Event／Context 身份契約（D06）**：獨立永久 Event UUID、事件改名／合併別名程序、R02 §5.4 的身份問題——須 PM 聯合審批後由 Event Registry 任務處理；0014 不引入新身份欄位。
- **F-14 統一身份契約（D11）**：尚未批准，相關任務暫緩；本設計不碰 `context_key`／`event_id` 派生。
- **A03 實作**：Edge Function `sync-favorite-snapshots`、定時觸發、前端快照寫入／顯示、兩路徑統一驗收（S09SNAP-20）——另立任務（見 §5.5／§5.6）。
- **取消信號源**：`snapshot_status='cancelled'` 的寫入條件須另立決策（目前無機器可讀信號源）；0014 不定義。
- **F-KST-07**（`updatedAt` 每小時重寫致 workflow 每小時必提交）：與快照無直接關係，列為附帶建議，不屬本任務。

---

## 附錄：核查依據清單

- `supabase/migrations/20261202000012_favorite_snapshots.sql`（全文已讀；回填函數 L285–292、守衛 L107–200、INSERT 正規化、回填權限設計）
- `dbtest/15-b05-tests.sql`（全文已讀，B05-01～B05-19；B05-18 `24:00` 斷言、B05-08 removed 重計、B05-15～17 分句寫入）
- `branch/DECISIONS.md` F-17（L280–282）、HQ-PM-D05～D10（L384–391）
- `branch/STAGE-B-PREP.md` §2.2–§2.6（快照欄位、狀態更新定案、待確認事項）
- `branch/HANDOFF.md`（A03 TODO、T-V02-05／T-V02-06 BLOCKED）、`branch/TODO_LIST.md`（A03 TODO）、`branch/TEST_PLAN.md`（T-V02-06、F-RV-04）
- `branch/index.html`（grep：`snapshot_` 0 命中、`supabase` 0 命中、`user_favorites` 0 命中；「收藏」2 處：L1200 登入提示、L1825 toast 按鈕）
- `supabase/functions/`（僅 `delete-account`）、`.github/workflows/update-events.yml`（僅 `node scripts/fetch-events.mjs`＋git 提交，無 DB 步驟）
- `scripts/fetch-events.mjs`（`berriz-notices/fetch-events.mjs` L68–80 `kstDate`／`kstTime`、L693–713 `fetchBerrizCalendar`：isAllDay→time 缺失→「未公布」，非全日程→`kstTime + ' KST'`）
- `deploy-staging/data/curated-events.json`（147 筆，本輪普查：純 `HH:MM` 0 筆、「未公布」113 筆、含時區標示自由文字 34 筆；城市分布見 §4.2）
- RES-006：`CHASING-RES-006-回報.md` §3.3（K1–K3）、`resume-B-身份契約-KST-夾具.md` §2.2–2.5（K-LOC-1～K-LOC-10、K1–K7、F-KST-01～F-KST-08）、`UI-DATA-CONTRACT-v2.md` §2（三層時間模型 `announced_time_raw`／`timezone_iana`／`starts_at_utc`／`date_precision`——本設計的三欄方案為其快照層最小對應）
- R02 報告 `SEC-08-恢復交付報告.md`（§5.4 Event ID 改名／合併拆分限額、§3.3／§5.2 唯讀審查發現；快照比對鍵為字串 `event_id` 的脆弱性）
- `supabase/REMOTE_APPLY.md`（回填步驟：套用 0012 後以 service_role 呼叫一次回填；R-85 SECURITY DEFINER 清單 17 個）

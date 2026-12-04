# 遠端套用指引 — chasing-dev（Mac 版）

> 分支：`v0.2-accounts-sync`；專案：chasing-dev（Free、新加坡區，project-ref `arzmicnoslhdjmhpfjqk`）
> 適用對象：Kamen，在自己的觸控條 MacBook Pro 上操作
> CLI 版本：本指引的指令語法已在本機以 Supabase CLI **3.5.0** 用 `--help` 逐條核對
> ⚠️ **本文件是指引，不代執行**：`login`、`link`、備份、`db push --dry-run`、真正的套用，都須由你在自己的 Mac 上親自執行；access token、資料庫密碼、service_role key 是私密憑證，**絕對不要貼到聊天裡**，也不要傳給任何人
> 狀態（2026-12-02）：CLI 已安裝（v3.5.0）並已登入（用戶 Mac），第 1–2 步已完成，**從第 3 步 link 開始**；第 1–2 節留作參考
> 2026-12-02 第五批補充：Mac 的 link 因資料庫密碼驗證失敗而卡住（診斷見第 3 步補充說明）；雲端 VM 有 CLI 3.5.0 與剛裝好的 psql／pg_dump 16.15，但出口政策擋下直連 Postgres TCP，且雲端無合規的密碼輸入途徑，因此 link／備份／dry-run 仍須由你在自己的 Mac 終端機親自輸入密碼執行。密碼問題解決前，備份與 dry-run 都停在阻斷狀態。
> 2026-12-02 06:29 主對話實測補充（決定性）：雲端出口網路攔截 Postgres 連線——直連 5432 與 pooler 6543 的 SSL 交涉都收到非 TLS 回應（pg_dump：`received invalid response to SSL negotiation`；openssl：`wrong version number`），兩端皆然；HTTPS 443 正常（api.supabase.com 回 401，未授權但連通）。雲端 CLI 未登入，`supabase link` 在問密碼前就因缺少 access token 而失敗（`Access token not provided`）。**結論：雲端無法執行遠端備份與真正 dry-run（即使有 token，CLI 的 db 指令仍需走被攔截的 Postgres 連線）。備份＋dry-run 的唯一可行執行環境仍是你的 Mac（已登入 CLI、直連 Postgres 正常）。2026-12-02 18:04 你已重設資料庫密碼，先前兩組密碼均已失效；請用重設後的新密碼重試第 3–5 步。**禁止繞過攔截（隧道、降級 TLS 皆不准）。密碼只經由主對話 stdin 一次性傳遞，未寫入任何檔案；雲端暫存目錄 `remote-run/` 只有 migration 副本（已核對與分支一致），備份檔未產生。
> 待套用 migration：0001–0014 共 14 檔（0007 授權須在 0001–0006 之後，0008–0012 依序最後，0013、0014 依序最後；**D-7／M-02 未定**：0013／0014 是否與 0001–0012 同批首次遠端套用，留待部署決策；dry-run 預期檔數同批為 14、0013／0014 另批為 12）
>
> **預檢基準鎖定規則（2026-12-03，V02-SEC-07，P07-10）**：本指引鎖定於分支 `v0.2-accounts-sync` HEAD `cfa4b438`、migration 0001–0012（SHA 見本文件開頭、物件預期值見第 6.3 節）。**更新（2026-12-03，V02-SEC-08）**：新增 migration 0013 後，舊基準（`cfa4b438`／0001–0012）**已失效**，不得依舊版指引執行任何步驟；新基準須待 V02-SEC-08 推送後重新鎖定（以推送後 HEAD 為準、migration 0001–0013、SHA 與物件預期值見本文件更新後版本），重新鎖定前，Mac 端不得執行 link／備份／dry-run／套用；以舊版 migration 為準的備份與 dry-run 輸出一律作廢重做。僅改文件文字（不改 migration 內容）不觸發本規則。**更新（2026-12-04，V02-SEC-09）**：新增 migration 0014 後，V02-SEC-08 推送後鎖定的基準（HEAD `0b92fa7a`、migration 0001–0013）**已失效**，不得依舊版指引執行任何步驟；新基準須待 V02-SEC-09 推送後重新鎖定（以推送後 HEAD 為準、migration 0001–0014、SHA 與物件預期值見本文件更新後版本，具體推送後 HEAD 見 `SEC-09-完成報告.md`），重新鎖定前，Mac 端不得執行 link／備份／dry-run／套用；以舊版 migration 為準的備份與 dry-run 輸出一律作廢重做。僅改文件文字（不改 migration 內容）不觸發本規則。
>
> 各檔 SHA（`git hash-object`，2026-12-02 合併時核對；推送前須重核）：
> ```
> 0001 init_profiles_preferences  9d8d3937473e990558916892ce2ee294de8f7007
> 0002 user_collections            aaa03983d3927917d627610c468e79a89b172925
> 0003 posts_conversations         784fb423bb1f98daae7a88ca9ba25fced581be4f
> 0004 claims_reviews_reports     962eb1b820d31bdc71eb12b6d1bc19357d529a86
> 0005 notifications_audit         1f06d50ac36dd992e0c75ffe955fdde7d3ee3ee3
> 0006 storage_avatars             7953a7083478841fbdb886e8af9db8c1715f9c1f
> 0007 api_grants                  9d1923f6e3777204ccb49341ade8a4232fbffd94
> 0008 account_deletion            c69f85618d145aabfba521f951dc79b35a0b7e33
> 0009 audit_pseudonym             28bdfa6d6b13cd287ff4bac6494b18dece6e09c4
> 0010 account_deletion_jobs       99a003caa8d331b6dff61a27ffb3a65ce88df47e
> 0011 log_retention               58ee58b5b7f601dbc0d40b1ede58ec9d216c5b05
> 0012 favorite_snapshots          51c15884792c0540dff7fe0664f9e126906cf7cb
> 0013 pair_limit_reviews_pause    2c4398f992033d60b6cf5f04d3bb9629be0e95f1
> 0014 sec09_service_role_context_snapshot_timezone  8d4ca54d6e730d961137961201c120e84f502ead
> ```
>
> **註（2026-12-03，V02-SEC-08）**：0013 為新增 migration（情境化 F-14-PAIR 守衛＋F-09 一句 REVOKE，255 行）；0001–0012 SHA 與上列一致，未動。0013 是否與 0001–0012 同批首次遠端套用（D-7）留待部署決策，未定。
>
> **註（2026-12-04，V02-SEC-09）**：0014 為新增 migration（`is_service_role()` 統一 helper、standalone 每對每日 K=2、`relink_post_event()`＋過渡別名表 `event_context_aliases`、快照三欄＋精度枚舉＋場館時區表、四函數日邊界雙重 `AT TIME ZONE 'UTC'`，1417 行；修復前 SHA `cd060910…`、1367 行）；0001–0013 SHA 與上列一致，未動。0013／0014 是否與 0001–0012 同批首次遠端套用（D-7／M-02）留待部署決策，未定；0014 須排在 0013 之後套用。

---

## 0. 開始之前：先確認兩件事

1. **你已登入 Supabase Dashboard**（瀏覽器打開 https://supabase.com/dashboard ，能看到 `chasing-dev` 專案）。
2. **電腦上有 CHASING 倉庫**：`v0.2-accounts-sync` 分支，裡面有 `supabase/migrations/` 資料夾（0001–0014 共 14 個檔案）。後面的 `link`／`db push` 都要在**這個倉庫資料夾裡**執行，CLI 才找得到 migration 檔案。
   - 不確定有沒有？打開「終端機」，輸入 `ls supabase/migrations/`，應該看到 14 個 `.sql` 檔案。

> 「終端機」在哪裡：點螢幕右上角的放大鏡（Spotlight），輸入 `終端機`，按 Enter。之後每一步都是在終端機裡輸入指令、按 Enter。
>
> 第 1 步安裝、第 2 步登入已完成（2026-12-02，用戶 Mac），直接從第 3 步開始。

---

## 1. 安裝 Supabase CLI（已完成，可跳過）

> **本節留作參考**：CLI v3.5.0 已安裝並已登入（2026-12-02，用戶 Mac），直接從第 3 步開始。**不得將 Homebrew 或 Docker 作為必須的前置條件**（用戶 Mac 已有自行編譯的 PostgreSQL 17.12 原生客戶端、本機無 Docker、Homebrew 安裝曾失敗）；以下方法 A／B 只在 CLI 尚未安裝時參考。

### 方法 A：Homebrew（僅參考，非必須）

1. 先確認有沒有 Homebrew：在終端機輸入
   ```bash
   brew --version
   ```
   - 有看到 `Homebrew 4.x.x` 之類的版本號 → 直接做第 2 步。
   - 顯示 `command not found: brew` → 先裝 Homebrew：到 https://brew.sh ，複製頁面上的安裝指令，貼到終端機執行（會問你的 Mac 登入密碼，輸入時畫面不會顯示字元，是正常的，輸完按 Enter）。
2. 安裝 CLI：
   ```bash
   brew install supabase/tap/supabase
   ```
3. 驗證：
   ```bash
   supabase --version
   ```
   - 預期看到：`3.5.0`（或更新的版本號）。看到版本號就是裝好了。

### 方法 B：下載單機版（不用 Homebrew 也可以，僅參考）

1. 瀏覽器打開 https://github.com/supabase/cli/releases ，找到最新版本，下載檔名含 `darwin-arm64`（Apple 晶片 Mac）或 `darwin-amd64`（Intel Mac）的壓縮檔。
   - 不知道自己的 Mac 是哪種？點左上角蘋果選單 →「關於這台 Mac」→ 晶片寫 `Apple M1/M2/M3/M4` 就是 arm64，寫 `Intel` 就是 amd64。
2. 解壓縮後會得到一個 `supabase` 檔案，把它移到 `/usr/local/bin/`（需要管理員密碼），或放在你記得住的資料夾，之後每次指令都要打完整路徑。
3. 同樣用 `supabase --version` 驗證。

---

## 2. 登入：`supabase login`（已完成，可跳過）

```bash
supabase login
```

**會發生什麼（一步一步）：**

1. 終端機顯示正在等候，瀏覽器會**自動打開一個 Supabase 登入頁面**。
   - 如果瀏覽器沒有自動打開，終端機會印出一條網址，複製它、貼到瀏覽器打開。
2. 在瀏覽器上用你的 Supabase 帳號登入（就是開 `chasing-dev` 的那個帳號）。
3. 頁面會顯示一組 **access token**，並問你要不要授權 CLI 使用。點授權／確認。
4. 回到終端機，看到類似 `Logged in successfully` 或 `You are now logged in` 就是成功了。

**注意事項：**

- access token 只會存在你自己的電腦上（`~/.supabase/`），**不要複製它、不要貼到聊天、不要截圖發給任何人**。
- 如果瀏覽器打不開連結，改用不開瀏覽器的模式：
  ```bash
  supabase login --no-browser
  ```
  終端機會印出網址，你手動複製到瀏覽器打開，完成後把頁面顯示的 token 貼回終端機（只貼在終端機，不要貼到聊天）。
- 登入一次就好，不用每次都登入。想登出：`supabase logout`。

---

## 3. 連結專案：`supabase link --project-ref arzmicnoslhdjmhpfjqk`

1. 先用終端機進入倉庫資料夾（`v0.2-accounts-sync` 分支）：
   ```bash
   cd <你的倉庫資料夾路徑>
   git status
   ```
   預期看到 `On branch v0.2-accounts-sync`。如果不是，先切換分支（`git checkout v0.2-accounts-sync`），或問助理。
2. 執行：
   ```bash
   supabase link --project-ref arzmicnoslhdjmhpfjqk
   ```
3. 終端機會問你**資料庫密碼**（Database password；link 的前提是已登入，密碼用來驗證連線）：
   - 密碼是哪一個：建專案時你自己設的那組資料庫密碼（不是 Supabase 帳號密碼，也不是 anon／service_role key）。
   - ⚠️ **Dashboard 在建專案後不會顯示資料庫密碼**，沒有「點顯示／複製」這回事；舊版指引這句是錯的，已更正。密碼只能是你當時設好自己記下的那組。
   - ⚠️ 如果真的忘記了，Database 設定頁有 **Reset database password**（重設）可用，但重設後舊密碼立即失效；且本輪指令是不重設密碼——是否重設由你另外決定，不要在本輪流程中順手按下去。
   - 在終端機輸入密碼時畫面不會顯示字元，是正常的，輸完按 Enter。
4. 預期看到：連結成功（類似 `Linked to project` 或沒有報錯、回到命令提示字元）。連結資訊會存在專案資料夾裡，之後在這個資料夾執行 `db dump`／`db push` 就知道是指 `chasing-dev`。

**如果 link 報密碼／認證錯誤，先停下，不要連續重試**（多次失敗可能觸發 IP 封禁，報錯會從認證失敗變成連線被拒）。把完整報錯文字原樣交給助理，並確認以下幾點（都不用給出密碼本身）：
- 當時是在 `link`、CLI `db dump`／`db push`、還是手動 `psql`／`pg_dump` 失敗？
- 完整錯誤訊息原文（例如 `password authentication failed`、`Tenant or user not found`、`Connection refused`、`ENOTFOUND`，還是其他？）
- 密碼是否含有 `@ : / ? # % & + =` 或空格這類特殊字元？只需答「有／無」——若走連線字串且未做 URL 百分比編碼，症狀正是密碼錯誤（看起來像密碼錯、實際密碼是對的），這是目前頭號嫌疑。
- 輸入的密碼是從哪裡來的？（建專案時自己設的原始密碼、Dashboard 複製的、還是別處抄的？是否可能與另一專案或 anon／service_role key 混淆？）
- 建專案後是否曾按過 Reset database password？（按過的話原始密碼已失效。）
- 若走手動 `psql`／`pg_dump`：`psql --version` 顯示的版本是多少？

**目前已知 Mac 的密碼驗證尚未通過，link 這步是本輪的阻斷點。2026-12-02 18:04 你已重設資料庫密碼，先前兩組密碼均已失效；請用重設後的新密碼重試第 3–5 步。**

---

## 4. 備份遠端資料庫：`supabase db dump`

> 套用 migration 之前，**一定要先備份**。備份是唯讀操作，不會改遠端任何東西。

### 4.1 用 CLI 備份（待探針裁定，暫不列為首選）

> **順序（P07-02）**：先完成第 3 步 link，再跑探針。理由：(1) `db dump --remote` 須靠 link 記錄才知道目標是哪個專案，未 link 時它不知道要備哪裡；(2) link 的密碼驗證是本輪阻斷點，先卡住先診斷，探針結果才有意義；(3) 探針輸出（pg_dump 指令、報錯）須對照已連結的專案解讀，未 link 的輸出無法判斷；(4) 第 5 步 dry-run 同樣須先 link 成功才能讀遠端 migration 歷史，順序一併適用。

在倉庫資料夾裡執行：

```bash
supabase db dump --remote -f ~/Desktop/chasing-dev-backup-20261202.sql
```

- `--remote`：指遠端 `chasing-dev`（已 `link` 的專案）。**沒有 `--remote` 的話，CLI 預設是備份本機資料庫，不要打錯。**
- `-f` 後面是備份檔要存的位置。這裡存在桌面（`~/Desktop/`），檔名帶日期，方便找。
- 執行時可能會再問一次資料庫密碼（同第 3 步的密碼），讓它互動提示輸入即可。**不要用 `-p` 把密碼寫進指令**（會留在終端機歷史紀錄與處理程序清單裡）；密碼只在互動提示時輸入，**絕不寫進聊天或截圖**。
- ⚠️ **預設備份只有 schema，沒有資料、沒有自訂角色**：依 CLI 官方參考文件，`db dump` 預設不含任何資料與自訂角色，且排除 Supabase 平台管理的 schema（`auth`、`storage` 及擴充功能建立的 schema）。單一檔案只備到 public 等自有 schema 的結構；**不是整庫備份**。要覆蓋資料與角色，須另跑兩個檔案（見下方三檔寫法）。
- ⚠️ **Docker／pg_dump 來源待確認（B-FINAL-05，2026-12-03）**：CLI 官方參考文件寫 `db dump` 是「Runs `pg_dump` in a container」（在容器裡跑 pg_dump）；本指引舊版寫「底層呼叫系統的 pg_dump」、ROLLBACK.md 寫「不需要 Docker」，兩者與官方文件說法衝突，而你的 Mac 沒有 Docker。**真正備份前，先跑一次探針**（看它印出什麼、是否報錯；**是否寫入遠端，未確認，待 Mac 探針**——見第 5 節「dry-run 寫入探針」，先記下 Q4 再跑探針、跑完重查 Q4 比對）：
  ```bash
  supabase db dump --remote --dry-run
  ```
  它會印出實際要執行的 pg_dump 指令（官方說明：Prints the pg_dump script that would be executed）。看輸出、連同是否報錯，一併貼給助理判斷：若它呼叫系統 pg_dump，下面的版本檢查適用；若它要求 Docker，4.1 在你的 Mac 上走不通，改以 4.3 的原生 pg_dump 為主要備份方法，**不要自行安裝 Docker**。
- ⚠️ **pg_dump 版本要求（只在走系統 pg_dump 時適用）**：遠端是 PostgreSQL 17.12，系統 pg_dump 須至少是 17（17.x 或更新；舊於 17 會被拒，報 `aborting because of server version mismatch`）。先跑 `pg_dump --version` 確認，預期為 17.x（使用者 Mac 的自行編譯原生客戶端為 17.12）；若是 16.x，須另行取得 PostgreSQL 17 客戶端，**不得將 Homebrew 或 Docker 作為必須的前置條件**。`db push` 不需要 pg_dump，不受此限制。
- 預期看到：指令跑完、回到命令提示字元，沒有報錯；桌面上出現 `chasing-dev-backup-20261202.sql`。

**三檔寫法（建議，覆蓋角色＋結構＋資料）：**

```bash
supabase db dump --remote -f ~/Desktop/chasing-dev-roles-20261202.sql --role-only
supabase db dump --remote -f ~/Desktop/chasing-dev-schema-20261202.sql
supabase db dump --remote -f ~/Desktop/chasing-dev-data-20261202.sql --data-only --use-copy
```

- `--role-only` 只備角色；預設（schema 檔）只備結構；`--data-only --use-copy` 只備資料（資料檔會含 `auth`／`storage` 的列，含密碼雜湊，視同憑證保管、絕不進倉庫、不外傳）。
- 還原順序：roles → schema → data（見 ROLLBACK.md 第 1.2 節方法 B）。

### 4.2 備份檔怎麼驗證「非空可用」

> 以下檢查**每個備份檔都要做**（三檔寫法的 roles／schema／data 各自檢查；單一檔寫法只檢查那一個檔）。

1. 看檔案大小：在終端機輸入
   ```bash
   ls -lh ~/Desktop/chasing-dev-backup-20261202.sql
   ```
   預期：不是 0 位元組（正常應為幾十 KB 以上，視資料量而定；目前專案幾乎是空庫，幾十 KB 是合理的）。
2. 看開頭幾行：
   ```bash
   head -20 ~/Desktop/chasing-dev-backup-20261202.sql
   ```
   預期：看到 `PostgreSQL database dump` 字樣，以及 `CREATE TABLE` 等內容。**標頭預期分 CLI 與原生檔**：CLI 產生的檔與原生 pg_dump 產生的檔，開頭標頭文字可能不同；標頭不同但檔案非空且下方 grep 數字符合時，先記錄標頭原文交給助理判斷，不要自行認定檔案有問題。
3. 檢查裡面有沒有預期的物件（**三檔寫法請分三個檔各自檢查**）：
   ```bash
   grep -c "CREATE TABLE" ~/Desktop/chasing-dev-schema-20261202.sql
   grep -c "CREATE POLICY" ~/Desktop/chasing-dev-schema-20261202.sql
   grep -c "CREATE ROLE" ~/Desktop/chasing-dev-roles-20261202.sql
   ```
   預期（分兩種情況，不要混淆）：**套用前**備份（本輪就是這種情況，遠端還是空庫），schema 檔的兩個數字都應是 0 或接近 0，這是正常的；**套用後**再備份，預設的 schema 檔應為 `CREATE TABLE` **20 條**（20 張 public 表，0001–0014）、`CREATE POLICY` **31 條**（31 條 public 政策）。⚠️ 舊版此處寫「約 20 條／34 條」是錯的：預設 dump 排除 `storage` schema，`storage.buckets`／`storage.objects` 表與其 4 條政策不會出現在 schema 檔裡；要核對 storage 與資料，須看 `--data-only` 的資料檔（或直接以第 6.3 節的唯讀查詢核對）。角色檔預期：**近空**——空庫時 roles 檔應幾乎沒有 `CREATE ROLE`（只含平台既有角色以外的自訂角色，本輪預期為 0 條自訂角色）；若 roles 檔出現非平台角色的 `CREATE ROLE`，先停下回報，不要視為正常。`supabase_migrations` 是否在備份內**未確認，待 Mac 探針記錄**：以 `grep -c supabase_migrations` 各檔查一次，把數字交給助理，不要自行推測預期值；仍以 Q4 查詢為準。
4. **試還原（本輪套用前至少做一次；三檔順序還原）**：CLI 備份是純 SQL 檔（不是 `-F c` 自訂格式），`pg_restore --list` 對它無效。正確做法是在本機新建一個空庫，按 roles → schema → data 順序試還原，再比對物件數與政策計數：
   ```bash
   createdb chasing_restore_test
   psql -d chasing_restore_test --single-transaction --set ON_ERROR_STOP=1 -f ~/Desktop/chasing-dev-roles-20261202.sql
   psql -d chasing_restore_test --single-transaction --set ON_ERROR_STOP=1 -f ~/Desktop/chasing-dev-schema-20261202.sql
   psql -d chasing_restore_test --single-transaction --set ON_ERROR_STOP=1 -f ~/Desktop/chasing-dev-data-20261202.sql
   psql -d chasing_restore_test -c "select count(*) from pg_tables where schemaname = 'public';"
   psql -d chasing_restore_test -c "select count(*) from pg_policies where schemaname = 'public';"
   ```
   預期：套用前備份還原後 public 表為 0、政策為 0；套用後備份還原後為表 18、政策 30。試還原用的空庫試完即可刪除（`dropdb chasing_restore_test`）。**若本機沒有 PostgreSQL 伺服器（只有客戶端），此步為 BLOCKED**：在停止點註明「試還原 BLOCKED，備份未經還原驗證」，不得寫成「試還原通過」；至少完成上面 1–3 步的檢查，並把 BLOCKED 情況告知助理。
5. **備份檔要留好＋SHA-256 校驗**：不要刪除，至少保留到 migration 套用並驗證完成之後。建議再複製一份到其他位置（例如 iCloud／隨身碟）。**每個備份檔都要做 SHA-256 校驗**：
   ```bash
   shasum -a 256 ~/Desktop/chasing-dev-*.sql > ~/Desktop/chasing-dev-backup-20261202.sha256
   cat ~/Desktop/chasing-dev-backup-20261202.sha256
   ```
   第二份拷貝產生後，以同一份 `.sha256` 清單比對一次（`shasum -a 256 -c ~/Desktop/chasing-dev-backup-20261202.sha256`，預期全部 `OK`）；還原前再驗一次。校驗值連同檔案清單交給助理留檔。

### 4.3 用 pg_dump 備份（目前首選）

> CLI 路徑（4.1）待探針裁定前，**原生 pg_dump 為目前首選備份方法**。若 4.1 探針結果證明 CLI 在你的 Mac 上走得通，兩者擇一即可，不必兩套都跑。

如果你電腦上有裝 PostgreSQL（`psql --version` 有反應）：

```bash
pg_dump "postgresql://postgres@db.arzmicnoslhdjmhpfjqk.supabase.co:5432/postgres?sslmode=verify-full&sslrootcert=<專案 CA 憑證路徑>" -f ~/Desktop/chasing-dev-backup-20261202.sql
```

- 執行時 pg_dump 會互動提示輸入密碼（同第 3 步的密碼），畫面不顯示字元，輸完按 Enter。**絕對不要把密碼寫進指令**：不要寫進連線字串（進 shell 歷史與處理程序清單）、不要寫進 `-p`、不要用 `PGPASSWORD=<密碼> pg_dump …`  inline 寫法（同樣進歷史）。若指令須在腳本裡自動帶密碼，先以互動方式讀入再用後即清：
  ```bash
  read -s PGPASSWORD
  export PGPASSWORD
  pg_dump "postgresql://postgres@db.arzmicnoslhdjmhpfjqk.supabase.co:5432/postgres?sslmode=verify-full&sslrootcert=<專案 CA 憑證路徑>" -f ~/Desktop/chasing-dev-backup-20261202.sql
  unset PGPASSWORD
  ```
  （`read -s` 輸入時不回顯；用完立刻 `unset PGPASSWORD`，不要留在環境變數裡。）
- ⚠️ 密碼含 `@ : / ? # % &` 等特殊字元時，寫進連線字串前須先做 URL 百分比編碼，否則會報密碼錯誤（看起來像密碼錯、實際密碼是對的）；**本指引的寫法根本不把密碼寫進字串**，上面這條只在你自行改用字串寫法時才適用。
- 注意：直連在 Free plan 是 IPv6-only；IPv4-only 網路會連不上（`ENOTFOUND`／超時），那是網路問題、不是密碼錯誤；不穩時改用 4.1 的 CLI 方法（須先通過 4.1 探針）。
- 連線字串以 **Dashboard → Connect 顯示的為準，不要手拼主機名**。下面主機名僅供核對：直連 `db.arzmicnoslhdjmhpfjqk.supabase.co:5432`（用戶 `postgres`）；Session pooler `aws-0-ap-southeast-1.pooler.supabase.com:5432`（用戶 `postgres.arzmicnoslhdjmhpfjqk`，新加坡區 `ap-southeast-1`）。
- TLS：**原生連線一律 `sslmode=verify-full`，不得降為 `sslmode=require`**。`sslmode=require` 只加密、不驗證伺服器憑證，不防中間人，本指引不接受。完整驗證須從 Dashboard 下載專案 CA 憑證（Project Settings → Database → SSL Configuration → Download certificate），再用 `?sslmode=verify-full&sslrootcert=<憑證路徑>`。**Mac 探針須先確認該 CA 下載入口仍存在**：若 Dashboard 上找不到下載入口，先停下回報，不得自行改用 `require`。CLI 路徑（4.1）的 TLS 由 CLI 自行處理，不經此處的連線字串。
- `-F c` 備選寫法（自訂格式整庫單檔，與停止點「4.3 的 `-F c` 整庫檔」對應；還原時用 `pg_restore`）：
  ```bash
  pg_dump -F c "postgresql://postgres@db.arzmicnoslhdjmhpfjqk.supabase.co:5432/postgres?sslmode=verify-full&sslrootcert=<專案 CA 憑證路徑>" -f ~/Desktop/chasing-dev-backup-20261202.dump
  ```
  （同樣互動輸入密碼，不寫進指令；校驗與試還原見第 4.2 節，`-F c` 檔以 `pg_restore -l` 列出內容核對。）
- ⚠️ **pg_dump 版本要求**：遠端是 PostgreSQL 17.12，pg_dump 須至少是 17（17.x 或更新；16.x 備份 17 會被拒，報 `aborting because of server version mismatch`）。先跑 `pg_dump --version` 確認，預期為 17.x（使用者 Mac 的自行編譯原生客戶端為 17.12）；若是 16.x，須另行取得 PostgreSQL 17 客戶端，**不得將 Homebrew 或 Docker 作為必須的前置條件**。雲端 VM 目前只有 pg_dump 16.15，這是雲端備份的第二重阻斷（第一重是出口網路攔截）。
- 備份範圍：原生 `pg_dump`（不加 `--exclude-schema`）會備全部 schema，含 `auth`／`storage`／`supabase_migrations`（migration 歷史表在內）與資料；不含叢集角色（角色須另用 `pg_dumpall --roles-only` 或 4.1 的 `--role-only` 檔補）。還原到本機空庫試還原時，平台角色（如 `supabase_admin`、`authenticator`）不存在會報錯，屬預期雜訊，以 public 表 20 張與行數為準核對。

### 4.4 備份還原演練（已在本機驗證，2026-12-02；0001–0008 範圍的歷史紀錄）

備份方法本身已在本機 stub 測試庫演練通過：`pg_dump` 備份 `chasing_test`（0001–0008 已套用）得 94,330 位元組、含 32 條 CREATE POLICY；還原到新建空庫 `chasing_restore_test` exit 0、0 錯誤；兩庫比對一致（表 16、函數 11、觸發器 16、RLS 政策 28＋4、14 張表開啟 RLS、逐表行數全一致、test_results 72 行全 PASS）。階段 B 後（0001–0012）須以新範圍重演一次再套用。注意：本地 stub 庫沒有 `supabase_migrations.schema_migrations` 表（migration 是用 plain psql 套用的，屬預期）；遠端 push 時 CLI 會自行建立 migration 歷史。**CLI 三檔重演要求**：若備份走 4.1 的 CLI 三檔寫法，重演時須以同樣的三檔（roles → schema → data）順序還原、比對表數與政策計數，不得只重演單一檔就認定備份可用。

### 4.5 套用前設定快照（資料庫之外也要留檔）

> 備份只覆蓋資料庫。Storage bucket 設定與平台設定不在備份檔裡，套用前須另外抄錄一份快照，只記名稱／開關／數字，**不抄金鑰本身**。

1. **Storage bucket 設定（唯讀查詢）**：Dashboard SQL Editor 執行
   ```sql
   select id, name, public, file_size_limit, allowed_mime_types from storage.buckets order by id;
   ```
   把結果（本輪預期：0 列，尚無 bucket）截圖或抄下，交給助理。
2. **平台設定逐頁抄錄清單**（Dashboard 各頁只看、不改，記下當前值）：
   - Project Settings → General：專案名稱、Region（預期 `ap-southeast-1` 新加坡）。
   - Project Settings → Database：Connection pooling 模式、SSL Configuration 狀態。
   - Project Settings → API：Data API 開／關、自動授予 API 權限開／關、自動啟用 RLS 開／關（預期：Data API 開、自動授予關、自動啟用開）。
   - Authentication → Providers：Email 供應商開／關；Authentication → URL Configuration：Site URL、Redirect URLs 清單。
   - Storage → Policies：現有政策清單（本輪預期：無）。
   - Edge Functions：已部署函數清單（本輪預期：無）。
   - Vault／Secrets：**只記「有哪些金鑰名稱存在」，不抄金鑰值**。本輪 Vault 為無操作（P07-01-c）：不新增、不修改任何 Vault 金鑰。
3. 快照交給助理留檔；套用後若設定被改動，以此為準比對。

---

## 5. 預演套用：`supabase db push --remote --dry-run`

> ⚠️ **這一步是「預演」，但是否寫入遠端，未確認，待 Mac 探針**（P07-09-a）。舊版寫「不會真的改遠端資料庫」是未經證實的說法，不得再照抄。看到結果後先停下來，把輸出貼給助理，等確認後再執行真正的套用。**千萬不要自己把 `--dry-run` 拿掉直接跑。**

在倉庫資料夾裡執行：

```bash
supabase db push --remote --dry-run
```

**特別注意**：`db push` 預設目標是**本機**資料庫，`--remote` 才是遠端。兩個旗標都要有，缺一不可。執行時可能再問資料庫密碼。

### 預期看到（算通過）

- 列出將要套用的 migration，檔名應為以下 14 個（依序；SHA 見本文件開頭；**D-7／M-02 未定**：0013／0014 是否同批首次套用，留待部署決策——若 0013／0014 另批，dry-run 預期為以下前 12 個）：
  ```
  20261202000001_init_profiles_preferences
  20261202000002_user_collections
  20261202000003_posts_conversations
  20261202000004_claims_reviews_reports
  20261202000005_notifications_audit
  20261202000006_storage_avatars
  20261202000007_api_grants
  20261202000008_account_deletion
  20261202000009_audit_pseudonym
  20261202000010_account_deletion_jobs
  20261202000011_log_retention
  20261202000012_favorite_snapshots
  20261202000013_pair_limit_reviews_pause
  20261202000014_sec09_service_role_context_snapshot_timezone
  ```
- 沒有 `ERROR`／`error` 字樣；輸出列出將套用的 migration 且未實際執行（實際結尾措辭以 CLI 顯示為準；`--help` 原文為「Print the migrations that would be applied, but don't actually apply them」，不要只認字眼）。
- 注意：dry-run 是否寫入遠端**未確認，待 Mac 探針**（見下方「dry-run 寫入探針」）；它仍須連遠端讀取 `supabase_migrations.schema_migrations` 來比對哪些 migration 待套用；它需要先 `link` 成功，link 卡住時 dry-run 也跑不起來。
- dry-run 的輸出除了 migration，也可能列出自訂角色（`supabase/roles.sql`）與 seed 檔——本專案本地副本沒有這兩個設定，預期只列 14 個 migration（同批；0013／0014 另批時為 12 個）；若出現角色／seed 項目，先停下核對，不要視為正常。
- dry-run 的限制：它只比對 migration 歷史、列出待套用者，**不執行 SQL，因此 migration 內的語法錯誤不會在 dry-run 暴露**，只能在真正套用時才會報錯；dry-run 通過不等於套用一定成功。
- 真正套用時（`supabase db push --remote`，須等批准後才跑）：CLI 會先列出要做的事（migration、自訂角色、seed 檔、Vault 密鑰）並**問一次確認**；確切措辭與預設答案**未獲 `--help` 證實，待 Mac 探針記錄**（舊版寫「預設為 No」無 `--help` 依據，已更正）；只有明確回答 yes 才會執行。**本輪 Vault 為無操作**：不新增、不修改任何 Vault 金鑰；若確認提示列出 Vault 項目，先停下回報。
- link 連線方式待探針確認：`link` 是否預設走 6543 Transaction pooler、是否須加 `--skip-pooler` 改走直連，`--help` 未明寫；跑 link 時把完整輸出交給助理記錄。**探針記錄要求**：任何探針／dry-run 的報錯，先完整記錄原文再判斷；token 權限範圍不足的報錯（如提及 `database_write` 等 scope）不要誤判為密碼錯誤——先把原文交給助理。
- 探針／dry-run 輸出貼給助理前，**先自行遮蔽檢查**：輸出中若出現密碼、access token、service_role key、含密碼的連線字串等內容，刪掉再貼；只貼指令輸出與報錯本身。

### 看到以下情況要停下

- ❌ 報錯提到 `password`／`authentication failed`：密碼錯了。重新確認 Dashboard 的資料庫密碼，不要連續試太多次。
- ❌ 報錯提到 `migration history`／`remote migration versions`／`found X migrations` 數字不是 12：遠端 migration 歷史與本地檔案對不上。**停下，把完整輸出貼給助理。**
- ❌ 列出的 migration 不是上面 14 個（同批；0013／0014 另批時為前 12 個）（多了、少了、或檔名不同）：**停下，把完整輸出貼給助理。**
- ❌ 任何 `ERROR`：**停下，把完整輸出貼給助理。**

### dry-run 寫入探針（首次執行 dry-run 時必做，P07-09）

`db push --dry-run` 與 `db dump --remote --dry-run` 是否寫入遠端（migration metadata 或其他），**未確認，不得假設為唯讀**。首次執行任一 dry-run 時，先做以下比對：

1. 執行 dry-run **之前**，先在 Dashboard SQL Editor 跑 Q4（`select version, name from supabase_migrations.schema_migrations order by version;`），記下結果（本輪預期：0 列，或該表不存在）。
2. 執行 dry-run。
3. 執行 dry-run **之後**，重跑 Q4 比對；同時重查 Q1（public 表數）。
4. 兩次 Q4 一致、Q1 表數無變，方可認定本次 dry-run 無寫入；**Q4 多出任何列、或 Q1 表數有變，立即停下回報**，不要繼續跑第二次 dry-run 或真正套用。

### 預演通過之後

- 把整段輸出複製給助理，等助理確認，再由助理給你真正的套用指令（`supabase db push --remote`，不加 `--dry-run`）。
- 套用完成後，助理會再給你驗證步驟（檢查遠端 schema、RLS 等），到時再一起做。

### 正式部署前停止點（dry-run 後停下，逐項打勾才放行）

- [ ] 備份已完成：roles／schema／data 三檔（或 4.3 的 `-F c` 整庫檔）皆已產生、非空、grep 數字符合第 4.2 節預期、SHA-256 校驗已做且第二份拷貝比對一致，且已複製一份離開 Supabase 平台（第二份拷貝）。
- [ ] 試還原狀態已註明：已通過，或 **BLOCKED（備份未經還原驗證）**——BLOCKED 時不得寫成「試還原通過」。
- [ ] Q1–Q6 唯讀核查結果已交助理，確認遠端為空庫（見第 6 節）。
- [ ] dry-run 輸出列出 14 個 migration（同批；0013／0014 另批時為 12 個）（檔名與第 5 節清單一致）、無 `ERROR`、無角色／seed 項目；dry-run 寫入探針已做（Q4 前後一致、Q1 表數無變）。
- [ ] **預檢基準有效**：本指引鎖定的 HEAD（V02-SEC-09 推送後重新鎖定的 HEAD）、migration 0001–0014 與本地檔案 SHA 一致；舊基準（`0b92fa7a`／0001–0013）已失效；若期間任何 migration 檔案被修改，基準即失效，須重新鎖定後再執行（見文件開頭「預檢基準鎖定規則」）。
- [ ] **未經批准未在 Dashboard 執行 migration**：本輪未以 Dashboard SQL Editor 手動套用任何 migration（見下方「備選」段落）。
- [ ] **未執行真正套用**：`supabase db push --remote`（不加 `--dry-run`）必須等助理確認 dry-run、且使用者正式批准後才跑；批准前不要跑、不要加 `--yes`。
- [ ] 批准後執行真正套用時，留意 CLI 的一次確認提示（確切措辭與預設答案以探針記錄為準），確認目標是 `chasing-dev`（`arzmicnoslhdjmhpfjqk`）才回答 yes。

### 備選：Dashboard SQL Editor（須同等批准，禁止擅自手動套用）

**CLI 預演跑不起來時，先停下回報，不得自行改走 Dashboard。** Dashboard 手動套用繞過 CLI 的全部安全控制（無 migration 歷史比對、無 dry-run、無確認提示），與 CLI 套用**須同等批准**；未經批准擅自在 Dashboard 執行 migration，一律視為違規操作。

經批准改走 Dashboard 後：依序貼上 `supabase/migrations/` 內 0001 至 0014 的完整內容、每檔 Run 一次（順序不可亂；任一檔報錯即停下；**D-7／M-02 未定**：0013／0014 是否同批，待部署決策）。套用前同樣先備份（見第 4 節）。**經 Dashboard 套用後，絕對不要再跑 `db push`**：CLI 會認定 14 個 migration 皆未套用（Dashboard 不寫 `supabase_migrations` 歷史表），重跑只會報錯；後續修正一律以前向修復 migration、經同一批准流程執行（見 ROLLBACK.md 第 4.1 節第 5 條）。

### 雲端路徑為什麼走不通（2026-12-02 核實，補充說明）

- 雲端 VM 有 Supabase CLI 3.5.0，psql／pg_dump 16.15 亦已用 apt 裝好（`/usr/bin/psql`、`/usr/bin/pg_dump`；VM 更換後重裝約需 10 分鐘，因 apt 出口頻寬很慢，不可假設工具還在）。
- 但有兩個阻斷，使備份與 dry-run 目前無法在雲端執行：
  1. **無合規的密碼輸入途徑**：Secure Vault 的值無法讀回；API key／OAuth 流程不接受用戶名＋密碼。因此資料庫密碼無法合規地交給雲端 shell。
  2. **VM 出口政策擋下直連 Postgres TCP**：5432（databases）與 6543（other_tcp）皆為 Deny；`psql`／`pg_dump`／`supabase db push|dump --remote` 的連線會在交握前被擋掉。經 HTTP CONNECT 隧道可通（真實 TLS 有效），但 psql／CLI 原生不支援 CONNECT 代理，須另架本機 TCP 轉發（如 socat／proxytunnel），或改在你的 Mac 上執行，或將設定改為允許。
- 因此 link／備份／dry-run 仍須由你在自己的 Mac 終端機親自輸入密碼執行；雲端只做不需密碼的前置工作（文件、核對、預演清單）。
- **主對話實測（2026-12-02 06:29，決定性）**：雲端出口網路攔截 Postgres 連線——直連 5432 與 pooler 6543 的 SSL 交涉都收到非 TLS 回應（pg_dump：`received invalid response to SSL negotiation`；openssl：`wrong version number`），兩端皆然；HTTPS 443 正常（api.supabase.com 回 401，未授權但連通）。雲端 CLI 未登入，`supabase link` 在問密碼前就因缺少 access token 而失敗（`Access token not provided`）。第二組密碼從未到達驗證階段（連線在認證前就斷了），不能說它對或錯；即使有 token，CLI 的 db 指令仍需走被攔截的 Postgres 連線，雲端依然無法執行遠端備份與真正 dry-run。**禁止繞過攔截（隧道、降級 TLS 皆不准）。**
- **雲端獨立複驗（2026-12-02 06:31，無憑證）**：openssl s_client 兩端皆 `wrong version number`（無憑證、只讀 5 位元組）；TCP 5432／6543 皆可連通（攔截在 TLS 層，不在 TCP 層）；curl api.supabase.com 回 401；無憑證 pg_dump（stdin 已關閉）同樣報 `received invalid response to SSL negotiation: m`、未產生備份檔——證實失敗發生在認證前，與密碼無關。Auth 健康 200（GoTrue v2.199.0）、profiles 探針仍回 404 PGRST205，遠端仍為空庫、migration 未套用，Q1–Q6 結果仍然有效。雲端 pg_dump 為 16.15，遠端 PostgreSQL 17.12——即使連線通了，pg_dump 16 也會因版本不匹配而拒絕備份 PG 17 伺服器（第二重阻斷）。
- 更正一項舊說法：先前稱「雲端 TCP 連通 OK、pooler TLS Verify return code 0」是假象——當時是被出口代理攔截後回的政策拒絕文字，沒有憑證時 `Verify return code: 0` 是空洞的，從未連上 Supabase。經 CONNECT 隧道重驗後兩端真實 TLS 皆有效（TLS 1.3，憑證 SAN 與主機相符；Supabase 用私有 CA，系統預設 CA 商店驗證會失敗，屬預期；要做 `verify-full` 須從 Dashboard 下載根憑證，見第 4.3 節）。
- 連線參數更正：**6543 是 Transaction 模式 pooler，不是 Session pooler**；Session 模式 pooler 是同主機的 5432。migration／pg_dump 應走直連 5432（或 Session pooler 5432），不要走 6543。

---

## 6. 套用前唯讀核查（Dashboard SQL Editor，全部 SELECT）

> 正式套用**尚未批准**（見 HANDOFF.md；先前「原則上已批准」的說法已失效，不得據此執行）。套用前仍須先以唯讀查詢核實遠端 schema、資料量、Auth 使用者及 migration 歷史。**不以 profiles API 404 作為空資料庫的唯一證據。**

### 6.1 已由公開探針證實（2026-12-02，以 publishable key 探測）

- `GET /auth/v1/health`（帶 apikey）：**200**，GoTrue v2.199.0，Auth 服務正常。
- 20 張預期表（profiles、user_preferences、user_follows、user_favorites、user_events、user_fanclubs、posts、conversations、messages、claim_codes、reviews、reports、notifications、audit_log、audit_hmac_key_registry、account_deletion_jobs、retention_exceptions、retention_cleanup_runs、event_context_aliases、venue_timezones）經 Data API 逐一查詢：**全部回 404 PGRST205**（表不在 schema cache 中），無例外。（2026-12-02 第四批探測時範圍為 14 張；階段 B 後預期表為 18 張，SEC-09 後為 20 張，套用前須按 20 張重探。）
- `GET /storage/v1/bucket`：**200，空陣列 `[]`**，沒有任何 Storage bucket，avatars bucket 不存在。

**未證實、不可提前宣稱：** 上述結果只證明「Data API 看不到這些表」，不等於已證實資料庫為空（例如表可能建在別的 schema、PostgREST schema cache 未重新載入）。Auth 使用者數、migration 歷史、Storage 物件數也不是公開探針能看到的。**在得到 6.2 的管理端查詢結果之前，不宣稱資料庫已證實為空。**

### 6.2 管理端查詢（Dashboard SQL Editor 執行，全部唯讀）

**執行步驟（一步一步，請按順序做）：**

1. 用瀏覽器打開 Supabase Dashboard，登入後，在左邊專案列表點進 **chasing-dev** 專案。
2. 在 Dashboard **左側選單**找到並點 **SQL Editor**。
3. 點 **New query**（新增查詢），會出現一個空白的編輯框。
4. 把下面「一次貼上用的完整 SQL」**整段複製、貼進編輯框**。不要只貼其中一條，也不要自己改字。
5. 點 **Run**（執行）按鈕（或按 `Cmd + Enter`）。
6. 等畫面下方出現結果表格。每一條查詢的結果會分開顯示。
7. 把每一條查詢的結果**截圖**，或把數字／行數抄下來，交給助理核對。

**看到什麼要停下（出現以下任何一種，先停，不要繼續，不要自己再跑別的 SQL）：**

- 出現紅色錯誤訊息（例如 `permission denied`、`relation does not exist` 以外的錯誤），先截圖停下。
- 任何一張預期表顯示 **有行數（n_live_tup 不是 0）**、或 `auth.users` 計數 **不是 0**、或 `schema_migrations` 出現 **任何一筆 migration 記錄**、或 Storage 出現 **任何 bucket／物件**——先停下，把截圖交給助理，這表示遠端並非空庫，須先查明再決定下一步。
- 要求輸入密碼、service_role key 或其他憑證的畫面：不要輸入，直接停下。

**預期看到什麼（空庫時）：** Q1 回 0 列；Q2 回 0 列；Q3 回 `0`；Q4 回 0 列；Q5 的 buckets 回 0 列、objects 計數回 `0`；Q6 回 0 列。全部 0 即與公開探針一致，可證實為空庫。

**一次貼上用的完整 SQL（Q1–Q6，全部 SELECT，無寫入）：**

```sql
-- Q1：public schema 下的表清單
SELECT table_name
FROM information_schema.tables
WHERE table_schema = 'public'
  AND table_type = 'BASE TABLE'
ORDER BY table_name;

-- Q2：各表大概行數（pg_stat_user_tables）
SELECT schemaname, relname AS table_name, n_live_tup AS approx_rows
FROM pg_stat_user_tables
WHERE schemaname = 'public'
ORDER BY relname;

-- Q3：Auth 使用者計數
SELECT count(*) AS auth_users_count
FROM auth.users;

-- Q4：migration 歷史
SELECT version, name
FROM supabase_migrations.schema_migrations
ORDER BY version;

-- Q5：Storage buckets 與物件計數
SELECT id, name, public
FROM storage.buckets
ORDER BY id;

SELECT count(*) AS storage_objects_count
FROM storage.objects;

-- Q6（輔助）：確認 public schema 下是否還有其他物件（檢視／序列等，僅供核對）
SELECT table_name, table_type
FROM information_schema.tables
WHERE table_schema = 'public'
ORDER BY table_name;
```

**逐條說明：**

| 查詢 | 用途 | 預期回傳（空庫時） |
|---|---|---|
| Q1 `information_schema.tables` | 列出 public schema 下所有實體表，核實 20 張預期表是否真的不存在 | **0 列** |
| Q2 `pg_stat_user_tables`（`n_live_tup`） | 各表大概行數，核實即使表存在、裡面是否真的沒有資料 | **0 列** |
| Q3 `select count(*) from auth.users` | Auth 註冊使用者總數 | **1 列，值為 `0`** |
| Q4 `supabase_migrations.schema_migrations` | 已套用的 migration 歷史，核實 0001–0014 是否已套用 | **0 列** |
| Q5 `storage.buckets`＋`storage.objects` 計數 | Storage bucket 與物件數 | buckets **0 列**；objects **值為 `0`** |
| Q6（輔助）`information_schema.tables` | 補充核對 public schema 下是否還有檢視或其他物件 | **0 列** |

**注意事項：**

- Q2 的 `n_live_tup` 是統計估算值，不是精確計數；用來判斷「有／沒有資料」已足夠。
- Q4 若報 `relation "supabase_migrations.schema_migrations" does not exist`，請截圖停下——這本身也是一條資訊（表示該專案尚未建立 migration 記錄表），不要自行改寫查詢。補充：新專案在首次 `db push` 前本來就沒有這張表（CLI 首次套用時才建立），所以這個報錯與「零 migration 已套用」是一致的；仍先停下回報，由助理確認後再繼續，不要自行認定沒問題。

### 6.3 套用後 Q1–Q6 預期結果（0001–0014 套用完成後，同一組查詢重跑一次；**D-7／M-02 未定**：0013／0014 另批時，本節預期先按 0001–0012 核對，0013 套用後再按 13 檔、0014 套用後再按 14 檔重核）

> 預期值與 V02-SEC-09 完整重建實測一致（PostgreSQL 17.12，見 `dbtest/stage-b/sec09/sec09-regression-results.md` §7 及 TEST_PLAN.md T-REV-22 SEC-09 更新；舊輪次的 4／5／8／9／15／16／17 等數字全部作廢，不得照抄）。

| 查詢 | 套用後預期 |
|---|---|
| Q1 | **20 列**：account_deletion_jobs、audit_hmac_key_registry、audit_log、claim_codes、conversations、event_context_aliases、messages、notifications、posts、profiles、reports、retention_cleanup_runs、retention_exceptions、reviews、user_events、user_fanclubs、user_favorites、user_follows、user_preferences、venue_timezones |
| Q2 | **20 列**，每列 `approx_rows` 皆為 `0`（剛套用、尚無資料；`n_live_tup` 為估算值，0 即表示無資料；`venue_timezones` 雖有 31 列種子，但該表不在 `pg_stat_user_tables` 的使用者表統計口徑內時以 Q1 為準——若其出現在 Q2 且行數為 31，屬種子寫入，正常） |
| Q3 | **1 列，值為 `0`**（尚無 Auth 使用者） |
| Q4 | **14 列**（同批），版本依序 `20261202000001`～`20261202000014`，名稱依序 init_profiles_preferences、user_collections、posts_conversations、claims_reviews_reports、notifications_audit、storage_avatars、api_grants、account_deletion、audit_pseudonym、account_deletion_jobs、log_retention、favorite_snapshots、pair_limit_reviews_pause、sec09_service_role_context_snapshot_timezone（0013／0014 另批時先為 12 列，0013 套用後再為 13 列，0014 套用後再為 14 列） |
| Q5 | buckets **1 列**（`avatars`，`public=true`）；objects 計數 **`0`** |
| Q6 | **21 列**，其中 20 列為 `BASE TABLE`、1 列（`v_context_key_audit`）為 `VIEW`（0014 新增唯讀視圖，僅 service_role 可讀） |

**套用後物件總數交叉核對（Dashboard SQL Editor，唯讀；與 ROLLBACK.md 第 5.1／5.1a 節一致）：**

```sql
select count(*) from pg_policies where schemaname = 'public';              -- 預期 31
select count(*) from pg_policies where schemaname = 'storage' and tablename = 'objects'; -- 預期 4
select count(distinct trigger_name) from information_schema.triggers where trigger_schema = 'public'; -- 預期 63
select count(*) from information_schema.triggers where trigger_schema = 'public';       -- 預期 92
select count(*) from pg_proc p join pg_namespace n on n.oid = p.pronamespace where n.nspname = 'public'; -- 預期 50
select count(*) from pg_proc p join pg_namespace n on n.oid = p.pronamespace where n.nspname = 'public' and p.prosecdef; -- 預期 20
select count(*) from pg_indexes where schemaname = 'public';               -- 預期 56
select count(*) from information_schema.table_constraints where constraint_type = 'FOREIGN KEY' and table_schema = 'public'; -- 預期 29
select count(*) from pg_tables where schemaname = 'public' and rowsecurity; -- 預期 20（RLS 全開）
```

任一數字不符，先停下、把結果交給助理，不要標記為通過。
- 若 Q3 報 `permission denied for schema auth`：這是權限問題，不是空庫證據，請截圖停下，改由助理另行確認查詢方式。
- 本查詢包**不含任何寫入**：執行後遠端專案狀態不變，可重複執行核對。

---

## 7. 套用後驗證清單（批准後執行，本輪不執行）

見 HANDOFF.md「遠端套用後驗證清單」：核對 20 張表、索引、函數、觸發器及 RLS；驗證 avatars bucket、512 KB 限制及圖片格式限制；以匿名角色及兩個獨立普通測試帳號進行越權讀寫測試；驗證私人資料隔離、訊息欄位保護及並行訊息上限；以真實 Auth、Data API、Storage 驗證 stub 無法覆蓋的行為；更新 T-V02-01 至 T-V02-13 的實際狀態。不得因 migration 套用成功而將未執行測試標記為 PASS。

**階段 B 新增的套用後唯讀核查（Dashboard SQL Editor 執行）：**

- **R-85 SECURITY DEFINER 清單核查**：`select proname from pg_proc p join pg_namespace n on n.oid = p.pronamespace where n.nspname = 'public' and p.prosecdef order by 1;` 預期恰為 20 個：advance_deletion_job、anonymize_user、avatar_paths_for_user、backfill_favorite_snapshots、backfill_favorite_snapshots_v2、cleanup_audit_logs、guard_conversation_context_daily_limit、guard_conversation_daily_limit、guard_message_limit、guard_post_daily_limit、guard_report_daily_limit、handle_new_user、is_user_deletion_in_progress、list_orphan_avatar_prefixes、log_retention_exception_change、mark_avatar_manual_cleaned、mark_legacy_snapshot_times、mask_contact_on_write、relink_post_event、start_deletion_job。
- **覆核上限 365 天核查**：以管理員身份經 Data API 新增一筆 `retention_exceptions`，`review_due_at` 設為建立日＋366 天應被拒；設為建立日＋365 天內應成功（見 TEST_PLAN.md rereview2-b04 遠端項目）。
- **0011 F-RV-06 鎖定邏輯核查**：同上，經 Data API 指定未來的 `created_at` 應成功但被覆寫為 `now()`；UPDATE `created_at` 應明確被拒。
- **F-18 管理員流程驗證**：依 ARCHITECTURE.md「管理員設定」為測試帳號設 app_metadata `is_admin=true`，再以該帳號 JWT 驗證 reports UPDATE（改 status）與 audit_log SELECT 放行、非管理員被拒；驗證後可移除測試帳號的管理員標誌。
- **觸發器停用權限核查**：確認 Data API 角色無法停用／刪除 `retention_exceptions` 上的觸發器（本機 service_role 為資料庫擁有者，無法證明此點，須以真實 Supabase 角色驗證）。

**第 5 輪審查新增的套用後唯讀核查（F-15、V-01、V-03，Dashboard SQL Editor 執行）：**

- **F-15 bucket 設定核查**：`select id, public, file_size_limit, allowed_mime_types from storage.buckets where id = 'avatars';` 預期 `public=true`、`file_size_limit=524288`、`allowed_mime_types={image/jpeg,image/png,image/webp}`。不符時（0006 的 `ON CONFLICT DO NOTHING` 會靜默沿用已存在的不同設定）：`update storage.buckets set public = true, file_size_limit = 524288, allowed_mime_types = array['image/jpeg','image/png','image/webp'] where id = 'avatars';`
- **V-01 storage.buckets 政策核查**（決定 F-07 是否實際可利用）：`select policyname, cmd, roles from pg_policies where schemaname='storage' and tablename='buckets';` 若存在 authenticated 的 INSERT 政策，F-07 即為實際可利用；若無，F-07 降為縱深防禦。
- **V-03 預設授權核查**：`select * from pg_default_acl;` 確認 defaclrole 為 postgres 且覆蓋 public／storage（0007 的 `alter default privileges` 未寫 `FOR ROLE`，只對執行該語句的角色新建的物件生效）。
- **F-08 入口封閉核查**（V02-SEC-06，2026-12-02 已批准）：authenticated 對 messages 表無直接 SELECT；以 publishable key 直接查詢 messages.body 不可得。

**V02-SEC-09 新增的套用後唯讀核查（Dashboard SQL Editor 執行，皆 NOT RUN）：**

- **SR-API-01～04（service_role 豁免經真實 PostgREST）**：以 service_role key 經 Data API 建對話，核實豁免是否生效（日計數／未結束檢查是否跳過）＋稽核列是否寫入（含 `actor_role`／`detail`）；首次管理員代發前實證（見 `sec09/01-servicerole-design.md` L380–381、L430–433）。本地 stub 模擬不能代替。
- **A5 D-5 遠端時區核查**：`SHOW timezone;`／`select current_setting('timezone');` 及 PG 版本；預期時區為 UTC（若非 UTC，0014 的雙重 `AT TIME ZONE 'UTC'` 錨定仍使日邊界正確，但須記錄實測值回報）。
- **0014 物件核查**：`event_context_aliases`、`venue_timezones`（31 列種子）存在且 RLS 皆開；`v_context_key_audit` 僅 service_role 可讀（anon／authenticated 零權限）；`venue_timezones_select_all` 政策存在。
- **S09SNAP-20**：兩路徑一致，待 A03 Edge Function `sync-favorite-snapshots`，本輪 NOT RUN。

## 8. 套用後回填步驟（套用完成後執行，service_role）

> 8.1（B01）與 8.2（B05）互不依賴，順序可換；8.3（0013）只在已有對話列的庫上執行，首次套用為 no-op；8.4（0014 回填 v2）只在已有收藏的庫上執行，首次套用為手動觸發；下面按編號先後列出。

### 8.1 回填 audit_log 假名（0009 套用後一次性執行）

> **金鑰與版本必須與刪除一致，否則同一帳號分裂為兩個假名。資料庫會強制檢查，違規即拒絕執行。**

1. 取出金鑰：使用與 `anonymize_user` 刪除流程同一把 HMAC 金鑰（存放於 Supabase Vault 或 Edge Function Secrets `AUDIT_HMAC_KEY`，二選一；絕不寫進程式碼、文件或聊天）。
2. 確認版本：回填的版本號必須等於 `audit_log` 既有假名所用的最新版本（「當前版本」）。查詢方式（Dashboard SQL Editor，唯讀）：
   ```sql
   select max(greatest(coalesce(actor_pseudonym_key_version, 0),
                       coalesce(target_pseudonym_key_version, 0))) as current_version
   from public.audit_log;
   ```
   若結果為空（尚無任何假名列，即 0009 套用後、首次刪除前），用當前金鑰的版本（首次部署為 `1`）。
3. 執行回填（Dashboard SQL Editor 或 Edge Function，service_role）：
   ```sql
   select public.backfill_audit_pseudonyms('<金鑰>', <版本>);
   ```
   回傳 `{"actor_rows": N, "target_rows": M, "key_version": <版本>}`。重跑應為 `0／0`（冪等）。
   ⚠️ 以 Dashboard SQL Editor 執行時，金鑰會以明文出現在該次查詢語句中（Dashboard 查詢歷史可見）；**Dashboard 查詢歷史無法由使用者抹除**，執行後不要截圖該查詢、不要把語句貼到聊天。若已有 Edge Function 可走，優先走 Edge Function。
4. 若執行被拒：
   - `HMAC 金鑰與版本不符：版本 vN 已登記為另一把金鑰`——你用的金鑰不是該版本登記的金鑰。請改用刪除時同一把金鑰重試；**絕對不要**換一把金鑰硬執行，否則同一帳號分裂為兩個假名。
   - `回填金鑰版本須與 audit_log 既有假名版本一致：當前版本為 vN`——請以 vN 的金鑰重試。
   - 任一校驗失敗，整次回填回滾，不留半筆狀態；修正金鑰／版本後可直接重跑。
5. 輪換金鑰時：新金鑰必須用**新版本號**部署（例如 v1 → v2），舊金鑰須與新金鑰並存保管至舊假名不再需要追溯為止（舊假名無法由新金鑰算出）。輪換後如需回填輪換前遺留的原始列，請以**當前版本**的金鑰執行（見第 2 步查詢）。
6. 核查（回填後，唯讀）：
   ```sql
   -- 應皆為 0：原始 UUID 連結已清
   select count(*) from public.audit_log where actor_id is not null;
   select count(*) from public.audit_log where target_type = 'user' and target_id is not null;
   -- 登記表應有且僅有各版本一筆指紋（指紋為 sha256 前 16 位 hex，非金鑰明文）
   select key_version, key_fingerprint, seen_count from public.audit_hmac_key_registry order by key_version;
   ```

### 8.2 回填收藏快照（0012 套用後手動觸發一次）

> **首次套用時預期為 no-op**：套用前遠端為空庫、尚無任何收藏，`filled` 應為 0、`errors` 應為 0；仍可執行一次驗證函數可用。真正的回填發生在已有收藏之後（0012 加欄後、舊收藏的快照欄為空時），屆時再以當時的收藏數核對。傳入的 JSON 為**合併後的 `data/events.json` 的 events 陣列**（含 Berriz 自動條目，共 148 筆；不是僅人工檔 147 筆）——A3 §9 D-09(a) 更正：舊版「當前活動 JSON」說法已明確為合併檔；呼叫改為 v2（見 §8.4），舊函數已標記棄用。欄位：title／star／date／time／location／city／address／ticket_url／tags。

1. 套用 0012 後，以 service_role 執行一次 `backfill_favorite_snapshots(jsonb)`，傳入當前活動 JSON（來源欄位：title／star／date／time／location／city／address／ticket_url／tags）。只授權 service_role，普通使用者不得呼叫。**0014 套用後改呼叫 v2**（見 §8.4；舊函數已標記棄用，停用與否待決策 D-PEND-05）。
2. 回傳含 filled／errors 計數；title 缺失／空白者計入 errors、不計 filled、不寫入。核對 filled＋errors 數與現有收藏數一致。
3. 重跑安全：已有值的快照欄位不覆蓋（欄位粒度、首次為準）；`snapshot_taken_at` 回填時改寫為收藏列的 `created_at`。

### 8.3 回填對話情境鍵（0013 套用時，已有對話列的庫才須執行）

> **首次套用時預期為 no-op**：0013 首次套用時遠端為空庫、尚無任何對話列，
> `context_key NOT NULL` 可直接收緊，無須回填。以下步驟只在 0013 日後
> 套用在**已有對話列**的庫上時執行（0013 檔頭 L22–24 與 L230–232 亦載明）。

1. 套用 0013 前，先以 service_role 執行回填：按當下 `posts.event_id` 派生
   舊列的 `context_key`——已連結活動者為 `'evt:' || event_id`，未連結者
   為 `'standalone:' || post_id`。
2. 回填完成、核對全部對話列的 `context_key` 皆非 NULL 後，再收緊
   `ALTER TABLE public.conversations ALTER COLUMN context_key SET NOT NULL`；
   未回填即收緊會失敗（NOT NULL 違反）。
3. 回填不溯及計數：回填只補鍵值，不重算歷史額度；管理員事後改
   `posts.event_id` 亦不溯及已建立對話的 `context_key`（見 `sec08/01-context-model.md` §4.2）。

### 8.4 回填收藏快照 v2（0014 套用後手動觸發，取代 §8.2 的 v1 呼叫）

> **首次套用時預期為 no-op**：套用前遠端為空庫、尚無任何收藏，`filled` 應為 0；仍可執行一次驗證函數可用。`mark_legacy_snapshot_times()` 於 0014 文末自動呼叫一次（只標示 `assumed_kst`／`Asia/Seoul`、不改數值、冪等），不須手動執行。A03 Edge Function `sync-favorite-snapshots` 尚未實作（S09SNAP-20 NOT RUN），首次回填為手動觸發。

1. 套用 0014 後，以 service_role 執行一次 `backfill_favorite_snapshots_v2(jsonb)`，傳入**合併後的 `data/events.json` 的 events 陣列**（含 Berriz 自動條目；欄位：title／star／date／time／location／city／address／ticket_url／tags）。只授權 service_role，普通使用者不得呼叫。
2. 回傳含 filled／filled_exact／removed／errors 計數；title 缺失／空白者計入 errors、不計 filled、不寫入。核對 filled＋errors 數與現有收藏數一致。重跑安全：已有值的快照欄位不覆蓋（欄位粒度、首次為準）；重跑預期 filled=0、removed 重計、errors 不變。
3. 核查（回填後，唯讀）：`snapshot_time_precision` 為 NULL 者應只剩 0014 前已建立的 legacy 列（須以 §8.4 第 1 步的標示規則核對）；`precision='exact'` 的列可用於排序／提醒／倒數，其餘只顯示 `snapshot_date_text`（見 `V02-SEC-09-UI-CONTRACT.md` §3）。

---

## 指令速查表

| 步驟 | 指令 |
|---|---|
| 查版本 | `supabase --version` |
| 登入 | `supabase login` |
| 連結專案 | `supabase link --project-ref arzmicnoslhdjmhpfjqk` |
| 備份遠端（先跑探針，見第 4.1 節；原生 pg_dump 為目前首選，見第 4.3 節） | `supabase db dump --remote --dry-run`（探針，看 pg_dump 怎麼跑） |
| 備份遠端 | `supabase db dump --remote -f ~/Desktop/chasing-dev-backup-20261202.sql` |
| 預演套用（是否寫入未確認，先做 dry-run 寫入探針，見第 5 節） | `supabase db push --remote --dry-run` |
| 真正套用（須等助理確認＋使用者正式批准後才跑；會再問一次確認，措辭與預設答案以探針記錄為準） | `supabase db push --remote` |
| 登出 | `supabase logout` |

## 憑證安全提醒（再說一次）

- access token、資料庫密碼、service_role key：只留在你自己的電腦，只在終端機／Dashboard 裡輸入，**絕不貼到聊天、不截圖、不經任何通訊軟體傳送**。
- 唯一可以公開的是 **publishable key**（anon key），那是公開金鑰。
- 任何一步卡住：把終端機的完整報錯文字複製給助理，不要自己亂試。

# CHASING V0.2 測試環境 README（PostgreSQL 17 本機隔離測試庫）

> 本文件記錄 V0.2 本機資料庫測試環境的組成與重建方式。
> 只覆蓋**本機隔離測試**；遠端 Supabase 專案（chasing-dev）的套用流程見
> `supabase/REMOTE_APPLY.md`，測試計畫見 `branch/TEST_PLAN.md`。
> 本文件為新增文件（V02-SEC-06），不改動既有 branch 文件。

## 1. 環境組成

| 項目 | 值 |
| --- | --- |
| PostgreSQL server | **17.12**（PGDG apt 倉庫，`postgresql-17` 17.12-1.pgdg24.04+1；與遠端 17.12 同版） |
| PostgreSQL client（psql／pg_dump） | **17.12**（與 server 同版） |
| 叢集資料目錄 | `/var/lib/postgresql/testdata`（postgres 使用者擁有） |
| Port | **5433**（避開其他工作線的 5434；套件預設叢集用 5432，見 §5） |
| Socket 目錄 | `/tmp`（`PGHOST=/tmp`，與舊版 `rebuild.sh` 相同） |
| 監聽 | 僅 Unix socket，不開 TCP（`listen_addresses=''`） |
| 資料庫 | `chasing_test`（owner：`service_role`） |
| 角色 | `postgres`（超級使用者）、`tester`、`service_role`（bypassrls）、`anon`、`authenticated` |
| 認證 | 本機 socket 走 trust（僅供隔離測試用，**不使用任何真實密碼**） |
| Migration | `supabase/migrations/` 0001–0008（本地副本；重建後須核對 8/8 與分支一致才可使用） |
| 測試 harness | `dbtest/`（`rebuild-pg17.sh`、`00-setup.sql`、`02a`／`02b`、`03`／`03b`／`03c`、`04-concurrency.sh`、`05`、`06`、`07`） |

## 2. 重建步驟（一鍵）

```bash
bash ~/workspace/dev/chasing/v0.2/dbtest/rebuild-pg17.sh
```

腳本會依序：檢查 PG17 是否安裝 → 叢集不存在就 `initdb`、存在就沿用 →
啟動叢集 → 預建角色 → 重建 `chasing_test` → 套用 0001–0008 →
跑基線套件（RLS／授權／S0／S2／並行）→ 印出 `test_results` 全表與統計。

- 只重建資料庫、不跑基線：`bash dbtest/rebuild-pg17.sh --db-only`
- 再次重建：直接重跑同一腳本即可（會 `drop database` 後重建；叢集沿用）。
- VM 更換後：PostgreSQL server 會隨 VM 消失（apt 安裝不保留），須先重裝
  server 再跑腳本。安裝步驟（PGDG，apt 出口很慢，約需 10 分鐘以上）：

```bash
apt-get update -o Acquire::Languages=none
apt-get install -y curl ca-certificates gnupg
curl -fsSL https://www.postgresql.org/media/keys/ACCC4CF8.asc \
  | gpg --dearmor -o /usr/share/keyrings/postgresql.gpg
echo "deb [signed-by=/usr/share/keyrings/postgresql.gpg] https://apt.postgresql.org/pub/repos/apt $(lsb_release -cs)-pgdg main" \
  > /etc/apt/sources.list.d/pgdg.list
apt-get update -o Acquire::Languages=none
apt-get install -y postgresql-17
psql --version   # 應為 17.x
pg_dump --version
```

## 3. 啟動／停止命令

```bash
# 啟動測試叢集（port 5433，socket /tmp）
su postgres -c "/usr/lib/postgresql/17/bin/pg_ctl -D /var/lib/postgresql/testdata \
  -o \"-c listen_addresses='' -c port=5433 -c unix_socket_directories='/tmp'\" \
  -l /tmp/pg17-test.log start"

# 狀態
su postgres -c "/usr/lib/postgresql/17/bin/pg_ctl -D /var/lib/postgresql/testdata status"

# 停止
su postgres -c "/usr/lib/postgresql/17/bin/pg_ctl -D /var/lib/postgresql/testdata stop"

# 連線測試
PGHOST=/tmp PGPORT=5433 psql -d chasing_test -U service_role -c "select version();"
```

注意：PostgreSQL 伺服器不可用 root 執行，`initdb`／`pg_ctl` 一律以
`postgres` 系統使用者執行；`psql` 客戶端則以各測試角色連線。

## 4. 基線結果（本輪實測，PG 17）

> 以下數字以 `public.test_results` 表或腳本輸出為準；先前 PG16 基線僅供對照，
> 不得冒充為本輪結果。

| 套件 | 預期 | 本輪實測（2026-12-02，PG 17.12） |
| --- | --- | --- |
| RLS（03＋03c，R-01～R-55） | 54 項 | **54 PASS／0 FAIL／共 54 項**（含 R-46b；R-10／R-17 本就不存在於 03 腳本） |
| 授權（05，G-01～G-09） | 9 項 | **9 PASS／0 FAIL／共 9 項** |
| S0 帳號刪除（06，S0-00～S0-08） | 9 項 | **9 PASS／0 FAIL／共 9 項** |
| S2 回歸（07，R-56～R-70） | 15 項 | **15 PASS／0 FAIL／共 15 項**（含 R-65：F-01 修正版 UPDATE 擋 `contact_revealed_at` 已驗證） |
| 並行上限（04-concurrency.sh，C3） | 上限 10 條、第二會話被拒 | **通過**：測試前 9 條，會話1 exit=0、會話2 exit=1（`每人每會話最多 10 條訊息`），測試後 10 條 |
| 合計 | 87 項＋並行 | **87／87 PASS**（`test_results` 全表 87 列皆 PASS；重跑腳本第二次結果完全一致） |

證據：`dbtest/baseline-pg17-20261202.log`（首次完整重建＋基線輸出全文）；
即時核對：`PGHOST=/tmp PGPORT=5433 psql -d chasing_test -U service_role -c "select status, count(*) from public.test_results group by status;"`。
Migration 0001–0008 在新環境依序套用全數成功（日誌無 ERROR；並行測試那行
`ERROR: 每人每會話最多 10 條訊息` 是預期的守衛拒絕）。
分支核對：`git ls-remote` 實測 main `c8bc2b1`、v0.2-accounts-sync `bbf62d0b`，
與任務起點一致；migration 本地副本 7/8 與 `remote-run/` 副本位元組一致，
0003 差異正是已記錄的 F-01 修正（blob `ca5d8e55…7688` 與 HANDOFF 記錄一致）。

## 5. 與真實 Supabase 的差異（本機 stub 的覆蓋邊界）

本機測試用 `dbtest/00-setup.sql` 的 stub schema 模擬 Supabase 專屬物件，
以下**未被本機測試覆蓋**，須留待遠端套用後驗證（見 `branch/TEST_PLAN.md`）：

- **真實 JWT**：本機以 session 變數 `app.current_user`／`app.is_admin`／
  `app.role` 模擬 `auth.uid()`／`auth.jwt()`；GoTrue 簽發、驗證、過期、
  刷新等真實行為未覆蓋。
- **真實 Storage**：本機只有 `storage.buckets`／`storage.objects` 兩張空殼表；
  上傳、簽名 URL、MIME／大小限制等未覆蓋。
- **Realtime**：未覆蓋。
- **PostgREST／Data API 行為**：本機直接以 SQL 連線驗證 RLS；API 層的
  角色切換、錯誤碼（如 PGRST205）須在遠端驗證。
- **版本差異**：本機 PG 17.12；遠端 Supabase 為 PostgreSQL 17.12——
  大版本與小版本皆一致，無版本差異（PGDG 候選版即 17.12-1.pgdg24.04+1）。

## 6. 已知限制

- **VM 更換會清除 apt 安裝**：PostgreSQL 17 server 須重裝（約 10 分鐘以上），
  測試叢集資料目錄亦會消失；重建請照 §2。`psql`／`pg_dump` 客戶端同樣會消失。
- **套件預設叢集**：`apt install postgresql-17` 會建立並啟動一個預設叢集
  （port 5432，`/var/lib/postgresql/17/main`）。它與測試叢集無關；
  為省記憶體可停用（`pg_ctlcluster 17 main stop`），不影響測試。
- **瀏覽器測試環境 BLOCKED（本輪實測）**：無頭 Chrome 本體仍在
  （`/opt/meta-chromium/chrome`，157.0.8103.81），但直接啟動即報錯
  `Hatch WebGL domain policy is required for browser startup`（須加
  `--hatch-webgl-allowed-domains-file`＋`--hatch-webgl-allowed-domains-sha256`，
  政策檔已隨 VM 更換消失，做法見 `browser-test-results.md` 第 22 行）；
  puppeteer-core 25.19.0 與測試腳本 `test-a06.js`／`test-a0601b.js` 所在的
  `/tmp/pptr-test/` 已消失，全機亦無 `node_modules`／puppeteer-core。
  瀏覽器測試（T-A06-01／02／04）改由修復工作者用其他驗證方式進行，
  本輪不重裝整套瀏覽器測試。離線 Node 模擬測試 `round3/offline-test.js`
  仍在（不需瀏覽器）。
- **工作區不是 git checkout**：本機 `~/workspace/dev/chasing/v0.2/` 沒有 `.git`，
  無法以 `git rev-parse` 核對分支 HEAD；本輪改以唯讀 `git ls-remote` 核對
  （main `c8bc2b1`、v0.2-accounts-sync `bbf62d0b`，與任務起點一致），
  migration 一致性改以 `git hash-object` blob SHA 核對（0003 應為
  `ca5d8e55…7688` 的 F-01 修正版；其餘 7 檔應與 `remote-run/supabase/migrations/`
  的副本一致；本輪實測：7/8 一致，0003 差異正是 F-01 修正，blob 相符）。
- **記憶體**：本 VM 約 8GB，測試叢集用預設設定即可；勿同時啟用預設叢集與
  其他重型工作。

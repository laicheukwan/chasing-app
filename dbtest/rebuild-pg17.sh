#!/bin/bash
# CHASING V0.2 本地測試庫重建（PostgreSQL 17，port 5433，socket /tmp）
# 一鍵重建隔離測試叢集並跑完整基線套件；VM 更換後照此腳本即可重建。
#
# 用法：
#   bash rebuild-pg17.sh            # 完整重建＋跑基線（預設）
#   bash rebuild-pg17.sh --db-only  # 只重建資料庫（叢集已存在時），不跑基線
#
# 前置條件：
#   1. 已安裝 PostgreSQL 17 server（PGDG apt 倉庫）：
#        apt-get install -y postgresql-17
#      若 /usr/lib/postgresql/17/bin/initdb 不存在，本腳本會停下並印出安裝指引。
#   2. 以 root 執行（或能 sudo 到 postgres 使用者）。PostgreSQL 伺服器不可
#      以 root 身份執行，故 initdb／pg_ctl 一律以 postgres 系統使用者執行。
#
# 環境組成：
#   - 叢集資料目錄：/var/lib/postgresql/testdata（postgres 使用者擁有）
#   - port：5433（避開其他工作線的 5434；預設 5432 留給套件預設叢集）
#   - socket 目錄：/tmp（與舊版 rebuild.sh 相同，PGHOST=/tmp）
#   - 資料庫：chasing_test（owner：service_role）
#   - 角色：postgres（超級使用者）、tester、service_role（bypassrls）、
#           anon、authenticated（Supabase API 角色替身）
#   - 監聽：僅 Unix socket，不開 TCP（listen_addresses=''），測試庫不對外。
#
# 流程：建角色 → 建庫 → stub schema（00-setup.sql）→ migrations 0001–0008
#       → 授權（00b）→ 使用者＋結果表（02a）→ 夾具（02b）→ 儲存管理（03b）
#       → RLS 測試（03，tester）→ 管理員對照（03c）→ 授權檢查（05）
#       → S0 帳號刪除（06，service_role）→ S2 回歸（07，tester）
#       → 第 6 輪回歸（08-round6-tests.sql，tester／service_role／authenticated／anon）
#       → 第 6 輪第二輪回歸（09-round6b-tests.sql，F-21～F-24／N-01／N-02）
#       → 第 6 輪第三輪回歸（10-round6c-tests.sql，F-25）
#       → 並行上限（04-concurrency.sh）
# 結束時印出 test_results 全表與各套件 PASS／FAIL 統計。
#
# 注意：本腳本不改 migration 內容、不碰遠端資料庫、不使用任何密碼
# （本機 socket 走 trust 認證，僅供隔離測試用）。
set -e
export PGHOST=/tmp PGPORT=5433
export PATH="/usr/lib/postgresql/17/bin:$PATH"

PG_BIN=/usr/lib/postgresql/17/bin
DATA=/var/lib/postgresql/testdata
DB=chasing_test
D="$(cd "$(dirname "$0")" && pwd)"
DB_ONLY=0
[ "${1:-}" = "--db-only" ] && DB_ONLY=1

# ---------- 0. 安裝檢查 ----------
if [ ! -x "$PG_BIN/initdb" ] || [ ! -x "$PG_BIN/pg_ctl" ]; then
  echo "錯誤：找不到 PostgreSQL 17 server（$PG_BIN/initdb 不存在）。"
  echo "請先安裝（PGDG apt 倉庫，約需 10 分鐘，apt 出口很慢請耐心等）："
  echo "  apt-get update -o Acquire::Languages=none"
  echo "  apt-get install -y curl ca-certificates gnupg"
  echo "  curl -fsSL https://www.postgresql.org/media/keys/ACCC4CF8.asc | gpg --dearmor -o /usr/share/keyrings/postgresql.gpg"
  echo "  echo 'deb [signed-by=/usr/share/keyrings/postgresql.gpg] https://apt.postgresql.org/pub/repos/apt \$(lsb_release -cs)-pgdg main' > /etc/apt/sources.list.d/pgdg.list"
  echo "  apt-get update -o Acquire::Languages=none"
  echo "  apt-get install -y postgresql-17"
  echo "裝好後再跑本腳本；它會自行 initdb 並啟動測試叢集。"
  exit 1
fi
echo "== PostgreSQL 版本：$(psql --version)／$(pg_dump --version)"

# ---------- 1. 叢集：不存在就 initdb，存在就直接用 ----------
if [ ! -f "$DATA/PG_VERSION" ]; then
  echo "== initdb 新叢集：$DATA"
  mkdir -p /var/lib/postgresql
  chown postgres:postgres /var/lib/postgresql
  su postgres -c "'$PG_BIN/initdb' -D '$DATA' -E UTF8"
  # 只走 Unix socket，不開 TCP；port 5433
  su postgres -c "'$PG_BIN/pg_ctl' -D '$DATA' -o \"-c listen_addresses='' -c port=5433 -c unix_socket_directories='/tmp'\" -l /tmp/pg17-test.log start"
  echo "== 叢集已建立並啟動（log：/tmp/pg17-test.log）"
else
  echo "== 叢集已存在：$DATA（PG $(cat "$DATA/PG_VERSION")）"
  if ! su postgres -c "'$PG_BIN/pg_ctl' -D '$DATA' status" >/dev/null 2>&1; then
    echo "== 叢集未啟動，正在啟動…"
    su postgres -c "'$PG_BIN/pg_ctl' -D '$DATA' -o \"-c listen_addresses='' -c port=5433 -c unix_socket_directories='/tmp'\" -l /tmp/pg17-test.log start"
  else
    echo "== 叢集已在執行中"
  fi
fi

# 等待就緒
for i in $(seq 1 30); do
  if psql -d postgres -U postgres -At -c "select 1;" >/dev/null 2>&1; then break; fi
  sleep 1
done
psql -d postgres -U postgres -At -c "select version();" | sed 's/^/== 伺服器：/'

# ---------- 2. 角色（全新叢集首次跑須先預建，否則 00-setup／rebuild 報錯） ----------
psql -v ON_ERROR_STOP=1 -d postgres -U postgres <<'SQL'
do $$
begin
  if not exists (select 1 from pg_roles where rolname = 'tester') then
    create role tester login nosuperuser nocreatedb nocreaterole;
  end if;
  if not exists (select 1 from pg_roles where rolname = 'service_role') then
    create role service_role login nosuperuser nocreatedb nocreaterole bypassrls;
  end if;
  if not exists (select 1 from pg_roles where rolname = 'anon') then
    create role anon login nosuperuser nocreatedb nocreaterole;
  end if;
  if not exists (select 1 from pg_roles where rolname = 'authenticated') then
    create role authenticated login nosuperuser nocreatedb nocreaterole;
  end if;
end
$$;
SQL
echo "== 角色就緒：tester／service_role／anon／authenticated"

# ---------- 3. 建庫 ----------
psql -v ON_ERROR_STOP=1 -d postgres -U postgres -c "drop database if exists $DB;" -c "create database $DB;" -c "alter database $DB owner to service_role;"
echo "== 資料庫 $DB 已重建（owner：service_role）"

# ---------- 4. stub schema → migrations → 授權 → 使用者 → 夾具 ----------
psql -v ON_ERROR_STOP=1 -d $DB -U service_role -f "$D/00-setup.sql"
for m in "$D"/../supabase/migrations/*.sql; do
  echo "== 套用 $(basename "$m")"
  psql -v ON_ERROR_STOP=1 -d $DB -U service_role -f "$m"
done
psql -v ON_ERROR_STOP=1 -d $DB -U service_role -f "$D/00b-grants.sql"
psql -v ON_ERROR_STOP=1 -d $DB -U service_role -f "$D/02a-users.sql"
psql -v ON_ERROR_STOP=1 -d $DB -U service_role -f "$D/02b-fixtures.sql"
psql -v ON_ERROR_STOP=1 -d $DB -U service_role -f "$D/03b-storage-admin.sql"

# ---------- 5. 基線套件 ----------
if [ "$DB_ONLY" = "1" ]; then
  echo "== --db-only：跳過基線套件"
  exit 0
fi
psql -v ON_ERROR_STOP=1 -d $DB -U tester -f "$D/03-rls-tests.sql"
psql -v ON_ERROR_STOP=1 -d $DB -U service_role -f "$D/03c-admin-check.sql"
psql -v ON_ERROR_STOP=1 -d $DB -U service_role -f "$D/05-grant-check.sql"
psql -v ON_ERROR_STOP=1 -d $DB -U service_role -f "$D/06-s0-tests.sql"
psql -v ON_ERROR_STOP=1 -d $DB -U tester -f "$D/07-s2-tests.sql"
psql -v ON_ERROR_STOP=1 -d $DB -U tester -f "$D/08-round6-tests.sql"
psql -v ON_ERROR_STOP=1 -d $DB -U tester -f "$D/09-round6b-tests.sql"
psql -v ON_ERROR_STOP=1 -d $DB -U tester -f "$D/10-round6c-tests.sql"
bash "$D/04-concurrency.sh" || echo "警告：並行測試回傳非 0（見上方結論行）"

# ---------- 6. 統計 ----------
echo "== 測試結果（test_results 全表）"
psql -d $DB -U service_role -c "select test_id, status, detail from public.test_results order by test_id;"
echo "== 各套件統計"
psql -d $DB -U service_role -At -c "
select 'RLS 03+03c (R-01~R-55): ' || count(*) filter (where status='PASS') || ' PASS / ' || count(*) filter (where status='FAIL') || ' FAIL / 共 ' || count(*) || ' 項'
from public.test_results where test_id ~ '^R-([0-4][0-9]|5[0-5])$' or test_id = 'R-46b';
select '授權 05 (G-01~G-09): ' || count(*) filter (where status='PASS') || ' PASS / ' || count(*) filter (where status='FAIL') || ' FAIL / 共 ' || count(*) || ' 項'
from public.test_results where test_id like 'G-%' and test_id < 'G-10';
select 'S0 06 (S0-00~S0-08): ' || count(*) filter (where status='PASS') || ' PASS / ' || count(*) filter (where status='FAIL') || ' FAIL / 共 ' || count(*) || ' 項'
from public.test_results where test_id like 'S0-%';
select 'S2 07 (R-56~R-70): ' || count(*) filter (where status='PASS') || ' PASS / ' || count(*) filter (where status='FAIL') || ' FAIL / 共 ' || count(*) || ' 項'
from public.test_results where test_id like 'R-%' and test_id >= 'R-56' and test_id < 'R-71';
select '第 6 輪 08 (R-71~R-85): ' || count(*) filter (where status='PASS') || ' PASS / ' || count(*) filter (where status='FAIL') || ' FAIL / 共 ' || count(*) || ' 項'
from public.test_results where test_id like 'R-%' and test_id >= 'R-71' and test_id <= 'R-85';
select '第 6 輪 08 (G-10~G-14): ' || count(*) filter (where status='PASS') || ' PASS / ' || count(*) filter (where status='FAIL') || ' FAIL / 共 ' || count(*) || ' 項'
from public.test_results where test_id like 'G-1%' and test_id <= 'G-14';
select '第 6 輪第二輪 09 (R-86~R-90): ' || count(*) filter (where status='PASS') || ' PASS / ' || count(*) filter (where status='FAIL') || ' FAIL / 共 ' || count(*) || ' 項'
from public.test_results where test_id like 'R-%' and test_id >= 'R-86' and test_id <= 'R-90';
select '第 6 輪第二輪 09 (G-15~G-16): ' || count(*) filter (where status='PASS') || ' PASS / ' || count(*) filter (where status='FAIL') || ' FAIL / 共 ' || count(*) || ' 項'
from public.test_results where test_id like 'G-1%' and test_id >= 'G-15';
select '第 6 輪第三輪 10 (R-91~R-102): ' || count(*) filter (where status='PASS') || ' PASS / ' || count(*) filter (where status='FAIL') || ' FAIL / 共 ' || count(*) || ' 項'
from public.test_results where test_id ~ '^R-(9[1-9]|10[0-2])$';
"
echo "== 完成。停止叢集：su postgres -c \"/usr/lib/postgresql/17/bin/pg_ctl -D /var/lib/postgresql/testdata stop\""

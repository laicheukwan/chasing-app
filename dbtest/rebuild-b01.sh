#!/bin/bash
# CHASING V0.2 階段 B — B01 隔離測試庫重建（PostgreSQL 17，port 5433，socket /tmp）
# 用途：B01 專用，不動共用庫 chasing_test（絕不跑 dbtest/rebuild-pg17.sh）。
# 資料庫：chasing_test_b01（owner：service_role）；測試檔以 sed 複本執行，
# 複本只把 chasing_test 換成 chasing_test_b01，原檔不動。
#
# 流程：叢集檢查／啟動 → 角色 → 建庫 → stub（00-setup）→ migrations 0001–0009
#       → 授權（00b）→ 使用者＋結果表（02a）→ 夾具（02b）→ 儲存管理（03b）
#       → 基線回歸（03、03c、05、06、07、08、09、10）→ 並行（04）
#       → B01 新測試（12-b01-tests.sql）→ 印出 B01 結果與各套件統計。
#
# 用法：bash dbtest/rebuild-b01.sh
# 注意：本機 socket 走 trust 認證，僅供隔離測試用，不使用任何真實密碼；
# 測試金鑰一律為 'test-only-key'（僅供測試，見 12-b01-tests.sql）。
set -e
export PGHOST=/tmp PGPORT=5433
export PATH="/usr/lib/postgresql/17/bin:$PATH"

PG_BIN=/usr/lib/postgresql/17/bin
DATA=/var/lib/postgresql/testdata
DB=chasing_test_b01
D="$(cd "$(dirname "$0")" && pwd)"
TMPD=/tmp/b01
mkdir -p "$TMPD/sql"

# ---------- 0. 安裝檢查 ----------
if [ ! -x "$PG_BIN/initdb" ] || [ ! -x "$PG_BIN/pg_ctl" ]; then
  echo "錯誤：找不到 PostgreSQL 17 server（$PG_BIN/initdb 不存在）。請先安裝 postgresql-17。"
  exit 1
fi
echo "== PostgreSQL 版本：$(psql --version)／$(pg_dump --version)"

# ---------- 1. 叢集：不存在就 initdb，存在就直接用（與 rebuild-pg17.sh 相同叢集） ----------
if [ ! -f "$DATA/PG_VERSION" ]; then
  echo "== initdb 新叢集：$DATA"
  mkdir -p /var/lib/postgresql
  chown postgres:postgres /var/lib/postgresql
  su postgres -c "'$PG_BIN/initdb' -D '$DATA' -E UTF8"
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

for i in $(seq 1 30); do
  if psql -d postgres -U postgres -At -c "select 1;" >/dev/null 2>&1; then break; fi
  sleep 1
done
psql -d postgres -U postgres -At -c "select version();" | sed 's/^/== 伺服器：/'

# ---------- 2. 角色（與 rebuild-pg17.sh 相同） ----------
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

# ---------- 3. 建庫（只動 chasing_test_b01，不動 chasing_test） ----------
psql -v ON_ERROR_STOP=1 -d postgres -U postgres -c "drop database if exists $DB;" -c "create database $DB;" -c "alter database $DB owner to service_role;"
echo "== 資料庫 $DB 已重建（owner：service_role）"

# ---------- 4. 測試檔複本：把 chasing_test 換成 chasing_test_b01（原檔不動） ----------
for f in 00-setup.sql 02b-fixtures.sql 03-rls-tests.sql 03c-admin-check.sql 05-grant-check.sql 06-s0-tests.sql 07-s2-tests.sql 08-round6-tests.sql 09-round6b-tests.sql 10-round6c-tests.sql; do
  sed "s/chasing_test/$DB/g" "$D/$f" > "$TMPD/sql/$f"
done
sed "s/chasing_test/$DB/g" "$D/04-concurrency.sh" > "$TMPD/04-concurrency-b01.sh"
chmod +x "$TMPD/04-concurrency-b01.sh"
echo "== 測試檔複本已產生於 $TMPD/sql（DB 名已換為 $DB）"

# ---------- 5. stub → migrations 0001–0009 → 授權 → 使用者 → 夾具 ----------
# 注意：只套用 0001–0009（B01 範圍）。目錄內若有其他平行工作線的
# migration（0010＋，如 S0-L5／S0-L6／F-17），一律不套用——它們是
# 其他任務進行中的檔案，套用會污染 B01 的基線（實測：0010–0012 新增
# SECURITY DEFINER 函數，會使 08 回歸 R-85 的「恰為核准的 4 個」斷言失敗；
# 該失敗屬平行工作線範圍，見 b01-results.md，不在本檔處理）。
psql -v ON_ERROR_STOP=1 -d $DB -U service_role -f "$TMPD/sql/00-setup.sql"
for n in 000001 000002 000003 000004 000005 000006 000007 000008 000009; do
  # 注意：glob 不可在變數賦值右側展開（賦值不做路徑展開），故直接寫在 for 述句中。
  for m in "$D"/../supabase/migrations/20261202${n}*.sql; do
    echo "== 套用 $(basename "$m")"
    psql -v ON_ERROR_STOP=1 -d $DB -U service_role -f "$m"
  done
done
psql -v ON_ERROR_STOP=1 -d $DB -U service_role -f "$D/00b-grants.sql"
psql -v ON_ERROR_STOP=1 -d $DB -U service_role -f "$D/02a-users.sql"
psql -v ON_ERROR_STOP=1 -d $DB -U service_role -f "$TMPD/sql/02b-fixtures.sql"
psql -v ON_ERROR_STOP=1 -d $DB -U service_role -f "$D/03b-storage-admin.sql"

# ---------- 6. 基線回歸（受影響套件） ----------
psql -v ON_ERROR_STOP=1 -d $DB -U tester -f "$TMPD/sql/03-rls-tests.sql"
psql -v ON_ERROR_STOP=1 -d $DB -U service_role -f "$TMPD/sql/03c-admin-check.sql"
psql -v ON_ERROR_STOP=1 -d $DB -U service_role -f "$TMPD/sql/05-grant-check.sql"
psql -v ON_ERROR_STOP=1 -d $DB -U tester -f "$TMPD/sql/06-s0-tests.sql"
psql -v ON_ERROR_STOP=1 -d $DB -U tester -f "$TMPD/sql/07-s2-tests.sql"
psql -v ON_ERROR_STOP=1 -d $DB -U tester -f "$TMPD/sql/08-round6-tests.sql"
psql -v ON_ERROR_STOP=1 -d $DB -U tester -f "$TMPD/sql/09-round6b-tests.sql"
psql -v ON_ERROR_STOP=1 -d $DB -U tester -f "$TMPD/sql/10-round6c-tests.sql"
bash "$TMPD/04-concurrency-b01.sh" || echo "警告：並行測試回傳非 0（見上方結論行）"

# ---------- 7. B01 新測試 ----------
psql -v ON_ERROR_STOP=1 -d $DB -U service_role -f "$D/12-b01-tests.sql"

# ---------- 8. 統計 ----------
echo "== B01 測試結果"
psql -d $DB -U service_role -c "select test_id, status, detail from public.test_results where test_id like 'B01-%' order by test_id;"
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
select 'B01 12 (B01-01~B01-10): ' || count(*) filter (where status='PASS') || ' PASS / ' || count(*) filter (where status='FAIL') || ' FAIL / 共 ' || count(*) || ' 項'
from public.test_results where test_id like 'B01-%';
"
echo "== 完成。資料庫：$DB（隔離庫，不影響 chasing_test）"

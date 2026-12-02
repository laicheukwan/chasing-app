#!/bin/bash
# B04 隔離測試庫建置（V02-SEC-06 階段 B，S0-L6）
# 用途：在共用叢集（port 5433）上建自己的庫 chasing_test_b04，
# 照 rebuild-pg17.sh 的流程（00-setup → migrations 0001–0008＋0011
# → 00b → 02a → 02b → 03b），但絕不跑 rebuild-pg17.sh（它會重建
# 共用的 chasing_test 庫），也不碰遠端資料庫。
# 測試檔內的 \c chasing_test 以 sed 換成自己的庫名，寫入 /tmp/b04/
# 的副本執行，原檔一律不動。
# 用法：bash dbtest/stage-b/b04-setup.sh [--db-only]
#   --db-only：只建庫＋套用 migration／夾具，不跑基線套件。
set -e
export PGHOST=/tmp PGPORT=5433
D="$(cd "$(dirname "$0")/.." && pwd)"
M="$(cd "$D/../supabase/migrations" && pwd)"
# 可參數化：B04_DB（預設 chasing_test_b04）、B04_INCLUDE_0011（預設 1；
# 對照庫設 0，只套用 0001–0008，用以證明 0011 未造成回歸）。
DB="${B04_DB:-chasing_test_b04}"
INCLUDE_0011="${B04_INCLUDE_0011:-1}"
TMP=/tmp/b04
DB_ONLY=0
[ "${1:-}" = "--db-only" ] && DB_ONLY=1
mkdir -p "$TMP"

# ---------- 轉換副本（原檔不動） ----------
for f in 00-setup.sql 00b-grants.sql 02a-users.sql 02b-fixtures.sql 03b-storage-admin.sql \
         03-rls-tests.sql 03c-admin-check.sql 05-grant-check.sql 06-s0-tests.sql \
         07-s2-tests.sql 08-round6-tests.sql 09-round6b-tests.sql 10-round6c-tests.sql; do
  sed "s/chasing_test/$DB/g" "$D/$f" > "$TMP/$f"
done
echo "== 轉換副本完成：$TMP（庫名：$DB）"

# ---------- 建庫 ----------
psql -v ON_ERROR_STOP=1 -d postgres -U postgres \
  -c "drop database if exists $DB;" \
  -c "create database $DB;" \
  -c "alter database $DB owner to service_role;"
echo "== 資料庫 $DB 已重建（owner：service_role）"

# ---------- stub → migrations 0001–0008＋0011 → 授權 → 使用者 → 夾具 ----------
# 注意：只套用 0001–0008＋0011（任務範圍）。工作目錄另有平行工作線的
# migration（0009 S0-L3、0010 S0-L5、0012 F-17），不屬於 B04，不套用、
# 不改動。0010 曾以 glob 誤套用，導致 02b 夾具失敗（其
# guard_deletion_in_progress 的 CASE 在 parse 時解析了多表欄位，
# 任何一表觸發皆報「record new has no field」——已記入 b04-results.md
#「其他任務範圍的發現」，不由 B04 修復）。
psql -v ON_ERROR_STOP=1 -d $DB -U service_role -f "$TMP/00-setup.sql"
# 注意：bash 在變數賦值時不做 glob 展開，故版本號放 for 列表、
# 路徑 glob 放內層 for 列表（該處會正常展開）；不可寫成 m="$M"/…_*.sql。
# 0011 只在 B04_INCLUDE_0011=1 時套用（對照庫設 0）。
MIGS="000001 000002 000003 000004 000005 000006 000007 000008"
[ "$INCLUDE_0011" = "1" ] && MIGS="$MIGS 000011"
for n in $MIGS; do
  for m in "$M"/20261202${n}_*.sql; do
    echo "== 套用 $(basename "$m")"
    psql -v ON_ERROR_STOP=1 -d $DB -U service_role -f "$m"
  done
done
psql -v ON_ERROR_STOP=1 -d $DB -U service_role -f "$TMP/00b-grants.sql"
psql -v ON_ERROR_STOP=1 -d $DB -U service_role -f "$TMP/02a-users.sql"
psql -v ON_ERROR_STOP=1 -d $DB -U service_role -f "$TMP/02b-fixtures.sql"
psql -v ON_ERROR_STOP=1 -d $DB -U service_role -f "$TMP/03b-storage-admin.sql"

if [ "$DB_ONLY" = "1" ]; then
  echo "== --db-only：跳過基線套件"
  exit 0
fi

# ---------- 基線套件（04 並行不跑：04-concurrency.sh 寫死共用的 chasing_test） ----------
# 注意：各套件逐一跑、記錄 exit code，不因某一套件中斷而停下（06 會因
# 缺 0009 的三參數 anonymize_user 在 S0-05 中斷，見 b04-results.md）。
# set -e 下 psql 失敗即停，故此處以 || 承接。
run_suite() {
  local name="$1"; shift
  echo "== 套件 $name：開始（詳細輸出見 /tmp/b04-suites.log）"
  if "$@" >> /tmp/b04-suites.log 2>&1; then
    echo "== 套件 $name：exit=0"
  else
    echo "== 套件 $name：exit=$?（部分斷言可能已寫入 test_results，見 /tmp/b04-suites.log）"
  fi
}
: > /tmp/b04-suites.log
run_suite "03-rls" psql -v ON_ERROR_STOP=1 -d $DB -U tester -f "$TMP/03-rls-tests.sql"
run_suite "03c-admin" psql -v ON_ERROR_STOP=1 -d $DB -U service_role -f "$TMP/03c-admin-check.sql"
run_suite "05-grants" psql -v ON_ERROR_STOP=1 -d $DB -U service_role -f "$TMP/05-grant-check.sql"
run_suite "06-s0" psql -v ON_ERROR_STOP=1 -d $DB -U service_role -f "$TMP/06-s0-tests.sql"
run_suite "07-s2" psql -v ON_ERROR_STOP=1 -d $DB -U tester -f "$TMP/07-s2-tests.sql"
run_suite "08-round6" psql -v ON_ERROR_STOP=1 -d $DB -U tester -f "$TMP/08-round6-tests.sql"
run_suite "09-round6b" psql -v ON_ERROR_STOP=1 -d $DB -U tester -f "$TMP/09-round6b-tests.sql"
run_suite "10-round6c" psql -v ON_ERROR_STOP=1 -d $DB -U tester -f "$TMP/10-round6c-tests.sql"

# ---------- 統計 ----------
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
echo "== 完成。B04 測試：psql -v ON_ERROR_STOP=1 -d $DB -U service_role -f $D/14-b04-tests.sql"

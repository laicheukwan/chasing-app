#!/bin/bash
# Final QA 探針：13 號套件（B02）單獨跑全新隔離庫，不跑 11／12。
# 目的：證明 B-FINAL-01 修復後，13 不依賴 11／12 建立或刪除的任何資料。
# 用法：bash dbtest/stage-b/finalqa/probe-standalone-13.sh
# 庫：chasing_test_review13（每次重建）；日誌：finalqa/review-standalone-13.log
# 前置：PostgreSQL 17 叢集在執行（port 5433，socket /tmp），角色已建。
set -u
export PGHOST=/tmp PGPORT=5433
export PATH="/usr/lib/postgresql/17/bin:$PATH"
D="$(cd "$(dirname "$0")/../.." && pwd)"
QA="$D/stage-b/finalqa"
DB=chasing_test_review13
LOG="$QA/review-standalone-13.log"
RUN="$QA/review-probe13-run"
mkdir -p "$RUN"

exec > >(tee "$LOG") 2>&1
echo "== 探針：13 單獨跑全新庫 $DB（不跑 11／12）"
echo "== 開始：$(date -u '+%Y-%m-%d %H:%M:%S UTC')"
echo "== 13 檔 SHA：$(git hash-object "$D/13-b02-tests.sql")"

sed -e 's/chasing_test_b07/__FINALDB__/g' \
    -e 's/chasing_test_f23/__FINALDB__/g' \
    -e 's/chasing_test_b01/__FINALDB__/g' \
    -e 's/chasing_test_b02/__FINALDB__/g' \
    -e 's/chasing_test_b04/__FINALDB__/g' \
    -e 's/chasing_test/__FINALDB__/g' \
    -e "s/__FINALDB__/$DB/g" \
    "$D/00-setup.sql" > "$RUN/00-setup.sql"
sed -e 's/chasing_test_b07/__FINALDB__/g' \
    -e 's/chasing_test_f23/__FINALDB__/g' \
    -e 's/chasing_test_b01/__FINALDB__/g' \
    -e 's/chasing_test_b02/__FINALDB__/g' \
    -e 's/chasing_test_b04/__FINALDB__/g' \
    -e 's/chasing_test/__FINALDB__/g' \
    -e "s/__FINALDB__/$DB/g" \
    "$D/02b-fixtures.sql" > "$RUN/02b-fixtures.sql"
sed -e 's/chasing_test_b07/__FINALDB__/g' \
    -e 's/chasing_test_f23/__FINALDB__/g' \
    -e 's/chasing_test_b01/__FINALDB__/g' \
    -e 's/chasing_test_b02/__FINALDB__/g' \
    -e 's/chasing_test_b04/__FINALDB__/g' \
    -e 's/chasing_test/__FINALDB__/g' \
    -e "s/__FINALDB__/$DB/g" \
    "$D/13-b02-tests.sql" > "$RUN/13-b02-tests.sql"

psql -v ON_ERROR_STOP=1 -d postgres -U postgres \
  -c "drop database if exists $DB;" \
  -c "create database $DB;" \
  -c "alter database $DB owner to service_role;"
psql -v ON_ERROR_STOP=1 -d $DB -U service_role -f "$RUN/00-setup.sql"
for m in "$D"/../supabase/migrations/*.sql; do
  echo "== 套用 $(basename "$m")"
  psql -v ON_ERROR_STOP=1 -d $DB -U service_role -f "$m"
done
psql -v ON_ERROR_STOP=1 -d $DB -U service_role -f "$D/00b-grants.sql"
psql -v ON_ERROR_STOP=1 -d $DB -U service_role -f "$D/02a-users.sql"
psql -v ON_ERROR_STOP=1 -d $DB -U service_role -f "$RUN/02b-fixtures.sql"
psql -v ON_ERROR_STOP=1 -d $DB -U service_role -f "$D/03b-storage-admin.sql"
echo "== 只跑 13-b02-tests.sql（service_role）"
psql -v ON_ERROR_STOP=1 -d $DB -U service_role -f "$RUN/13-b02-tests.sql" || echo "警告：13 回傳非 0（見上方；test_results 內仍有逐項紀錄）"
echo "== 跑 b02-race.sh（B02-08 並行）"
bash "$QA/b02-race.sh" "$DB" || echo "警告：b02-race.sh 回傳非 0（見上方）"
echo "== B02 統計（$DB）"
psql -d $DB -U service_role -At -c "select 'B02: ' || count(*) filter (where status='PASS') || ' PASS / ' || count(*) filter (where status='FAIL') || ' FAIL / 共 ' || count(*) || ' 項' from public.test_results where test_id like 'B02-%';"
echo "== FAIL 清單"
psql -d $DB -U service_role -At -c "select test_id || ' | ' || status || ' | ' || detail from public.test_results where status = 'FAIL' order by test_id;"
echo "== 結束：$(date -u '+%Y-%m-%d %H:%M:%S UTC')，完整日誌：$LOG"

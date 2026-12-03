#!/bin/bash
# V02-SEC-08 探針：基線後置順序——新套件先跑（11→12→13→b02-race→14→
# b04→15→16→16-b07-conc），基線套件後跑（03→03c→05→06→07→08→
# 09→10→04-conc）。複製自 Final QA probe-baseline-last.sh，改動：
# 庫名 chasing_test_sec08_bl、日誌改道 stage-b/sec08、建庫時加 02c
#（F-14-PAIR 情境夾具，僅 B07 側）、統計口徑同步 rebuild-b07.sh
#（05 含 G-17～G-20＋F09-PAUSE-02；10 含 R-51-SR）。
# 目的：核對 SEC-07 登記的既有限制「baseline-last 6 項 FAIL（R-27、R-35、
# R-48、G-01、R-88、B07-09b）」在 0013 後是否仍成立。預期變化：
# B07-09b 已改為暫停期否定測試（42501 先於外鍵觸發），反向順序下 0096
# 尚不存在仍報 permission denied，故應由 FAIL 轉 PASS，總數改為 5 項 FAIL。
# 用法：bash dbtest/stage-b/sec08/probe-baseline-last-sec08-run3.sh
# SEC08-05 第 3 層回歸 Run 3 變體：僅改日誌路徑為 sec08-run3-order-swapped.log，原腳本不動。
# 庫：chasing_test_sec08_bl（每次重建）；日誌：stage-b/sec08/sec08-run3-order-swapped.log
set -u
export PGHOST=/tmp PGPORT=5433
export PATH="/usr/lib/postgresql/17/bin:$PATH"
D="$(cd "$(dirname "$0")/../.." && pwd)"
SB="$D/stage-b"
QA="$SB/finalqa"
RUN="$SB/sec08/probe-bl-run"
DB=chasing_test_sec08_bl
CONC_DB=chasing_test_sec08_bl_conc
LOG="$SB/sec08/sec08-run3-order-swapped.log"
mkdir -p "$RUN"

exec > >(tee "$LOG") 2>&1
echo "== 探針：基線後置順序（新套件先、基線後），庫 $DB"
echo "== 開始：$(date -u '+%Y-%m-%d %H:%M:%S UTC')"

sedfile() { # $1 來源 $2 目標
  sed -e 's/chasing_test_b07/__SEC08DB__/g' \
      -e 's/chasing_test_f23/__SEC08DB__/g' \
      -e 's/chasing_test_b01/__SEC08DB__/g' \
      -e 's/chasing_test_b02/__SEC08DB__/g' \
      -e 's/chasing_test_b04/__SEC08DB__/g' \
      -e 's/chasing_test/__SEC08DB__/g' \
      -e 's/__SEC08DB__/chasing_test_sec08_bl/g' \
      "$1" > "$2"
}
sedfile "$D/00-setup.sql" "$RUN/00-setup.sql"
sedfile "$D/02b-fixtures.sql" "$RUN/02b-fixtures.sql"
for f in 03-rls-tests.sql 03c-admin-check.sql 05-grant-check.sql 06-s0-tests.sql \
         07-s2-tests.sql 08-round6-tests.sql 09-round6b-tests.sql 10-round6c-tests.sql \
         11-f23-tests.sql 12-b01-tests.sql 13-b02-tests.sql 14-b04-tests.sql \
         15-b05-tests.sql 16-b07-tests.sql; do
  sedfile "$D/$f" "$RUN/$f"
done
sed -e 's/chasing_test_b07/__SEC08DB__/g' \
    -e 's/chasing_test/__SEC08DB__/g' \
    -e 's/__SEC08DB__/chasing_test_sec08_bl/g' \
    "$D/04-concurrency.sh" > "$RUN/04-concurrency.sh"
sed -e 's/chasing_test_b07/__SEC08DB__/g' \
    -e 's/chasing_test/__SEC08DB__/g' \
    -e 's/__SEC08DB__/chasing_test_sec08_bl/g' \
    "$D/16-b07-concurrency.sh" > "$RUN/16-b07-concurrency.sh"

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
psql -v ON_ERROR_STOP=1 -d $DB -U service_role -f "$D/02c-pair-context.sql"
psql -v ON_ERROR_STOP=1 -d $DB -U service_role -f "$D/03b-storage-admin.sql"
echo "== 夾具完成"

run_sql() { # $1 檔名 $2 身份
  echo "== 跑 $1（$2）"
  psql -v ON_ERROR_STOP=1 -d $DB -U "$2" -f "$RUN/$1" || echo "警告：$1 回傳非 0（見上方；test_results 內仍有逐項紀錄）"
}

# ---------- 新套件先 ----------
run_sql 11-f23-tests.sql tester
run_sql 12-b01-tests.sql service_role
run_sql 13-b02-tests.sql service_role
echo "== 跑 b02-race.sh（B02-08 並行）"
bash "$QA/b02-race.sh" "$DB" || echo "警告：b02-race.sh 回傳非 0（見上方）"
run_sql 14-b04-tests.sql service_role
echo "== 跑 b04-concurrency.sh（B04-PAR-01／02，獨立庫 $CONC_DB）"
B04_CONC_DB="$CONC_DB" bash "$SB/b04-concurrency.sh" || echo "警告：b04-concurrency.sh 回傳非 0（見上方）"
run_sql 15-b05-tests.sql tester
run_sql 16-b07-tests.sql service_role
echo "== 跑 16-b07-concurrency.sh（B07-PAR-01～05 並行）"
bash "$RUN/16-b07-concurrency.sh" || echo "警告：16-b07-concurrency.sh 回傳非 0（見上方結論行）"

# ---------- 基線套件後 ----------
run_sql 03-rls-tests.sql tester
run_sql 03c-admin-check.sql service_role
run_sql 05-grant-check.sql service_role
run_sql 06-s0-tests.sql service_role
run_sql 07-s2-tests.sql tester
run_sql 08-round6-tests.sql tester
run_sql 09-round6b-tests.sql tester
run_sql 10-round6c-tests.sql tester
echo "== 跑 04-concurrency.sh（S1 並行）"
bash "$RUN/04-concurrency.sh" || echo "警告：04-concurrency.sh 回傳非 0（見上方結論行）"

echo "== 各套件統計（test_results，庫 $DB）"
psql -d $DB -U service_role -At -c "
select 'RLS 03+03c (R-01~R-55): ' || count(*) filter (where status='PASS') || ' PASS / ' || count(*) filter (where status='FAIL') || ' FAIL / 共 ' || count(*) || ' 項' from public.test_results where test_id ~ '^R-([0-4][0-9]|5[0-5])\$' or test_id = 'R-46b';
select '授權 05 (G-01~G-09＋G-17~G-20＋F09-PAUSE-02): ' || count(*) filter (where status='PASS') || ' PASS / ' || count(*) filter (where status='FAIL') || ' FAIL / 共 ' || count(*) || ' 項' from public.test_results where test_id in ('G-01','G-02','G-03','G-04','G-05','G-06','G-07','G-08','G-09','G-17','G-18','G-19','G-20','F09-PAUSE-02');
select 'S0 06 (S0-00~S0-08): ' || count(*) filter (where status='PASS') || ' PASS / ' || count(*) filter (where status='FAIL') || ' FAIL / 共 ' || count(*) || ' 項' from public.test_results where test_id like 'S0-%';
select 'S2 07 (R-56~R-70): ' || count(*) filter (where status='PASS') || ' PASS / ' || count(*) filter (where status='FAIL') || ' FAIL / 共 ' || count(*) || ' 項' from public.test_results where test_id like 'R-%' and test_id >= 'R-56' and test_id < 'R-71';
select '第 6 輪 08 (R-71~R-85): ' || count(*) filter (where status='PASS') || ' PASS / ' || count(*) filter (where status='FAIL') || ' FAIL / 共 ' || count(*) || ' 項' from public.test_results where test_id like 'R-%' and test_id >= 'R-71' and test_id <= 'R-85';
select '第 6 輪 08 (G-10~G-14): ' || count(*) filter (where status='PASS') || ' PASS / ' || count(*) filter (where status='FAIL') || ' FAIL / 共 ' || count(*) || ' 項' from public.test_results where test_id like 'G-1%' and test_id <= 'G-14';
select '第 6 輪第二輪 09 (R-86~R-90): ' || count(*) filter (where status='PASS') || ' PASS / ' || count(*) filter (where status='FAIL') || ' FAIL / 共 ' || count(*) || ' 項' from public.test_results where test_id like 'R-%' and test_id >= 'R-86' and test_id <= 'R-90';
select '第 6 輪第二輪 09 (G-15~G-16): ' || count(*) filter (where status='PASS') || ' PASS / ' || count(*) filter (where status='FAIL') || ' FAIL / 共 ' || count(*) || ' 項' from public.test_results where test_id in ('G-15','G-16');
select '第 6 輪第三輪 10 (R-51-SR＋R-91~R-102): ' || count(*) filter (where status='PASS') || ' PASS / ' || count(*) filter (where status='FAIL') || ' FAIL / 共 ' || count(*) || ' 項' from public.test_results where test_id ~ '^R-(9[1-9]|10[0-2])\$' or test_id = 'R-51-SR';
select 'F-23／B06 11: ' || count(*) filter (where status='PASS') || ' PASS / ' || count(*) filter (where status='FAIL') || ' FAIL / 共 ' || count(*) || ' 項' from public.test_results where test_id like 'F23-%' or test_id like 'B06-%';
select 'B01 12: ' || count(*) filter (where status='PASS') || ' PASS / ' || count(*) filter (where status='FAIL') || ' FAIL / 共 ' || count(*) || ' 項' from public.test_results where test_id like 'B01-%';
select 'B02 13: ' || count(*) filter (where status='PASS') || ' PASS / ' || count(*) filter (where status='FAIL') || ' FAIL / 共 ' || count(*) || ' 項' from public.test_results where test_id like 'B02-%';
select 'B04 14: ' || count(*) filter (where status='PASS') || ' PASS / ' || count(*) filter (where status='FAIL') || ' FAIL / 共 ' || count(*) || ' 項' from public.test_results where test_id like 'B04-%';
select 'B05 15: ' || count(*) filter (where status='PASS') || ' PASS / ' || count(*) filter (where status='FAIL') || ' FAIL / 共 ' || count(*) || ' 項' from public.test_results where test_id like 'B05-%';
select 'B07 16 (B07-09/10/14/18): ' || count(*) filter (where status='PASS') || ' PASS / ' || count(*) filter (where status='FAIL') || ' FAIL / 共 ' || count(*) || ' 項' from public.test_results where test_id like 'B07-%';
select '總計：' || count(*) filter (where status='PASS') || ' PASS / ' || count(*) filter (where status='FAIL') || ' FAIL / 共 ' || count(*) || ' 項' from public.test_results;
"
echo "== FAIL 清單（test_results）"
psql -d $DB -U service_role -At -c "select test_id || ' | ' || status || ' | ' || detail from public.test_results where status = 'FAIL' order by test_id;"
echo "== 結束：$(date -u '+%Y-%m-%d %H:%M:%S UTC')，完整日誌：$LOG"

#!/bin/bash
# B02-08 雙會話並行競態測試（F-R4 修復：由 /tmp 臨時日誌移入正式目錄）。
# 用法：bash dbtest/stage-b/b02-race.sh [資料庫名，預設 chasing_test_fix_b02]
# 前置：該庫須已建好（0001–0010＋02a／02b＋03b）並跑完
#   dbtest/13-b02-tests.sql；本腳本把 B02-08 結果回填 test_results。
# 做法：會話 1 在交易內先取與 start_deletion_job 相同的使用者建議鎖
#   （pg_advisory_xact_lock(20261210, hashtext(user_id))），建任務後
#   sleep 3 秒才提交；會話 2 在 0.5 秒後發起同一帳號的刪除請求，
#   應被建議鎖序列化，待會話 1 提交後以 DELETION_IN_PROGRESS 被拒；
#   最終該帳號的任務僅 1 筆。
# 日誌：dbtest/stage-b/b02-race-pre.log、b02-race-s1.log、b02-race-s2.log。
set -u
export PGHOST=/tmp PGPORT=5433
DB="${1:-chasing_test_fix_b02}"
D="$HOME/workspace/dev/chasing/v0.2"
LOGDIR="$D/dbtest/stage-b/finalqa"
S='eeeeeeee-eeee-eeee-eeee-eeeeeeeeeeee'

# S 為競態測試專用帳號；重跑腳本時先清既有任務，否則會話 1 即被拒。
psql -v ON_ERROR_STOP=1 -d "$DB" -U service_role \
  -c "insert into auth.users (id, email) values ('$S', 's@test.local') on conflict (id) do nothing;" \
  -c "delete from public.account_deletion_jobs where user_id = '$S';" \
  > "$LOGDIR/b02-race-pre.log" 2>&1

# 會話 1：持建議鎖建任務，sleep 3 秒後提交。
psql -v ON_ERROR_STOP=1 -d "$DB" -U service_role > "$LOGDIR/b02-race-s1.log" 2>&1 <<SQL &
begin;
select set_config('app.role', 'service_role', false);
select pg_advisory_xact_lock(20261210, hashtext('$S'));
select public.start_deletion_job('$S', 'key-s-race', now());
select pg_sleep(3);
commit;
SQL
P1=$!
sleep 0.5
# 會話 2：同一帳號、不同冪等鍵，應以 DELETION_IN_PROGRESS 被拒
#（預期報錯，故不加 ON_ERROR_STOP；以日誌判定）。
psql -d "$DB" -U service_role > "$LOGDIR/b02-race-s2.log" 2>&1 <<SQL
select set_config('app.role', 'service_role', false);
select public.start_deletion_job('$S', 'key-s-race-2', now());
SQL
wait "$P1"

N=$(psql -d "$DB" -U service_role -At -c "select count(*) from public.account_deletion_jobs where user_id = '$S';")
if grep -q '"status": "started"' "$LOGDIR/b02-race-s1.log" \
  && grep -q 'DELETION_IN_PROGRESS' "$LOGDIR/b02-race-s2.log" \
  && [ "$N" = "1" ]; then
  STATUS='PASS'
  DETAIL='雙會話並行競態：會話 1 建任務成功（started），會話 2 被建議鎖序列化後以 DELETION_IN_PROGRESS 拒絕；S 的任務僅 1 筆'
else
  STATUS='FAIL'
  DETAIL="會話 1 或會話 2 結果不符預期，或 S 的任務筆數=$N（預期 1）"
fi
psql -v ON_ERROR_STOP=1 -d "$DB" -U service_role \
  -c "delete from public.test_results where test_id = 'B02-08';" \
  -c "insert into public.test_results values ('B02-08', '$STATUS', '$DETAIL');"
echo "B02-08: $STATUS — $DETAIL"

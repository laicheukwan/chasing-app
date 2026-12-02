#!/bin/bash
# CHASING V0.2 階段 B — B04 並行測試（F-RV-03 修復驗證）
# 兩種時序（審查報告 review-b04.md 的 RV-P5a／RV-P5b）：
#   B04-PAR-01（RV-P5b 類比）：例外在清理「摘要計算期間」提交——
#     以 10 萬筆舊日誌拖慢摘要，於摘要期間嘗試為 M2 補例外。
#   B04-PAR-02（RV-P5a 類比）：例外在清理「DELETE 執行期間」提交——
#     B1 先鎖住 M1／M2／M3 列（A 的 DELETE 因列鎖阻塞），主腳本確認
#     A 已阻塞後，B2 再嘗試為 M2 補例外。
# 修復後的預期（0011：清理函數開頭 LOCK TABLE retention_exceptions
# IN SHARE MODE）：清理期間的例外寫入阻塞至清理提交，絕不靜默刪除。
# 兩種時序的合法結果皆為以下二者之一（雙結果斷言，見各測試說明）：
#   (X) 清理成功、M2 已刪、B 的例外寫入明確報錯（外鍵／取消），
#       且不存在針對已刪 M2 的例外列；
#   (Y) B 的例外搶在清理持鎖前提交、M1／M2／M3 皆保留、B 寫入成功
#       且例外有效。
# 不變量（任一結果皆須成立）：絕不存在「M2 已刪、卻有一筆已提交的
# 有效例外被無視」的靜默刪除；絕不存在針對已刪日誌的孤兒例外列。
# 用法：bash dbtest/stage-b/b04-concurrency.sh（本腳本自建隔離庫
# chasing_test_fix_b04_conc，0001–0008＋0011，--db-only）。
# 結果寫入 public.test_results（B04-PAR-01／B04-PAR-02，可重跑覆寫）。
# 注意：不用 set -e——被清理／被拒的會話以非 0 退出，那正是預期結果之一。
# 觀測限制（實測教訓）：持鎖交易內部輪詢 pg_stat_activity 看不到
# 其他後端（只看到自己），故全部輪詢一律由主腳本以新會話執行；B1 只
# 持鎖睡眠、不輪詢（見 fix-b04-results.md「並行測試」一節）。
export PGHOST=/tmp PGPORT=5433
D="$(cd "$(dirname "$0")/.." && pwd)"
DB="${B04_CONC_DB:-chasing_test_fix_b04_conc}"
ASOF="2026-12-03 00:00:00+00"
A_UUID='11111111-1111-1111-1111-111111111111'
C_UUID='33333333-3333-3333-3333-333333333333'

echo "== 建庫 $DB（0001–0008＋0011，--db-only）"
B04_DB="$DB" bash "$D/stage-b/b04-setup.sh" --db-only > /tmp/b04-conc-build.log 2>&1 || {
  echo "建庫失敗，見 /tmp/b04-conc-build.log"; tail -20 /tmp/b04-conc-build.log; exit 1; }
echo "== 建庫完成"

psqlq() { psql -v ON_ERROR_STOP=1 -d "$DB" -U service_role -At -c "$1"; }

# ---------- B04-PAR-01：摘要期間提交例外 ----------
echo "== B04-PAR-01 前置：M1／M2／M3＋10 萬筆舊日誌（拖慢摘要）"
psqlq "insert into public.audit_log (id, actor_id, action, created_at) values
  ('e0000000-00a1-4000-8000-0000000000a1', '$A_UUID', 'login', '$ASOF'::timestamptz - interval '120 days'),
  ('e0000000-00a2-4000-8000-0000000000a2', '$A_UUID', 'login', '$ASOF'::timestamptz - interval '120 days'),
  ('e0000000-00a3-4000-8000-0000000000a3', '$A_UUID', 'login', '$ASOF'::timestamptz - interval '120 days');
insert into public.audit_log (actor_id, action, created_at)
select '$A_UUID', 'login_bulk', '$ASOF'::timestamptz - interval '120 days'
from generate_series(1, 100000);" > /dev/null
echo "== 舊日誌筆數：$(psqlq "select count(*) from public.audit_log where created_at < '$ASOF'::timestamptz - interval '90 days';")"

# 會話 A（背景）：執行清理。
psql -v ON_ERROR_STOP=1 -d "$DB" -U service_role -c \
  "select * from public.cleanup_audit_logs(false, 90, '$ASOF'::timestamptz);" \
  > /tmp/b04-par01-a.log 2>&1 &
PA=$!
# 等 A 進入清理（此時已持有 retention_exceptions 的 SHARE 鎖）。
for i in $(seq 1 150); do
  if [ -n "$(psqlq "select pid from pg_stat_activity where datname='$DB' and state='active' and query like '%cleanup_audit_logs%';")" ]; then
    echo "== A 已進入清理（第 ${i} 次輪詢，約 $((i * 200))ms）"
    break
  fi
  sleep 0.2
done
# 會話 B（背景）：摘要期間為 M2 補例外——應阻塞至 A 提交，隨後因 M2
# 已刪而外鍵失敗（結果 X）；若 B 搶在 A 持鎖前完成寫入，則 M2 被保留（結果 Y）。
psql -v ON_ERROR_STOP=1 -d "$DB" -U service_role -c \
  "insert into public.retention_exceptions (log_id, reason, review_due_at, release_condition, created_by)
   values ('e0000000-00a2-4000-8000-0000000000a2', '並行測試：摘要期間補例外', '2027-01-01', '測試結案後 30 天', '$C_UUID');" \
  > /tmp/b04-par01-b.log 2>&1 &
PB=$!
wait $PA; EA=$?
wait $PB; EB=$?
echo "會話 A exit=$EA；會話 B exit=$EB"
echo "--- A 輸出"; cat /tmp/b04-par01-a.log
echo "--- B 輸出"; cat /tmp/b04-par01-b.log
M2=$(psqlq "select count(*) from public.audit_log where id='e0000000-00a2-4000-8000-0000000000a2';")
EXC=$(psqlq "select count(*) from public.retention_exceptions where log_id='e0000000-00a2-4000-8000-0000000000a2';")
BULK=$(psqlq "select count(*) from public.audit_log where action='login_bulk';")
echo "M2 殘留=$M2、M2 例外=$EXC、bulk 殘留=$BULK"
PAR01_DETAIL=""
PAR01_STATUS="FAIL"
if [ "$EA" = "0" ] && [ "$M2" = "0" ] && [ "$EXC" = "0" ] && [ "$BULK" = "0" ] && [ "$EB" != "0" ] \
   && grep -qi "foreign key\|violates" /tmp/b04-par01-b.log; then
  PAR01_STATUS="PASS"
  PAR01_DETAIL="摘要期間補例外被攔截（結果 X）：清理成功刪 100003 筆（含 M2 與 10 萬 bulk），B 的例外寫入阻塞至清理提交後因外鍵明確失敗（exit=$EB），無針對已刪 M2 的例外列、無靜默刪除"
elif [ "$EA" = "0" ] && [ "$M2" = "1" ] && [ "$EXC" = "1" ] && [ "$BULK" = "0" ] && [ "$EB" = "0" ]; then
  PAR01_STATUS="PASS"
  PAR01_DETAIL="摘要期間補例外被正確處理（結果 Y）：B 的例外搶在清理持鎖前提交，清理摘要看到該例外、M2 被保留（例外 1 筆有效），bulk 10 萬筆仍全刪，無靜默刪除"
else
  PAR01_DETAIL="異常：A exit=$EA、B exit=$EB、M2 殘留=$M2、M2 例外=$EXC、bulk 殘留=$BULK（A／B 輸出見 /tmp/b04-par01-a.log、/tmp/b04-par01-b.log）"
fi
echo "B04-PAR-01 $PAR01_STATUS：$PAR01_DETAIL"
psqlq "insert into public.test_results values ('B04-PAR-01','$PAR01_STATUS','$PAR01_DETAIL') on conflict (test_id) do update set status=excluded.status, detail=excluded.detail;" > /dev/null

# ---------- B04-PAR-02：DELETE 執行期間提交例外 ----------
# 角色分工：B1 持列鎖睡眠、B2 在確認 A 已阻塞後才嘗試 INSERT，
# 主腳本以新會話輪詢觀測（見檔頭「觀測限制」）。
echo "== B04-PAR-02 前置：M1／M2／M3（與 PAR-01 不同 UUID，避免重複）"
psqlq "insert into public.audit_log (id, actor_id, action, created_at) values
  ('e0000000-00b1-4000-8000-0000000000b1', '$A_UUID', 'login', '$ASOF'::timestamptz - interval '120 days'),
  ('e0000000-00b2-4000-8000-0000000000b2', '$A_UUID', 'login', '$ASOF'::timestamptz - interval '120 days'),
  ('e0000000-00b3-4000-8000-0000000000b3', '$A_UUID', 'login', '$ASOF'::timestamptz - interval '120 days');" > /dev/null

# 會話 B1（背景）：鎖住三列後睡眠持鎖。
psql -v ON_ERROR_STOP=1 -d "$DB" -U service_role -c \
  "begin;
   select id from public.audit_log
    where id in ('e0000000-00b1-4000-8000-0000000000b1','e0000000-00b2-4000-8000-0000000000b2','e0000000-00b3-4000-8000-0000000000b3')
    for update;
   select pg_sleep(60);
   rollback;" \
  > /tmp/b04-par02-b1.log 2>&1 &
PB1=$!
sleep 1
# 會話 A（背景）：執行清理——DELETE 將阻塞於 B1 的列鎖。
psql -v ON_ERROR_STOP=1 -d "$DB" -U service_role -c \
  "select * from public.cleanup_audit_logs(false, 90, '$ASOF'::timestamptz);" \
  > /tmp/b04-par02-a.log 2>&1 &
PA=$!
# 等 A 進入 DELETE 阻塞（此時 A 已持有 retention_exceptions 的 SHARE 鎖）。
APID=""
for i in $(seq 1 100); do
  APID=$(psqlq "select pid from pg_stat_activity where datname='$DB' and query like '%cleanup_audit_logs%' and wait_event_type='Lock';")
  if [ -n "$APID" ]; then
    echo "== A 已阻塞於 DELETE（pid=$APID，第 ${i} 次輪詢）"
    break
  fi
  sleep 0.2
done
if [ -z "$APID" ]; then
  echo "== 警告：未觀測到 A 阻塞（可能 A 已完成或未啟動），繼續嘗試 B2"
fi
# 會話 B2（背景）：DELETE 期間為 M2 補例外——應阻塞於 A 的 SHARE 鎖。
psql -v ON_ERROR_STOP=1 -d "$DB" -U service_role -c \
  "insert into public.retention_exceptions (log_id, reason, review_due_at, release_condition, created_by)
   values ('e0000000-00b2-4000-8000-0000000000b2', '並行測試：DELETE 期間補例外', '2027-01-01', '測試結案後 30 天', '$C_UUID');" \
  > /tmp/b04-par02-b2.log 2>&1 &
PB2=$!
# 確認 B2 已阻塞於例外寫入（SHARE 鎖），隨即取消該 INSERT；
# 若 B2 未阻塞即完成（搶在 A 持鎖前寫入），則為結果 Y（見下方斷言）。
CANCELLED=0
for i in $(seq 1 50); do
  B2PID=$(psqlq "select pid from pg_stat_activity where datname='$DB' and wait_event_type='Lock' and query like '%insert into public.retention_exceptions%';")
  if [ -n "$B2PID" ]; then
    echo "== B2 已阻塞於例外寫入（pid=$B2PID），取消該 INSERT"
    psqlq "select pg_cancel_backend($B2PID);" > /dev/null
    CANCELLED=1
    break
  fi
  if ! kill -0 $PB2 2>/dev/null; then
    echo "== B2 已先結束（未阻塞即完成寫入，結果 Y 候選），停止輪詢"
    break
  fi
  sleep 0.2
done
echo "取消 B2 INSERT：$([ "$CANCELLED" = "1" ] && echo 已取消 || echo 未取消（B2 已先結束）)"
# 終止 B1（列鎖釋放），A 繼續完成清理。以 wait_event='PgSleep' 定位
# B1（輪詢會話自身的查詢文字亦含 'pg_sleep(60)' 字樣，須以等待事件
# 排除自匹配；B1 是唯一處於 PgSleep 的後端）。
B1PID=$(psqlq "select pid from pg_stat_activity where datname='$DB' and wait_event='PgSleep';")
if [ -n "$B1PID" ]; then
  echo "== 終止 B1（pid=$B1PID），釋放列鎖"
  psqlq "select pg_terminate_backend($B1PID);" > /dev/null
fi
wait $PA; EA=$?
wait $PB2; EB2=$?
wait $PB1; EB1=$?
echo "會話 A exit=$EA；會話 B2 exit=$EB2；會話 B1 exit=$EB1"
echo "--- A 輸出"; cat /tmp/b04-par02-a.log
echo "--- B2 輸出"; cat /tmp/b04-par02-b2.log
echo "--- B1 輸出"; cat /tmp/b04-par02-b1.log
M2=$(psqlq "select count(*) from public.audit_log where id='e0000000-00b2-4000-8000-0000000000b2';")
M1=$(psqlq "select count(*) from public.audit_log where id='e0000000-00b1-4000-8000-0000000000b1';")
M3=$(psqlq "select count(*) from public.audit_log where id='e0000000-00b3-4000-8000-0000000000b3';")
EXC=$(psqlq "select count(*) from public.retention_exceptions where log_id='e0000000-00b2-4000-8000-0000000000b2';")
echo "M1=$M1、M2=$M2、M3=$M3、M2 例外=$EXC"
PAR02_DETAIL=""
PAR02_STATUS="FAIL"
if [ "$EA" = "0" ] && [ "$M1" = "0" ] && [ "$M2" = "0" ] && [ "$M3" = "0" ] && [ "$EXC" = "0" ] && [ "$EB2" != "0" ]; then
  PAR02_STATUS="PASS"
  PAR02_DETAIL="DELETE 期間補例外被攔截（結果 X）：B2 的 INSERT 經觀測確認阻塞於 SHARE 鎖後被取消（exit=$EB2），B1 終止釋放列鎖，A 繼續刪 M1／M2／M3 成功；無針對已刪 M2 的例外列、無靜默刪除"
elif [ "$EA" = "0" ] && [ "$M1" = "1" ] && [ "$M2" = "1" ] && [ "$M3" = "1" ] && [ "$EXC" = "1" ] && [ "$EB2" = "0" ]; then
  PAR02_STATUS="PASS"
  PAR02_DETAIL="DELETE 期間補例外被正確處理（結果 Y）：B2 的例外搶在 A 持鎖前提交，清理摘要看到該例外、M1／M2／M3 皆保留、M2 例外 1 筆有效，無靜默刪除"
else
  PAR02_DETAIL="異常：A exit=$EA、B2 exit=$EB2、B1 exit=$EB1、M1=$M1、M2=$M2、M3=$M3、M2 例外=$EXC（A／B2／B1 輸出見 /tmp/b04-par02-a.log、/tmp/b04-par02-b2.log、/tmp/b04-par02-b1.log）"
fi
echo "B04-PAR-02 $PAR02_STATUS：$PAR02_DETAIL"
psqlq "insert into public.test_results values ('B04-PAR-02','$PAR02_STATUS','$PAR02_DETAIL') on conflict (test_id) do update set status=excluded.status, detail=excluded.detail;" > /dev/null

echo "== 並行測試結果（test_results）"
psql -d "$DB" -U service_role -At -c "select test_id, status, detail from public.test_results where test_id like 'B04-PAR-%' order by test_id;"
[ "$PAR01_STATUS" = "PASS" ] && [ "$PAR02_STATUS" = "PASS" ] && exit 0 || exit 1

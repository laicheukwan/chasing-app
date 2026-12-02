#!/bin/bash
# CHASING V0.2 S1 並行測試：兩個會話同時以 A 身份向 C3 發第 10 條訊息（C3 已有 A 的 9 條）
# 若 guard 沒有鎖，兩筆都會看到 9 條而放行，最後 C3 會有 11 條（S1 屬實）。
# 用法：bash 04-concurrency.sh（須先跑過 rebuild.sh，C3 已有 9 條）
# 注意：不用 set -e——第二會話被守衛拒絕時 psql 以非 0 退出，那正是預期結果；
# 之前版本因 set -e 在 wait 第二會話時直接中止，印不出結論。
export PGHOST=/tmp PGPORT=5433 PGDATABASE=chasing_test PGUSER=tester
D="$(cd "$(dirname "$0")" && pwd)"
echo "== 測試前：C3 中 A 的訊息數"
psql -At -c "select set_config('app.current_user','11111111-1111-1111-1111-111111111111',false);" -c "select count(*) from public.messages where conversation_id='bbbbbbbb-0003-4000-8000-000000000003' and sender_id='11111111-1111-1111-1111-111111111111';"
psql -At -c "begin; select set_config('app.current_user','11111111-1111-1111-1111-111111111111',false); insert into public.messages (conversation_id,sender_id,body,client_msg_id) values ('bbbbbbbb-0003-4000-8000-000000000003','11111111-1111-1111-1111-111111111111','競態第 10 條-會話1','m-c3-race1'); select pg_sleep(2); commit;" > /tmp/race1.log 2>&1 &
P1=$!
sleep 0.5
psql -At -c "begin; select set_config('app.current_user','11111111-1111-1111-1111-111111111111',false); insert into public.messages (conversation_id,sender_id,body,client_msg_id) values ('bbbbbbbb-0003-4000-8000-000000000003','11111111-1111-1111-1111-111111111111','競態第 10 條-會話2','m-c3-race2'); commit;" > /tmp/race2.log 2>&1 &
P2=$!
wait $P1; E1=$?; echo "會話1 exit=$E1"; cat /tmp/race1.log
wait $P2; E2=$?; echo "會話2 exit=$E2"; cat /tmp/race2.log
echo "== 測試後：C3 中 A 的訊息數"
N=$(psql -At -c "select set_config('app.current_user','11111111-1111-1111-1111-111111111111',false);" -c "select count(*) from public.messages where conversation_id='bbbbbbbb-0003-4000-8000-000000000003' and sender_id='11111111-1111-1111-1111-111111111111';" | tail -1)
echo "C3 A 訊息數 = $N"
if [ "$N" = "10" ] && [ "$E2" != "0" ]; then echo "S1 已修復：上限守住（10 條），第二會話被守衛拒絕"; exit 0
elif [ "$N" = "11" ]; then echo "S1 屬實：上限被並行繞過（11 條）"; exit 1
else echo "異常：$N 條，會話2 exit=$E2"; exit 1; fi

#!/bin/bash
# CHASING V0.2 階段 B — B07 並行測試（F-14）：兩個會話同時以 U5 身份建立第 35 則帖子
# U5 今日已有 34 則（前置），若守衛沒有鎖，兩筆都會看到 34 條而放行，最後會有 36 條。
# U5 原用 15151515…，與 13 號檔的 L 撞號（L 留有進行中刪除任務，B07-PAR-01
# 前置寫入會被刪除守衛擋下，審查 D1），B07 修復改用全庫 grep 確認無重用的 d3d3d3d3…。
# 用法：bash 16-b07-concurrency.sh（須先跑過 rebuild-b07.sh，且 16-b07-tests.sql 已跑完；
# U5 在 16 檔中未建，此處自建自用）。結果寫入 public.test_results（B07-PAR-01）。
# 注意：不用 set -e——第二會話被守衛拒絕時 psql 以非 0 退出，那正是預期結果。
export PGHOST=/tmp PGPORT=5433 PGDATABASE=chasing_test_b07
D="$(cd "$(dirname "$0")" && pwd)"
U5='d3d3d3d3-d3d3-d3d3-d3d3-d3d3d3d3d3d3'

echo "== 前置：建立 U5 並寫入今日 34 則帖子"
psql -U service_role -At -c "insert into auth.users (id, email) values ('$U5', 'u5@test.local') on conflict (id) do nothing;" >/dev/null
psql -U tester -At -c "select set_config('app.current_user','$U5',false);" -c "
do \$\$
declare i int;
begin
  for i in 1..34 loop
    insert into public.posts (author_id, kind, title, body)
    values ('$U5', 'free', 'U5 帖 ' || i, '內文');
  end loop;
end \$\$;" >/dev/null
echo "== 測試前：U5 今日帖子數"
psql -U tester -At -c "select set_config('app.current_user','$U5',false);" -c "select count(*) from public.posts where author_id='$U5' and created_at >= date_trunc('day', now());"
psql -U tester -At -c "begin; select set_config('app.current_user','$U5',false); insert into public.posts (author_id,kind,title,body) values ('$U5','free','競態第 35 帖-會話1','內文'); select pg_sleep(2); commit;" > /tmp/b07-race1.log 2>&1 &
P1=$!
sleep 0.5
psql -U tester -At -c "begin; select set_config('app.current_user','$U5',false); insert into public.posts (author_id,kind,title,body) values ('$U5','free','競態第 35 帖-會話2','內文'); commit;" > /tmp/b07-race2.log 2>&1 &
P2=$!
wait $P1; E1=$?; echo "會話1 exit=$E1"; cat /tmp/b07-race1.log
wait $P2; E2=$?; echo "會話2 exit=$E2"; cat /tmp/b07-race2.log
echo "== 測試後：U5 今日帖子數"
N=$(psql -U tester -At -c "select set_config('app.current_user','$U5',false);" -c "select count(*) from public.posts where author_id='$U5' and created_at >= date_trunc('day', now());" | tail -1)
echo "U5 今日帖子數 = $N"
if [ "$N" = "35" ] && [ "$E2" != "0" ]; then
  echo "B07-PAR-01 PASS：上限守住（35 條），第二會話被守衛拒絕"
  psql -U service_role -c "insert into public.test_results values ('B07-PAR-01','PASS','並行第 35 帖：上限守住（35 條），第二會話被守衛拒絕') on conflict (test_id) do update set status='PASS', detail=excluded.detail;"
  exit 0
elif [ "$N" = "36" ]; then
  echo "B07-PAR-01 FAIL：上限被並行繞過（36 條）"
  psql -U service_role -c "insert into public.test_results values ('B07-PAR-01','FAIL','並行第 35 帖：上限被繞過，今日 36 條') on conflict (test_id) do update set status='FAIL', detail=excluded.detail;"
  exit 1
else
  echo "B07-PAR-01 FAIL：異常：$N 條，會話2 exit=$E2"
  psql -U service_role -c "insert into public.test_results values ('B07-PAR-01','FAIL','並行第 35 帖異常：今日 $N 條，會話2 exit=$E2') on conflict (test_id) do update set status='FAIL', detail=excluded.detail;"
  exit 1
fi

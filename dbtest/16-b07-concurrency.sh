#!/bin/bash
# CHASING V0.2 階段 B — B07 並行測試（F-14／F-14-PAIR）
# B07-PAR-01：兩個會話同時以 U5 身份建立第 35 則帖子。U5 今日已有 34 則（前置），
# 若守衛沒有鎖，兩筆都會看到 34 條而放行，最後會有 36 條。
# U5 原用 15151515…，與 13 號檔的 L 撞號（L 留有進行中刪除任務，B07-PAR-01
# 前置寫入會被刪除守衛擋下，審查 D1），B07 修復改用全庫 grep 確認無重用的 d3d3d3d3…。
# B07-PAR-02：同向對話競態——兩會話同時為同對同情境建對話，恰一條成功。
# B07-PAR-03：反向對話競態——兩會話同時雙向建同情境對話，恰一條成功。
# B07-PAR-04：舉報競態——U12 已有 9 則，兩會話同時建第 10／11 則，恰一條成功。
# B07-PAR-05：對話總上限競態——U13 已有 14 條（14 個不同情境），兩會話同時在
# 兩個新情境建第 15／16 條，恰一條成功（總上限訊息）。
# PAR-02／03／05 的用戶 U10～U13（a0a0／b0b0／c0c0／d0d0…）全庫 grep 確認無重用。
# 用法：bash 16-b07-concurrency.sh（須先跑過 rebuild-b07.sh，且 16-b07-tests.sql 已跑完；
# U5／U10～U13 在 16 檔中未建，此處自建自用）。結果寫入 public.test_results
#（B07-PAR-01～05）。最後以整體狀態退出（任一 FAIL 即非 0）。
# 注意：不用 set -e——被守衛拒絕的會話以非 0 退出，那正是預期結果。
export PGHOST=/tmp PGPORT=5433 PGDATABASE=chasing_test_b07
D="$(cd "$(dirname "$0")" && pwd)"
U5='d3d3d3d3-d3d3-d3d3-d3d3-d3d3d3d3d3d3'
OVERALL=0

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
elif [ "$N" = "36" ]; then
  echo "B07-PAR-01 FAIL：上限被並行繞過（36 條）"
  psql -U service_role -c "insert into public.test_results values ('B07-PAR-01','FAIL','並行第 35 帖：上限被繞過，今日 36 條') on conflict (test_id) do update set status='FAIL', detail=excluded.detail;"
  OVERALL=1
else
  echo "B07-PAR-01 FAIL：異常：$N 條，會話2 exit=$E2"
  psql -U service_role -c "insert into public.test_results values ('B07-PAR-01','FAIL','並行第 35 帖異常：今日 $N 條，會話2 exit=$E2') on conflict (test_id) do update set status='FAIL', detail=excluded.detail;"
  OVERALL=1
fi

# ============================================================
# B07-PAR-02：同向對話競態——兩會話同時為同對同情境建對話，恰一條成功
# U10→U11 在情境 test-ctx-par02 的同一帖子申請；情境守衛以 advisory lock
# 序列化：後到的會話應看到已提交的未結束對話而被 [F14_CTX_OPEN] 拒絕
#（若鎖失效、兩邊皆通過守衛，則唯一索引以 23505 擋下其一——亦可接受）。
# 判定：當日該情境計數恰 1、恰一會話失敗、失敗方日誌含 [F14_CTX_OPEN] 或重複鍵。
# ============================================================
U10='a0a0a0a0-a0a0-a0a0-a0a0-a0a0a0a0a0a0'
U11='b0b0b0b0-b0b0-b0b0-b0b0-b0b0b0b0b0b0'
U12='c0c0c0c0-c0c0-c0c0-c0c0-c0c0c0c0c0c0'
U13='d0d0d0d0-d0d0-d0d0-d0d0-d0d0d0d0d0d0'
echo "== PAR-02 前置：建立 U10／U11 與情境帖"
psql -U service_role -At -c "insert into auth.users (id, email) values ('$U10', 'u10@test.local'), ('$U11', 'u11@test.local') on conflict (id) do nothing;" >/dev/null
psql -U service_role -At -c "insert into public.posts (id, author_id, kind, title, body, status, created_at, event_id) values ('aaaaaaaa-14e3-4000-8000-0000000000e3', '$U11', 'free', 'PAR02 情境帖', '內文', 'published', now() - interval '1 day', 'test-ctx-par02') on conflict (id) do nothing;" >/dev/null
psql -U tester -At -c "begin; select set_config('app.current_user','$U10',false); insert into public.conversations (post_id, initiator_id, owner_id) values ('aaaaaaaa-14e3-4000-8000-0000000000e3', '$U10', '$U11'); select pg_sleep(2); commit;" > /tmp/b07-race-par02-1.log 2>&1 &
P1=$!
sleep 0.5
psql -U tester -At -c "begin; select set_config('app.current_user','$U10',false); insert into public.conversations (post_id, initiator_id, owner_id) values ('aaaaaaaa-14e3-4000-8000-0000000000e3', '$U10', '$U11'); commit;" > /tmp/b07-race-par02-2.log 2>&1 &
P2=$!
wait $P1; E1=$?; echo "PAR-02 會話1 exit=$E1"; cat /tmp/b07-race-par02-1.log
wait $P2; E2=$?; echo "PAR-02 會話2 exit=$E2"; cat /tmp/b07-race-par02-2.log
N=$(psql -U service_role -At -c "select count(*) from public.conversations where context_key='evt:test-ctx-par02' and created_at >= date_trunc('day', now());" | tail -1)
echo "PAR-02 當日該情境計數 = $N"
if [ "$N" = "1" ] && [ "$E1" = "0" ] && [ "$E2" != "0" ] && { grep -q "F14_CTX_OPEN" /tmp/b07-race-par02-2.log || grep -q "duplicate key" /tmp/b07-race-par02-2.log; }; then
  echo "B07-PAR-02 PASS：同向競態守住（恰 1 條），第二會話被拒"
  psql -U service_role -c "insert into public.test_results values ('B07-PAR-02','PASS','同向對話競態守住（恰 1 條），第二會話被拒') on conflict (test_id) do update set status='PASS', detail=excluded.detail;"
else
  echo "B07-PAR-02 FAIL：計數=$N，會話1 exit=$E1，會話2 exit=$E2"
  psql -U service_role -c "insert into public.test_results values ('B07-PAR-02','FAIL','同向對話競態異常：計數=$N，會話1 exit=$E1，會話2 exit=$E2') on conflict (test_id) do update set status='FAIL', detail=excluded.detail;"
  OVERALL=1
fi

# ============================================================
# B07-PAR-03：反向對話競態——兩會話同時雙向建同情境對話，恰一條成功
# U10→U11（U11 的帖子）與 U11→U10（U10 的帖子）同情境 test-ctx-par03；
# 兩方向共用同一 advisory lock 鍵（party_lo／hi 相同），判定同 PAR-02。
# ============================================================
echo "== PAR-03 前置：建立反向情境帖（U11 帖＋U10 帖，同情境）"
psql -U service_role -At -c "insert into public.posts (id, author_id, kind, title, body, status, created_at, event_id) values ('aaaaaaaa-14e4-4000-8000-0000000000e4', '$U11', 'free', 'PAR03 情境帖 A', '內文', 'published', now() - interval '1 day', 'test-ctx-par03'), ('aaaaaaaa-14e5-4000-8000-0000000000e5', '$U10', 'free', 'PAR03 情境帖 B', '內文', 'published', now() - interval '1 day', 'test-ctx-par03') on conflict (id) do nothing;" >/dev/null
psql -U tester -At -c "begin; select set_config('app.current_user','$U10',false); insert into public.conversations (post_id, initiator_id, owner_id) values ('aaaaaaaa-14e4-4000-8000-0000000000e4', '$U10', '$U11'); select pg_sleep(2); commit;" > /tmp/b07-race-par03-1.log 2>&1 &
P1=$!
sleep 0.5
psql -U tester -At -c "begin; select set_config('app.current_user','$U11',false); insert into public.conversations (post_id, initiator_id, owner_id) values ('aaaaaaaa-14e5-4000-8000-0000000000e5', '$U11', '$U10'); commit;" > /tmp/b07-race-par03-2.log 2>&1 &
P2=$!
wait $P1; E1=$?; echo "PAR-03 會話1 exit=$E1"; cat /tmp/b07-race-par03-1.log
wait $P2; E2=$?; echo "PAR-03 會話2 exit=$E2"; cat /tmp/b07-race-par03-2.log
N=$(psql -U service_role -At -c "select count(*) from public.conversations where context_key='evt:test-ctx-par03' and created_at >= date_trunc('day', now());" | tail -1)
echo "PAR-03 當日該情境計數 = $N"
if [ "$N" = "1" ] && [ "$E1" = "0" ] && [ "$E2" != "0" ] && { grep -q "F14_CTX_OPEN" /tmp/b07-race-par03-2.log || grep -q "duplicate key" /tmp/b07-race-par03-2.log; }; then
  echo "B07-PAR-03 PASS：反向競態守住（恰 1 條），第二會話被拒"
  psql -U service_role -c "insert into public.test_results values ('B07-PAR-03','PASS','反向對話競態守住（恰 1 條），第二會話被拒') on conflict (test_id) do update set status='PASS', detail=excluded.detail;"
else
  echo "B07-PAR-03 FAIL：計數=$N，會話1 exit=$E1，會話2 exit=$E2"
  psql -U service_role -c "insert into public.test_results values ('B07-PAR-03','FAIL','反向對話競態異常：計數=$N，會話1 exit=$E1，會話2 exit=$E2') on conflict (test_id) do update set status='FAIL', detail=excluded.detail;"
  OVERALL=1
fi

# ============================================================
# B07-PAR-04：舉報競態——U12 已有 9 則，兩會話同時建第 10／11 則，恰一條成功
# 判定：當日舉報計數恰 10、恰一會話失敗、失敗方日誌含 10 則上限訊息。
# ============================================================
echo "== PAR-04 前置：建立 U12／U13 並寫入今日 9 則舉報"
psql -U service_role -At -c "insert into auth.users (id, email) values ('$U12', 'u12@test.local'), ('$U13', 'u13@test.local') on conflict (id) do nothing;" >/dev/null
psql -U tester -At -c "select set_config('app.current_user','$U12',false);" -c "
do \$\$
declare i int;
begin
  for i in 1..9 loop
    insert into public.reports (reporter_id, target_user_id, type, detail)
    values ('$U12', '$U11', 'test', 'U12 舉報 ' || i);
  end loop;
end \$\$;" >/dev/null
psql -U tester -At -c "begin; select set_config('app.current_user','$U12',false); insert into public.reports (reporter_id, target_user_id, type, detail) values ('$U12', '$U11', 'test', '競態第 10 則舉報-會話1'); select pg_sleep(2); commit;" > /tmp/b07-race-par04-1.log 2>&1 &
P1=$!
sleep 0.5
psql -U tester -At -c "begin; select set_config('app.current_user','$U12',false); insert into public.reports (reporter_id, target_user_id, type, detail) values ('$U12', '$U11', 'test', '競態第 11 則舉報-會話2'); commit;" > /tmp/b07-race-par04-2.log 2>&1 &
P2=$!
wait $P1; E1=$?; echo "PAR-04 會話1 exit=$E1"; cat /tmp/b07-race-par04-1.log
wait $P2; E2=$?; echo "PAR-04 會話2 exit=$E2"; cat /tmp/b07-race-par04-2.log
N=$(psql -U tester -At -c "select set_config('app.current_user','$U12',false);" -c "select count(*) from public.reports where reporter_id='$U12' and created_at >= date_trunc('day', now());" | tail -1)
echo "PAR-04 U12 今日舉報數 = $N"
if [ "$N" = "10" ] && [ "$E1" = "0" ] && [ "$E2" != "0" ] && grep -q "每人每日最多建立 10 則舉報" /tmp/b07-race-par04-2.log; then
  echo "B07-PAR-04 PASS：舉報競態守住（恰 10 則），第二會話被上限拒絕"
  psql -U service_role -c "insert into public.test_results values ('B07-PAR-04','PASS','舉報競態守住（恰 10 則），第二會話被上限拒絕') on conflict (test_id) do update set status='PASS', detail=excluded.detail;"
else
  echo "B07-PAR-04 FAIL：計數=$N，會話1 exit=$E1，會話2 exit=$E2"
  psql -U service_role -c "insert into public.test_results values ('B07-PAR-04','FAIL','舉報競態異常：計數=$N，會話1 exit=$E1，會話2 exit=$E2') on conflict (test_id) do update set status='FAIL', detail=excluded.detail;"
  OVERALL=1
fi

# ============================================================
# B07-PAR-05：對話總上限競態——U13 已有 14 條（14 個不同情境），兩會話同時在
# 兩個新情境建第 15／16 條，恰一條成功（失敗方為總上限訊息）。
# 判定：U13 當日對話計數恰 15、恰一會話失敗、失敗方日誌含 15 條總上限訊息。
# ============================================================
echo "== PAR-05 前置：建立 16 個不同情境帖（U11）並寫入 U13 今日 14 條對話"
psql -U service_role -At -c "insert into public.posts (id, author_id, kind, title, body, status, created_at, event_id) values
  ('aaaaaaaa-14e6-4000-8000-0000000000e6', '$U11', 'free', 'PAR05 帖 01', '內文', 'published', now() - interval '1 day', 'test-ctx-par05-01'),
  ('aaaaaaaa-14e7-4000-8000-0000000000e7', '$U11', 'free', 'PAR05 帖 02', '內文', 'published', now() - interval '1 day', 'test-ctx-par05-02'),
  ('aaaaaaaa-14e8-4000-8000-0000000000e8', '$U11', 'free', 'PAR05 帖 03', '內文', 'published', now() - interval '1 day', 'test-ctx-par05-03'),
  ('aaaaaaaa-14e9-4000-8000-0000000000e9', '$U11', 'free', 'PAR05 帖 04', '內文', 'published', now() - interval '1 day', 'test-ctx-par05-04'),
  ('aaaaaaaa-14ea-4000-8000-0000000000ea', '$U11', 'free', 'PAR05 帖 05', '內文', 'published', now() - interval '1 day', 'test-ctx-par05-05'),
  ('aaaaaaaa-14eb-4000-8000-0000000000eb', '$U11', 'free', 'PAR05 帖 06', '內文', 'published', now() - interval '1 day', 'test-ctx-par05-06'),
  ('aaaaaaaa-14ec-4000-8000-0000000000ec', '$U11', 'free', 'PAR05 帖 07', '內文', 'published', now() - interval '1 day', 'test-ctx-par05-07'),
  ('aaaaaaaa-14ed-4000-8000-0000000000ed', '$U11', 'free', 'PAR05 帖 08', '內文', 'published', now() - interval '1 day', 'test-ctx-par05-08'),
  ('aaaaaaaa-14ee-4000-8000-0000000000ee', '$U11', 'free', 'PAR05 帖 09', '內文', 'published', now() - interval '1 day', 'test-ctx-par05-09'),
  ('aaaaaaaa-14ef-4000-8000-0000000000ef', '$U11', 'free', 'PAR05 帖 10', '內文', 'published', now() - interval '1 day', 'test-ctx-par05-10'),
  ('aaaaaaaa-14f0-4000-8000-0000000000f0', '$U11', 'free', 'PAR05 帖 11', '內文', 'published', now() - interval '1 day', 'test-ctx-par05-11'),
  ('aaaaaaaa-14f1-4000-8000-0000000000f1', '$U11', 'free', 'PAR05 帖 12', '內文', 'published', now() - interval '1 day', 'test-ctx-par05-12'),
  ('aaaaaaaa-14f2-4000-8000-0000000000f2', '$U11', 'free', 'PAR05 帖 13', '內文', 'published', now() - interval '1 day', 'test-ctx-par05-13'),
  ('aaaaaaaa-14f3-4000-8000-0000000000f3', '$U11', 'free', 'PAR05 帖 14', '內文', 'published', now() - interval '1 day', 'test-ctx-par05-14'),
  ('aaaaaaaa-14f4-4000-8000-0000000000f4', '$U11', 'free', 'PAR05 帖 15', '內文', 'published', now() - interval '1 day', 'test-ctx-par05-15'),
  ('aaaaaaaa-14f5-4000-8000-0000000000f5', '$U11', 'free', 'PAR05 帖 16', '內文', 'published', now() - interval '1 day', 'test-ctx-par05-16')
  on conflict (id) do nothing;" >/dev/null
psql -U tester -At -c "select set_config('app.current_user','$U13',false);" -c "
do \$\$
declare
  posts uuid[] := array[
    'aaaaaaaa-14e6-4000-8000-0000000000e6', 'aaaaaaaa-14e7-4000-8000-0000000000e7',
    'aaaaaaaa-14e8-4000-8000-0000000000e8', 'aaaaaaaa-14e9-4000-8000-0000000000e9',
    'aaaaaaaa-14ea-4000-8000-0000000000ea', 'aaaaaaaa-14eb-4000-8000-0000000000eb',
    'aaaaaaaa-14ec-4000-8000-0000000000ec', 'aaaaaaaa-14ed-4000-8000-0000000000ed',
    'aaaaaaaa-14ee-4000-8000-0000000000ee', 'aaaaaaaa-14ef-4000-8000-0000000000ef',
    'aaaaaaaa-14f0-4000-8000-0000000000f0', 'aaaaaaaa-14f1-4000-8000-0000000000f1',
    'aaaaaaaa-14f2-4000-8000-0000000000f2', 'aaaaaaaa-14f3-4000-8000-0000000000f3'];
  i int;
begin
  for i in 1..14 loop
    insert into public.conversations (post_id, initiator_id, owner_id)
    values (posts[i], '$U13', '$U11');
  end loop;
end \$\$;" >/dev/null
psql -U tester -At -c "begin; select set_config('app.current_user','$U13',false); insert into public.conversations (post_id, initiator_id, owner_id) values ('aaaaaaaa-14f4-4000-8000-0000000000f4', '$U13', '$U11'); select pg_sleep(2); commit;" > /tmp/b07-race-par05-1.log 2>&1 &
P1=$!
sleep 0.5
psql -U tester -At -c "begin; select set_config('app.current_user','$U13',false); insert into public.conversations (post_id, initiator_id, owner_id) values ('aaaaaaaa-14f5-4000-8000-0000000000f5', '$U13', '$U11'); commit;" > /tmp/b07-race-par05-2.log 2>&1 &
P2=$!
wait $P1; E1=$?; echo "PAR-05 會話1 exit=$E1"; cat /tmp/b07-race-par05-1.log
wait $P2; E2=$?; echo "PAR-05 會話2 exit=$E2"; cat /tmp/b07-race-par05-2.log
N=$(psql -U service_role -At -c "select count(*) from public.conversations where initiator_id='$U13' and created_at >= date_trunc('day', now());" | tail -1)
echo "PAR-05 U13 今日對話數 = $N"
if [ "$N" = "15" ] && [ "$E1" = "0" ] && [ "$E2" != "0" ] && grep -q "每人每日最多建立 15 條對話" /tmp/b07-race-par05-2.log; then
  echo "B07-PAR-05 PASS：對話總上限競態守住（恰 15 條），第二會話被總上限拒絕"
  psql -U service_role -c "insert into public.test_results values ('B07-PAR-05','PASS','對話總上限競態守住（恰 15 條），第二會話被總上限拒絕') on conflict (test_id) do update set status='PASS', detail=excluded.detail;"
else
  echo "B07-PAR-05 FAIL：計數=$N，會話1 exit=$E1，會話2 exit=$E2"
  psql -U service_role -c "insert into public.test_results values ('B07-PAR-05','FAIL','對話總上限競態異常：計數=$N，會話1 exit=$E1，會話2 exit=$E2') on conflict (test_id) do update set status='FAIL', detail=excluded.detail;"
  OVERALL=1
fi

exit $OVERALL

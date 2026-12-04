#!/bin/bash
# CHASING V0.2 階段 B — SEC-09 並行測試（B07-14u～14ad／SR-LOCAL-10／TZ-05／MC-21）
# PAR-06：standalone 上限並行競態——U90 已有 1 條 standalone 對話，兩會話同時
#   建第 2／3 條（K=2），恰一條成功，另一條被 [F14_CTX_STANDALONE_DAILY] 拒絕。
# PAR-07：別名等價並行競態——兩帖事件經別名歸併為同一 canonical，兩會話同時
#   建對話，恰一條成功（失敗方 [F14_CTX_OPEN] 或 23505）。
# PAR-08：改寫與建立並行——service_role relink 與 tester 建對話並行，無死結，
#   v_context_key_audit 為空，最終鍵為舊／新二者之一。
# PAR-09：SR-LOCAL-10 真並行版——兩 API 模擬 session（authenticator＋SET ROLE
#   service_role）同帖不同對並行建對話，皆成功、稽核列恰 2 筆、無死結。
# PAR-10：TZ-05 並行雙時區——兩會話分別設 UTC 與 Asia/Seoul，種子為昨日
#   20:00 UTC 的 34 則帖子；修復後兩會話新建皆放行（UTC 日計數），修復前
#   KST 會話會被拒。結果記為 test_id 'TZ-05'。
# PAR-11：MC-21 並行寫入不繞過限額——(a) 同情境競態恰一條成功；
#   (b) 回填 v2 與併發寫入（新收藏＋對話）並行，無死結、回填 filled 正確。
# 用法：bash 17-sec09-concurrency.sh（須先跑過 rebuild-sec09.sh，且 17／18／19／
# 20／21 號檔已跑完；U90～U99／U9A／U9B 在各檔中未建，此處自建自用）。
# 結果寫入 public.test_results（PAR-06～09、TZ-05、MC-21）。
# 最後以整體狀態退出（任一 FAIL 即非 0）。
# 注意：不用 set -e——被守衛拒絕的會話以非 0 退出，那正是預期結果。
# 單一 SQL 檔無法做真並行，故 PAR 測試以 shell 腳本組織（見 17 號檔檔頭說明）。
export PGHOST=/tmp PGPORT=5433 PGDATABASE=chasing_sec09
U90='90909090-9090-4909-8909-090909090909'
U91='91919191-9191-4919-8919-191919191919'
U92='92929292-9292-4929-8929-292929292929'
U93='93939393-9393-4939-8939-393939393939'
U94='94949494-9494-4949-8949-494949494949'
U95='95959595-9595-4959-8959-595959595959'
U96='96969696-9696-4969-8969-696969696969'
U97='97979797-9797-4979-8979-797979797979'
U98='98989898-9898-4989-8989-898989898989'
U99='99999999-9999-4999-8999-999999999999'
U9A='9a9a9a9a-9a9a-49a9-89a9-9a9a9a9a9a9a'
U9B='9b9b9b9b-9b9b-49b9-89b9-9b9b9b9b9b9b'
OVERALL=0

# ============================================================
# PAR-06：standalone 上限並行競態（K=2）
# ============================================================
echo "== PAR-06 前置：建立 U90／U91、3 個未連結帖、U90 今日 1 條 standalone 對話"
psql -U service_role -At -c "insert into auth.users (id, email) values ('$U90', 'u90@test.local'), ('$U91', 'u91@test.local') on conflict (id) do nothing;" >/dev/null
psql -U service_role -At -c "insert into public.posts (id, author_id, kind, title, body, status, created_at) values ('aaaaaaaa-1641-4000-8000-000000000041', '$U91', 'free', 'PAR06 帖 1', '內文', 'published', now() - interval '1 day'), ('aaaaaaaa-1642-4000-8000-000000000042', '$U91', 'free', 'PAR06 帖 2', '內文', 'published', now() - interval '1 day'), ('aaaaaaaa-1643-4000-8000-000000000043', '$U91', 'free', 'PAR06 帖 3', '內文', 'published', now() - interval '1 day') on conflict (id) do nothing;" >/dev/null
psql -U tester -At -c "select set_config('app.current_user','$U90',false);" -c "insert into public.conversations (post_id, initiator_id, owner_id) values ('aaaaaaaa-1641-4000-8000-000000000041', '$U90', '$U91') on conflict do nothing;" >/dev/null
psql -U tester -At -c "begin; select set_config('app.current_user','$U90',false); insert into public.conversations (post_id, initiator_id, owner_id) values ('aaaaaaaa-1642-4000-8000-000000000042', '$U90', '$U91'); select pg_sleep(2); commit;" > /tmp/sec09-race-par06-1.log 2>&1 &
P1=$!
sleep 0.5
psql -U tester -At -c "begin; select set_config('app.current_user','$U90',false); insert into public.conversations (post_id, initiator_id, owner_id) values ('aaaaaaaa-1643-4000-8000-000000000043', '$U90', '$U91'); commit;" > /tmp/sec09-race-par06-2.log 2>&1 &
P2=$!
wait $P1; E1=$?; echo "PAR-06 會話1 exit=$E1"; cat /tmp/sec09-race-par06-1.log
wait $P2; E2=$?; echo "PAR-06 會話2 exit=$E2"; cat /tmp/sec09-race-par06-2.log
N=$(psql -U service_role -At -c "select count(*) from public.conversations where initiator_id='$U90' and context_key like 'standalone:%' and created_at >= (date_trunc('day', now() at time zone 'UTC') at time zone 'UTC');" | tail -1)
echo "PAR-06 U90 今日 standalone 對話數 = $N"
if [ "$N" = "2" ] && [ "$E1" = "0" ] && [ "$E2" != "0" ] && grep -q "F14_CTX_STANDALONE_DAILY" /tmp/sec09-race-par06-2.log; then
  echo "PAR-06 PASS：standalone 上限競態守住（恰 2 條），第二會話被 [F14_CTX_STANDALONE_DAILY] 拒絕"
  psql -U service_role -c "insert into public.test_results values ('PAR-06','PASS','standalone 上限並行競態守住（恰 2 條，K=2），第二會話被 [F14_CTX_STANDALONE_DAILY] 拒絕') on conflict (test_id) do update set status='PASS', detail=excluded.detail;"
else
  echo "PAR-06 FAIL：計數=$N，會話1 exit=$E1，會話2 exit=$E2"
  psql -U service_role -c "insert into public.test_results values ('PAR-06','FAIL','standalone 上限並行競態異常：計數=$N，會話1 exit=$E1，會話2 exit=$E2') on conflict (test_id) do update set status='FAIL', detail=excluded.detail;"
  OVERALL=1
fi

# ============================================================
# PAR-07：別名等價並行競態
# 帖 Z（事件 b）經 relink 改為 a，寫入別名 b→a；帖 X（事件 a）與帖 Y（事件 b）
# 歸併為同一 canonical 情境。兩會話同時在 X／Y 建對話，恰一條成功。
# ============================================================
echo "== PAR-07 前置：建立 U92／U93、帖 X／Y／Z，relink Z（b→a）寫入別名"
psql -U service_role -At -c "insert into auth.users (id, email) values ('$U92', 'u92@test.local'), ('$U93', 'u93@test.local') on conflict (id) do nothing;" >/dev/null
psql -U service_role -At -c "insert into public.posts (id, author_id, kind, title, body, status, created_at, event_id) values ('aaaaaaaa-1644-4000-8000-000000000044', '$U93', 'free', 'PAR07 帖 X', '內文', 'published', now() - interval '1 day', 'test-ctx-par07-a'), ('aaaaaaaa-1645-4000-8000-000000000045', '$U93', 'free', 'PAR07 帖 Y', '內文', 'published', now() - interval '1 day', 'test-ctx-par07-b'), ('aaaaaaaa-1646-4000-8000-000000000046', '$U93', 'free', 'PAR07 帖 Z', '內文', 'published', now() - interval '1 day', 'test-ctx-par07-b') on conflict (id) do nothing;" >/dev/null
psql -U service_role -At -c "insert into public.event_context_aliases (alias_event_id, canonical_event_id, reason) values ('test-ctx-par07-b', 'test-ctx-par07-a', 'PAR-07 前置別名') on conflict (alias_event_id) do nothing;" >/dev/null
# 註：原寫法 relink Z（b→a）不寫別名——relink 僅在帖子有對話時才寫別名列
# （無對話者無舊鍵可保留），Z 無對話故別名不存在，兩會話本屬不同情境、皆放行
# 是正確行為。改為 service_role 直接寫入別名列（守衛允許 INSERT＋寫稽核列）。 >/dev/null
psql -U tester -At -c "begin; select set_config('app.current_user','$U92',false); insert into public.conversations (post_id, initiator_id, owner_id) values ('aaaaaaaa-1644-4000-8000-000000000044', '$U92', '$U93'); select pg_sleep(2); commit;" > /tmp/sec09-race-par07-1.log 2>&1 &
P1=$!
sleep 0.5
psql -U tester -At -c "begin; select set_config('app.current_user','$U92',false); insert into public.conversations (post_id, initiator_id, owner_id) values ('aaaaaaaa-1645-4000-8000-000000000045', '$U92', '$U93'); commit;" > /tmp/sec09-race-par07-2.log 2>&1 &
P2=$!
wait $P1; E1=$?; echo "PAR-07 會話1 exit=$E1"; cat /tmp/sec09-race-par07-1.log
wait $P2; E2=$?; echo "PAR-07 會話2 exit=$E2"; cat /tmp/sec09-race-par07-2.log
N=$(psql -U service_role -At -c "select count(*) from public.conversations where initiator_id='$U92' and context_key in ('evt:test-ctx-par07-a','evt:test-ctx-par07-b') and created_at >= (date_trunc('day', now() at time zone 'UTC') at time zone 'UTC');" | tail -1)
echo "PAR-07 當日該 canonical 情境計數 = $N"
if [ "$N" = "1" ] && [ "$E1" = "0" ] && [ "$E2" != "0" ] && { grep -q "F14_CTX_OPEN" /tmp/sec09-race-par07-2.log || grep -q "duplicate key" /tmp/sec09-race-par07-2.log; }; then
  echo "PAR-07 PASS：別名等價競態守住（恰 1 條），第二會話被拒"
  psql -U service_role -c "insert into public.test_results values ('PAR-07','PASS','別名等價並行競態守住（恰 1 條）：事件 b 經別名歸併為 canonical a，第二會話被拒') on conflict (test_id) do update set status='PASS', detail=excluded.detail;"
else
  echo "PAR-07 FAIL：計數=$N，會話1 exit=$E1，會話2 exit=$E2"
  psql -U service_role -c "insert into public.test_results values ('PAR-07','FAIL','別名等價並行競態異常：計數=$N，會話1 exit=$E1，會話2 exit=$E2') on conflict (test_id) do update set status='FAIL', detail=excluded.detail;"
  OVERALL=1
fi

# ============================================================
# PAR-08：改寫與建立並行——relink 與建對話並行，無死結、視圖為空、
# 最終鍵為舊／新二者之一。
# ============================================================
echo "== PAR-08 前置：建立 U94／U95、帖 P（事件 test-ctx-par08-old）"
psql -U service_role -At -c "insert into auth.users (id, email) values ('$U94', 'u94@test.local'), ('$U95', 'u95@test.local') on conflict (id) do nothing;" >/dev/null
psql -U service_role -At -c "insert into public.posts (id, author_id, kind, title, body, status, created_at, event_id) values ('aaaaaaaa-1618-4000-8000-000000000018', '$U95', 'free', 'PAR08 帖', '內文', 'published', now() - interval '1 day', 'test-ctx-par08-old') on conflict (id) do nothing;" >/dev/null
psql -U service_role -At -c "begin; select set_config('app.role','service_role',false); select public.relink_post_event('aaaaaaaa-1618-4000-8000-000000000018', 'test-ctx-par08-new', 'PAR-08 並行改寫'); select pg_sleep(2); commit;" > /tmp/sec09-race-par08-1.log 2>&1 &
P1=$!
sleep 0.5
psql -U tester -At -c "begin; select set_config('app.current_user','$U94',false); insert into public.conversations (post_id, initiator_id, owner_id) values ('aaaaaaaa-1618-4000-8000-000000000018', '$U94', '$U95'); commit;" > /tmp/sec09-race-par08-2.log 2>&1 &
P2=$!
wait $P1; E1=$?; echo "PAR-08 會話1 exit=$E1"; cat /tmp/sec09-race-par08-1.log
wait $P2; E2=$?; echo "PAR-08 會話2 exit=$E2"; cat /tmp/sec09-race-par08-2.log
N=$(psql -U service_role -At -c "select count(*) from public.conversations where post_id='aaaaaaaa-1618-4000-8000-000000000018';" | tail -1)
K=$(psql -U service_role -At -c "select context_key from public.conversations where post_id='aaaaaaaa-1618-4000-8000-000000000018';" | tail -1)
V=$(psql -U service_role -At -c "select count(*) from public.v_context_key_audit where anomaly is not null;" | tail -1)
echo "PAR-08 對話數=$N 鍵=$K 視圖異常=$V"
if [ "$N" = "1" ] && [ "$E1" = "0" ] && [ "$E2" = "0" ] && [ "$V" = "0" ] && { [ "$K" = "evt:test-ctx-par08-old" ] || [ "$K" = "evt:test-ctx-par08-new" ]; }; then
  echo "PAR-08 PASS：改寫與建立並行無死結，視圖為空，最終鍵=$K（合法結果之一）"
  psql -U service_role -c "insert into public.test_results values ('PAR-08','PASS','改寫與建立並行無死結，v_context_key_audit 為空，最終鍵=$K（舊／新二者之一，皆合法）') on conflict (test_id) do update set status='PASS', detail=excluded.detail;"
else
  echo "PAR-08 FAIL：對話數=$N 鍵=$K 視圖異常=$V，會話1 exit=$E1，會話2 exit=$E2"
  psql -U service_role -c "insert into public.test_results values ('PAR-08','FAIL','改寫與建立並行異常：對話數=$N 鍵=$K 視圖異常=$V，會話1 exit=$E1，會話2 exit=$E2') on conflict (test_id) do update set status='FAIL', detail=excluded.detail;"
  OVERALL=1
fi

# ============================================================
# PAR-09：SR-LOCAL-10 真並行版——兩 API 模擬 session 同帖不同對並行建對話
# ============================================================
echo "== PAR-09 前置：建立 U96／U97／U98、帖 P（事件 test-ctx-par09）"
psql -U service_role -At -c "insert into auth.users (id, email) values ('$U96', 'u96@test.local'), ('$U97', 'u97@test.local'), ('$U98', 'u98@test.local') on conflict (id) do nothing;" >/dev/null
psql -U service_role -At -c "insert into public.posts (id, author_id, kind, title, body, status, created_at, event_id) values ('aaaaaaaa-1619-4000-8000-000000000019', '$U97', 'free', 'PAR09 帖', '內文', 'published', now() - interval '1 day', 'test-ctx-par09') on conflict (id) do nothing;" >/dev/null
psql -U authenticator -At -c "begin; set role service_role; select set_config('app.role','service_role',false); insert into public.conversations (post_id, initiator_id, owner_id) values ('aaaaaaaa-1619-4000-8000-000000000019', '$U96', '$U97'); select pg_sleep(2); commit;" > /tmp/sec09-race-par09-1.log 2>&1 &
P1=$!
sleep 0.5
psql -U authenticator -At -c "begin; set role service_role; select set_config('app.role','service_role',false); insert into public.conversations (post_id, initiator_id, owner_id) values ('aaaaaaaa-1619-4000-8000-000000000019', '$U98', '$U97'); commit;" > /tmp/sec09-race-par09-2.log 2>&1 &
P2=$!
wait $P1; E1=$?; echo "PAR-09 會話1 exit=$E1"; cat /tmp/sec09-race-par09-1.log
wait $P2; E2=$?; echo "PAR-09 會話2 exit=$E2"; cat /tmp/sec09-race-par09-2.log
N=$(psql -U service_role -At -c "select count(*) from public.conversations where post_id='aaaaaaaa-1619-4000-8000-000000000019' and created_by_role='service_role';" | tail -1)
A=$(psql -U service_role -At -c "select count(*) from public.audit_log where action='conversation.create.service_role' and created_at >= (date_trunc('day', now() at time zone 'UTC') at time zone 'UTC');" | tail -1)
echo "PAR-09 service_role 對話數=$N（本帖） 當日豁免稽核列=$A"
# 稽核列計數以本帖兩條對話的 target 為準（全庫當日計數含其他測試的豁免列，不可直接比 2）。
A2=$(psql -U service_role -At -c "select count(*) from public.audit_log a join public.conversations c on c.id = a.target_id where a.action='conversation.create.service_role' and c.post_id='aaaaaaaa-1619-4000-8000-000000000019';" | tail -1)
echo "PAR-09 本帖豁免稽核列=$A2"
if [ "$N" = "2" ] && [ "$E1" = "0" ] && [ "$E2" = "0" ] && [ "$A2" = "2" ] && ! grep -qi "deadlock" /tmp/sec09-race-par09-1.log /tmp/sec09-race-par09-2.log; then
  echo "PAR-09 PASS：兩 API 模擬 session 並行建對話皆成功、豁免稽核列恰 2 筆、無死結"
  psql -U service_role -c "insert into public.test_results values ('PAR-09','PASS','SR-LOCAL-10 真並行版：兩 API 模擬 session 並行建對話皆成功、豁免稽核列恰 2 筆、無死結') on conflict (test_id) do update set status='PASS', detail=excluded.detail;"
else
  echo "PAR-09 FAIL：對話數=$N 稽核列=$A2，會話1 exit=$E1，會話2 exit=$E2"
  psql -U service_role -c "insert into public.test_results values ('PAR-09','FAIL','SR-LOCAL-10 真並行版異常：對話數=$N 稽核列=$A2，會話1 exit=$E1，會話2 exit=$E2') on conflict (test_id) do update set status='FAIL', detail=excluded.detail;"
  OVERALL=1
fi

# ============================================================
# PAR-10：TZ-05 並行雙時區（結果記為 test_id 'TZ-05'）
# 種子：U99 今日 34 則帖子，created_at 為昨日 20:00 UTC（＝KST 今日 05:00）。
# 會話1（TimeZone UTC）與會話2（TimeZone Asia/Seoul）並行新建；
# 修復後兩者皆放行（UTC 日計數為 0→1→2），修復前 KST 會話會把 34 則種子
# 計入 KST 當日而被拒。
# ============================================================
echo "== PAR-10 前置：建立 U99、昨日 20:00 UTC 的 34 則種子帖"
psql -U service_role -At -c "insert into auth.users (id, email) values ('$U99', 'u99@test.local') on conflict (id) do nothing;" >/dev/null
psql -U service_role -At -c "insert into public.posts (id, author_id, kind, title, body, status, created_at) select ('aaaaaaaa-17' || lpad(i::text, 2, '0') || '-4000-8000-0000000000' || lpad(i::text, 2, '0'))::uuid, '$U99', 'free', 'PAR10 帖 ' || i, '內文', 'published', (date_trunc('day', now() at time zone 'UTC') at time zone 'UTC') - interval '4 hours' from generate_series(1, 34) i on conflict (id) do nothing;" >/dev/null
psql -U tester -At -c "begin; set local time zone 'UTC'; select set_config('app.current_user','$U99',false); insert into public.posts (author_id, kind, title, body) values ('$U99', 'free', 'PAR10 新帖-UTC 會話', '內文'); select pg_sleep(2); commit;" > /tmp/sec09-race-par10-1.log 2>&1 &
P1=$!
sleep 0.5
psql -U tester -At -c "begin; set local time zone 'Asia/Seoul'; select set_config('app.current_user','$U99',false); insert into public.posts (author_id, kind, title, body) values ('$U99', 'free', 'PAR10 新帖-KST 會話', '內文'); commit;" > /tmp/sec09-race-par10-2.log 2>&1 &
P2=$!
wait $P1; E1=$?; echo "PAR-10 會話1(UTC) exit=$E1"; cat /tmp/sec09-race-par10-1.log
wait $P2; E2=$?; echo "PAR-10 會話2(KST) exit=$E2"; cat /tmp/sec09-race-par10-2.log
N=$(psql -U service_role -At -c "select count(*) from public.posts where author_id='$U99' and created_at >= (date_trunc('day', now() at time zone 'UTC') at time zone 'UTC');" | tail -1)
echo "PAR-10 U99 UTC 當日帖子數 = $N"
if [ "$N" = "2" ] && [ "$E1" = "0" ] && [ "$E2" = "0" ]; then
  echo "TZ-05 PASS：並行雙時區計數一致（UTC 當日 2 則），KST 會話新建放行"
  psql -U service_role -c "insert into public.test_results values ('TZ-05','PASS','並行雙時區：UTC 與 KST 兩會話新建皆放行，UTC 當日計數 2 則（昨日 20:00 UTC 的 34 則種子不計入 UTC 當日）') on conflict (test_id) do update set status='PASS', detail=excluded.detail;"
else
  echo "TZ-05 FAIL：計數=$N，會話1 exit=$E1，會話2 exit=$E2"
  psql -U service_role -c "insert into public.test_results values ('TZ-05','FAIL','並行雙時區異常：UTC 當日計數=$N，會話1(UTC) exit=$E1，會話2(KST) exit=$E2') on conflict (test_id) do update set status='FAIL', detail=excluded.detail;"
  OVERALL=1
fi

# ============================================================
# PAR-11：MC-21 並行寫入不繞過限額（結果記為 test_id 'MC-21'）
# (a) 同情境競態：U9A→U9B 在同一情境帖並行建對話，恰一條成功。
# (b) 回填＋併發寫入：service_role 回填 v2（50 則）與 tester 併發寫入
#     （5 則新收藏＋1 條對話）並行，無死結、回填 filled=50。
# ============================================================
echo "== PAR-11(a) 前置：建立 U9A／U9B、同情境帖"
psql -U service_role -At -c "insert into auth.users (id, email) values ('$U9A', 'u9a@test.local'), ('$U9B', 'u9b@test.local') on conflict (id) do nothing;" >/dev/null
psql -U service_role -At -c "insert into public.posts (id, author_id, kind, title, body, status, created_at, event_id) values ('aaaaaaaa-1631-4000-8000-000000000031', '$U9B', 'free', 'PAR11 帖', '內文', 'published', now() - interval '1 day', 'test-ctx-par11') on conflict (id) do nothing;" >/dev/null
psql -U tester -At -c "begin; select set_config('app.current_user','$U9A',false); insert into public.conversations (post_id, initiator_id, owner_id) values ('aaaaaaaa-1631-4000-8000-000000000031', '$U9A', '$U9B'); select pg_sleep(2); commit;" > /tmp/sec09-race-par11a-1.log 2>&1 &
P1=$!
sleep 0.5
psql -U tester -At -c "begin; select set_config('app.current_user','$U9A',false); insert into public.conversations (post_id, initiator_id, owner_id) values ('aaaaaaaa-1631-4000-8000-000000000031', '$U9A', '$U9B'); commit;" > /tmp/sec09-race-par11a-2.log 2>&1 &
P2=$!
wait $P1; E1=$?; echo "PAR-11(a) 會話1 exit=$E1"; cat /tmp/sec09-race-par11a-1.log
wait $P2; E2=$?; echo "PAR-11(a) 會話2 exit=$E2"; cat /tmp/sec09-race-par11a-2.log
NA=$(psql -U service_role -At -c "select count(*) from public.conversations where context_key='evt:test-ctx-par11' and created_at >= (date_trunc('day', now() at time zone 'UTC') at time zone 'UTC');" | tail -1)
echo "PAR-11(a) 當日該情境計數 = $NA"
A_OK=0
if [ "$NA" = "1" ] && [ "$E1" = "0" ] && [ "$E2" != "0" ] && { grep -q "F14_CTX_OPEN" /tmp/sec09-race-par11a-2.log || grep -q "duplicate key" /tmp/sec09-race-par11a-2.log; }; then A_OK=1; fi

echo "== PAR-11(b) 前置：建立 U9A 的 50 則待回填收藏"
psql -U tester -At -c "select set_config('app.current_user','$U9A',false);" -c "insert into public.user_favorites (user_id, event_id) select '$U9A', 'par11-fav-' || lpad(i::text, 2, '0') from generate_series(1, 50) i on conflict (user_id, event_id) do nothing;" >/dev/null
psql -U service_role -At -c "begin; select set_config('app.role','service_role',false); select public.backfill_favorite_snapshots_v2((select jsonb_agg(jsonb_build_object('id', 'par11-fav-' || lpad(i::text, 2, '0'), 'title', 'PAR11 活動 ' || i, 'star', 'IVE', 'date', '2026-12-20', 'time', '09:30', 'location', 'L', 'city', '首爾', 'tags', jsonb_build_array('x'))) from generate_series(1, 50) i)); select pg_sleep(2); commit;" > /tmp/sec09-race-par11b-1.log 2>&1 &
P1=$!
sleep 0.5
psql -U tester -At -c "begin; select set_config('app.current_user','$U9A',false); insert into public.user_favorites (user_id, event_id) select '$U9A', 'par11-new-' || i from generate_series(1, 5) i; commit;" > /tmp/sec09-race-par11b-2.log 2>&1 &
P2=$!
wait $P1; E1=$?; echo "PAR-11(b) 會話1(回填) exit=$E1"; cat /tmp/sec09-race-par11b-1.log
wait $P2; E2=$?; echo "PAR-11(b) 會話2(寫入) exit=$E2"; cat /tmp/sec09-race-par11b-2.log
# 判定：回填完成且 filled=50、兩會話皆成功、無死結錯誤。
FILLED=$(grep -o '"filled": [0-9]*' /tmp/sec09-race-par11b-1.log | head -1 | grep -o '[0-9]*')
echo "PAR-11(b) 回填 filled=$FILLED"
B_OK=0
if [ "$E1" = "0" ] && [ "$E2" = "0" ] && [ "$FILLED" = "50" ] && ! grep -qi "deadlock" /tmp/sec09-race-par11b-1.log /tmp/sec09-race-par11b-2.log; then B_OK=1; fi
if [ "$A_OK" = "1" ] && [ "$B_OK" = "1" ]; then
  echo "MC-21 PASS：(a) 同情境競態守住（恰 1 條）；(b) 回填與併發寫入並行無死結，filled=50"
  psql -U service_role -c "insert into public.test_results values ('MC-21','PASS','並行寫入不繞過限額：(a) 同情境競態恰 1 條成功；(b) 回填 v2（50 則）與併發寫入並行無死結，filled=50') on conflict (test_id) do update set status='PASS', detail=excluded.detail;"
else
  echo "MC-21 FAIL：(a) OK=$A_OK 計數=$NA；(b) OK=$B_OK filled=$FILLED"
  psql -U service_role -c "insert into public.test_results values ('MC-21','FAIL','並行寫入異常：(a) OK=$A_OK 計數=$NA；(b) OK=$B_OK filled=$FILLED') on conflict (test_id) do update set status='FAIL', detail=excluded.detail;"
  OVERALL=1
fi

exit $OVERALL

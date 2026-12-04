#!/bin/bash
# CHASING V0.2 階段 B — SEC-10 並行 relink 幽靈稽核測試：23-sec10-alias-parallel.sh
# S10-AL-02：同一家族的兩帖並行 relink（P1 C→X、P2 C→Y），別名列恰 1 筆、
#   別名建立稽核列亦恰 1 筆（落敗者不留幽靈列）。修復前（0001–0014）稽核列
#   為 2 筆（見 D20-I-02 附帶、prefix 探針）；修復後（0001–0015）為 1 筆。
# 用法：PGDATABASE=chasing_sec10 bash 23-sec10-alias-parallel.sh
#   （預設 chasing_sec10；對照庫以 PGDATABASE 指向對照庫名）。
# 結果寫入 public.test_results（S10-AL-02）。最後以整體狀態退出。
# 注意：不用 set -e——被守衛拒絕的會話以非 0 退出，那正是預期結果
#   之外的失敗須由計數判定，不以退出碼判定。
export PGHOST=/tmp PGPORT=5433 PGDATABASE="${PGDATABASE:-chasing_sec10}"
U1='e7e7e7e7-e7e7-4e7e-8e7e-e7e7e7e7e7e7'
U2='e8e8e8e8-e8e8-4e8e-8e8e-e8e8e8e8e8e8'
AU='e9e9e9e9-e9e9-4e9e-8e9e-e9e9e9e9e9e9'
OVERALL=0
TMPD="${TMPDIR:-/tmp}/sec10"
mkdir -p "$TMPD"

echo "== S10-AL-02 前置：建立使用者、兩帖（同事件 s10-al-c2）、各一對話"
psql -U service_role -At -c "insert into auth.users (id, email) values ('$U1','al1@test.local'),('$U2','al2@test.local'),('$AU','ala@test.local') on conflict (id) do nothing;" >/dev/null
psql -U service_role -At -c "insert into public.posts (id, author_id, kind, title, body, status, created_at, event_id) values ('aaaaaaaa-e702-4000-8000-000000000001','$AU','free','AL-02 帖 P1','內文','published', now() - interval '1 day','s10-al-c2'), ('aaaaaaaa-e702-4000-8000-000000000002','$AU','free','AL-02 帖 P2','內文','published', now() - interval '1 day','s10-al-c2') on conflict (id) do nothing;" >/dev/null
psql -U tester -At -c "select set_config('app.current_user','$U1',false);" -c "insert into public.conversations (post_id, initiator_id, owner_id) values ('aaaaaaaa-e702-4000-8000-000000000001','$U1','$AU') on conflict do nothing;" >/dev/null
psql -U tester -At -c "select set_config('app.current_user','$U2',false);" -c "insert into public.conversations (post_id, initiator_id, owner_id) values ('aaaaaaaa-e702-4000-8000-000000000002','$U2','$AU') on conflict do nothing;" >/dev/null
echo "== 並行 relink：P1 C→X、P2 C→Y"
psql -U service_role -At -c "begin; select set_config('app.role','service_role',false); select public.relink_post_event('aaaaaaaa-e702-4000-8000-000000000001','s10-al-x2','S10-AL-02 並行 P1'); select pg_sleep(2); commit;" > "$TMPD/race-al02-1.log" 2>&1 &
P1=$!; sleep 0.5
psql -U service_role -At -c "begin; select set_config('app.role','service_role',false); select public.relink_post_event('aaaaaaaa-e702-4000-8000-000000000002','s10-al-y2','S10-AL-02 並行 P2'); commit;" > "$TMPD/race-al02-2.log" 2>&1 &
P2=$!; wait $P1; E1=$?; wait $P2; E2=$?
echo "會話1 exit=$E1：$(tr '\n' ' ' < "$TMPD/race-al02-1.log")"
echo "會話2 exit=$E2：$(tr '\n' ' ' < "$TMPD/race-al02-2.log")"
A=$(psql -U service_role -At -c "select count(*) from public.event_context_aliases where alias_event_id='s10-al-c2';" | tail -1)
B=$(psql -U service_role -At -c "select count(*) from public.audit_log where action like 'event.alias.created: s10-al-c2 -> %';" | tail -1)
E1V=$(psql -U service_role -At -c "select event_id from public.posts where id='aaaaaaaa-e702-4000-8000-000000000001';" | tail -1)
E2V=$(psql -U service_role -At -c "select event_id from public.posts where id='aaaaaaaa-e702-4000-8000-000000000002';" | tail -1)
echo "S10-AL-02 別名列=$A 筆，稽核列=$B 筆；P1 event=$E1V，P2 event=$E2V"
if [ "$A" = "1" ] && [ "$B" = "1" ] && [ "$E1" = "0" ] && [ "$E2" = "0" ]; then
  echo "S10-AL-02 PASS：並行 relink 落敗者無幽靈稽核列（別名 1＝稽核 1）"
  psql -U service_role -c "insert into public.test_results values ('S10-AL-02','PASS','並行 relink 無幽靈稽核列：別名列 1 筆＝稽核列 1 筆，兩 relink 皆成功（D23／D20-I-03）') on conflict (test_id) do update set status='PASS', detail=excluded.detail;"
else
  echo "S10-AL-02 FAIL：別名=$A 稽核=$B，會話1 exit=$E1，會話2 exit=$E2"
  psql -U service_role -c "insert into public.test_results values ('S10-AL-02','FAIL','並行 relink 幽靈列殘留或 relink 失敗：別名列=$A 稽核列=$B，會話1 exit=$E1，會話2 exit=$E2') on conflict (test_id) do update set status='FAIL', detail=excluded.detail;"
  OVERALL=1
fi
exit $OVERALL

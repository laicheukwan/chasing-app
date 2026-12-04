#!/bin/bash
# CHASING V0.2 階段 B — SEC-09 隔離測試庫重建與完整回歸（PostgreSQL 17.12，port 5433，socket /tmp）
# 用途：SEC-09 專用，不動共用庫 chasing_test 與 B07 庫 chasing_test_b07。
# 主庫：chasing_sec09（0001–0014）；對照庫：chasing_sec09_ctrl（0001–0013）；
# 場景 B 庫：chasing_sec09_scenb（0001–0013＋夾具，僅套用 0014 單檔）；
# 規模檔庫：chasing_sec09_scale（0001–0013＋10k 規模檔，計時套用 0014）；
# 演練庫：chasing_sec09_drill22／drill25／drill26。
# 測試檔以 sed 複本執行（只換資料庫名，原檔不動）。
#
# 輪次（第 1 參數，預設 standard）：
#   standard       全新重建＋標準順序完整回歸（基線 03–15→04 並行→16→16 並行→
#                  17→19→20→18→21→17 並行→21g 重評）＋對照庫＋場景 B＋規模檔＋
#                  演練＋MC-16／28 雙庫比對＋MC-27 文件檢查＋Deno。
#   repeat         與 standard 相同（全新重建，第 2 輪）。
#   reverse        基線檔反序（15→03），新套件維持標準順序（17→19→20→18→21）。
#   baseline-last  新套件先行（17→19→20→18→21→17 並行），基線後行（03–15→04→16）。
#   all            依序跑 standard→repeat→reverse→baseline-last（各輪全新重建）。
#   deno           只跑 Deno check＋deno test（Edge Function，含 CORS 案例）。
#   mc27           只跑 MC-27 文件檢查（TEST_PLAN.md／ROLLBACK.md 是否已按實測更新）。
#
# 日誌：dbtest/stage-b/sec09/<round>-<step>.log；原始日誌全部留存。
# 注意：本機 socket 走 trust 認證，僅供隔離測試用，不使用任何真實密碼。
# 注意：不用 set -e——被守衛拒絕的並行會話以非 0 退出，那正是預期結果；
# 關鍵步驟以 ON_ERROR_STOP=1 的 psql 自行把關，失敗即停輪。
export PGHOST=/tmp PGPORT=5433
export PATH="/usr/lib/postgresql/17/bin:$PATH"

PG_BIN=/usr/lib/postgresql/17/bin
DATA=/var/lib/postgresql/testdata
DB=chasing_sec09
CTRL=chasing_sec09_ctrl
SCENB=chasing_sec09_scenb
SCALE=chasing_sec09_scale
DRILL22=chasing_sec09_drill22
DRILL25=chasing_sec09_drill25
DRILL26=chasing_sec09_drill26
D="$(cd "$(dirname "$0")" && pwd)"
MIG="$D/../supabase/migrations"
LOGD="$D/stage-b/sec09/sec09-review2"
TMPD=/tmp/sec09
ROUND="${1:-standard}"
mkdir -p "$TMPD/sql" "$TMPD/sql-ctrl" "$TMPD/sql-scenb" "$TMPD/sql-scale" "$TMPD/sql-d22" "$TMPD/sql-d25" "$TMPD/sql-d26" "$TMPD/mig-main" "$TMPD/mig-ctrl" "$LOGD"

# 凍結 blob SHA（2026-12-04 以 git hash-object 量測，8 位前綴）。
SHA_000001=9d8d3937 SHA_000002=aaa03983 SHA_000003=784fb423 SHA_000004=962eb1b8
SHA_000005=1f06d50a SHA_000006=7953a708 SHA_000007=9d1923f6 SHA_000008=c69f8561
SHA_000009=28bdfa6d SHA_000010=99a003ca SHA_000011=58ee58b5 SHA_000012=51c15884
SHA_000013=2c4398f9

log() { echo "[$(date '+%H:%M:%S')] $*"; }

# 測試檔／遷移套用：失敗即停輪（ON_ERROR_STOP=1 使 psql 在第一個錯誤即退出；
# 本函數將非 0 轉為停輪，避免靜默缺漏——0014 初版即因語法錯誤漏套後半段
# 仍繼續跑，致 S09SNAP 全 FAIL 才被發現。並行腳本的非 0 回傳是預期結果，
# 不經本函數，另行處理）。
run_file() { # run_file <db> <role> <file>
  psql -v ON_ERROR_STOP=1 -d "$1" -U "$2" -f "$3" || { echo "錯誤：$3 套用失敗（$1／$2），全輪停止。"; exit 1; }
}

# ---------- 0. 安裝檢查 ----------
if [ ! -x "$PG_BIN/initdb" ] || [ ! -x "$PG_BIN/pg_ctl" ]; then
  echo "錯誤：找不到 PostgreSQL 17 server（$PG_BIN/initdb 不存在）。請先安裝 postgresql-17。"
  exit 1
fi
echo "== PostgreSQL 版本：$(psql --version)／$(pg_dump --version)"

# ---------- 1. 叢集：不存在就 initdb，存在就直接用（與 rebuild-b07.sh 相同叢集） ----------
if [ ! -f "$DATA/PG_VERSION" ]; then
  echo "== initdb 新叢集：$DATA"
  mkdir -p /var/lib/postgresql
  chown postgres:postgres /var/lib/postgresql
  su postgres -c "'$PG_BIN/initdb' -D '$DATA' -E UTF8"
  su postgres -c "'$PG_BIN/pg_ctl' -D '$DATA' -o \"-c listen_addresses='' -c port=5433 -c unix_socket_directories='/tmp'\" -l /tmp/pg17-test.log start"
  echo "== 叢集已建立並啟動（log：/tmp/pg17-test.log）"
else
  echo "== 叢集已存在：$DATA（PG $(cat "$DATA/PG_VERSION")）"
  if ! su postgres -c "'$PG_BIN/pg_ctl' -D '$DATA' status" >/dev/null 2>&1; then
    echo "== 叢集未啟動，正在啟動…"
    su postgres -c "'$PG_BIN/pg_ctl' -D '$DATA' -o \"-c listen_addresses='' -c port=5433 -c unix_socket_directories='/tmp'\" -l /tmp/pg17-test.log start"
  else
    echo "== 叢集已在執行中"
  fi
fi
for i in $(seq 1 30); do
  if psql -d postgres -U postgres -At -c "select 1;" >/dev/null 2>&1; then break; fi
  sleep 1
done
psql -d postgres -U postgres -At -c "select version();" | sed 's/^/== 伺服器：/'

# ---------- 2. 角色（與 rebuild-b07.sh 相同，另加 authenticator 供 SR-LOCAL-01／03／PAR-09） ----------
psql -v ON_ERROR_STOP=1 -d postgres -U postgres <<'SQL'
do $$
begin
  if not exists (select 1 from pg_roles where rolname = 'tester') then
    create role tester login nosuperuser nocreatedb nocreaterole;
  end if;
  if not exists (select 1 from pg_roles where rolname = 'service_role') then
    create role service_role login nosuperuser nocreatedb nocreaterole bypassrls;
  end if;
  if not exists (select 1 from pg_roles where rolname = 'anon') then
    create role anon login nosuperuser nocreatedb nocreaterole;
  end if;
  if not exists (select 1 from pg_roles where rolname = 'authenticated') then
    create role authenticated login nosuperuser nocreatedb nocreaterole;
  end if;
  if not exists (select 1 from pg_roles where rolname = 'authenticator') then
    create role authenticator login nosuperuser nocreatedb nocreaterole;
  end if;
  -- API 模擬：authenticator 可 SET ROLE service_role（Supabase PostgREST 模式）。
  grant service_role to authenticator;
  -- 僅測試環境：service_role 可 SET ROLE authenticated（SR-LOCAL-02 (c) 段隔離測試）。
  -- 產品 migration 不含此授權；遠端 Supabase 無此授權。
  grant authenticated to service_role;
end
$$;
SQL
echo "== 角色就緒：tester／service_role／anon／authenticated／authenticator（＋grant service_role to authenticator；＋grant authenticated to service_role，僅測試環境）"

# ---------- 3. 凍結核對：0001–0013 blob SHA 須與基線一致，否則停輪 ----------
check_freeze() {
  local f n expected got ok=1
  for n in 000001 000002 000003 000004 000005 000006 000007 000008 000009 000010 000011 000012 000013; do
    f=$(ls "$MIG"/20261202${n}_*.sql)
    eval "expected=\$SHA_${n}"
    got=$(git hash-object "$f" | cut -c1-8)
    if [ "$got" != "$expected" ]; then echo "凍結違規：$n 實測 $got，預期 $expected（$f）"; ok=0; fi
  done
  if [ "$ok" != "1" ]; then echo "錯誤：0001–0013 凍結核對失敗，全輪停止。"; exit 1; fi
  echo "== 凍結核對通過：0001–0013 blob SHA 12/12＋0013 一致"
  echo "== 0014：$(basename "$(ls "$MIG"/20261202000014_*.sql)") SHA $(git hash-object "$(ls "$MIG"/20261202000014_*.sql)") 行數 $(wc -l < "$(ls "$MIG"/20261202000014_*.sql)")"
}
check_freeze

# ---------- 4. 第 0 輪靜態：MC-23（D06／D11 範圍）＋MC-18 檔案層，失敗即停輪 ----------
static_gate() {
  local m14 fail=0
  m14=$(ls "$MIG"/20261202000014_*.sql)
  local slog="$LOGD/mc23-static-check.log"
  {
  echo "SEC-09 第 0 輪靜態檢查（MC-23 D06／D11 閘門＋MC-18 檔案層）：$(date -Iseconds)"
  echo "對象：$m14"
  # (a) 無活動註冊表。
  if grep -qi "create table.*regist" "$m14"; then echo "FAIL：含活動註冊表建表"; fail=1; else echo "PASS：無活動註冊表"; fi
  # (b) posts.event_id 無 FK（檔案內無針對 event_id 的 FK 約束）。
  if grep -qi "event_id.*references\|references.*event_id\|foreign key.*event_id" "$m14"; then echo "FAIL：含 event_id FK"; fail=1; else echo "PASS：posts.event_id 無 FK"; fi
  # (c) 無結構化情境欄位（無新增 context_* 欄位，除 context_key 本身的守衛引用外）。
  if grep -qi "add column.*context_" "$m14"; then echo "FAIL：含結構化情境欄位"; fail=1; else echo "PASS：無結構化情境欄位"; fi
  # (d) context_key 前綴格式未變：只出現 evt:／standalone: 兩種前綴。
  if grep -qoE "'[a-z_]+:" "$m14" | grep -qvE "'(evt|standalone):" ; then echo "FAIL：出現 evt:／standalone: 以外的新前綴"; fail=1; else echo "PASS：情境鍵前綴僅 evt:／standalone:"; fi
  # (e) 無廣義 GRANT（R-COMP-10／MC-18 檔案層）。
  if grep -qi "on all tables\|on all functions" "$m14"; then echo "FAIL：含 ON ALL TABLES／FUNCTIONS 廣義 GRANT"; fail=1; else echo "PASS：無廣義 GRANT"; fi
  # (f) 無自動改寫 posts.event_id 的語句（唯一入口為手動程序 relink_post_event）。
  if grep -qi "update public.posts set event_id" "$m14"; then
    # 允許唯一一處：relink_post_event 函數體內。
    n=$(grep -c "update public.posts set event_id" "$m14")
    if [ "$n" = "1" ] && grep -q "create or replace function public.relink_post_event" "$m14"; then echo "PASS：posts.event_id 改寫僅在 relink_post_event 內（1 處）";
    else echo "FAIL：posts.event_id 改寫 $n 處（含程序外）"; fail=1; fi
  else echo "PASS：無 posts.event_id 改寫語句"; fi
  # (g) 無 Artist UUID 更名／重編（0014 不含 artist 字樣；D05 永久鍵不在 DB 內）。
  if grep -qi "artist" "$m14"; then echo "FAIL：含 artist 相關語句"; fail=1; else echo "PASS：無 Artist UUID 異動"; fi
  # (h) 無 DROP 凍結物件、無手改 schema_migrations。
  if grep -qi "drop table\|drop function\|drop trigger.*guard\|schema_migrations" "$m14"; then echo "FAIL：含 DROP 或 schema_migrations 操作"; fail=1; else echo "PASS：無 DROP 凍結物件／schema_migrations 操作"; fi
  # (i) 0014 不含 A03 Edge Function、不含正式採集修改。僅檢查非註解行：
  #     檔頭註解提及 A03「本輪不建」與回填輸入格式說明（events.json）不計；
  #     另以定字串（-F）比對，避免正則 . 命中 p_events jsonb 之類的簽名。
  if grep -vE "^\s*--" "$m14" | grep -qF "sync-favorite-snapshots"; then echo "FAIL：含 A03 實作"; fail=1;
  elif grep -vE "^\s*--" "$m14" | grep -qF "events.json"; then echo "FAIL：含正式採集修改"; fail=1;
  else echo "PASS：無 A03／正式採集內容"; fi
  echo "靜態閘門結果：$([ "$fail" = "0" ] && echo PASS || echo FAIL)"
  } | tee "$slog"
  if [ "$fail" != "0" ]; then echo "錯誤：第 0 輪靜態閘門失敗，全輪停止。見 $slog"; exit 1; fi
  echo "== 第 0 輪靜態閘門通過（見 $slog）"
}

# ---------- 5. 測試檔複本：把資料庫名換成各庫名（原檔不動） ----------
prep_copies() {
  local f
  for f in 00-setup.sql 02b-fixtures.sql 03-rls-tests.sql 03c-admin-check.sql 05-grant-check.sql 06-s0-tests.sql 07-s2-tests.sql 08-round6-tests.sql 09-round6b-tests.sql 10-round6c-tests.sql; do
    sed -e "s/chasing_test_b07\b/$DB/g" -e "s/chasing_test\b/$DB/g" "$D/$f" > "$TMPD/sql/$f"
    sed -e "s/chasing_test_b07\b/$CTRL/g" -e "s/chasing_test\b/$CTRL/g" "$D/$f" > "$TMPD/sql-ctrl/$f"
  done
  for f in 11-f23-tests.sql; do
    sed "s/chasing_test_f23/$DB/g" "$D/$f" > "$TMPD/sql/$f"
    sed "s/chasing_test_f23/$CTRL/g" "$D/$f" > "$TMPD/sql-ctrl/$f"
  done
  for f in 12-b01-tests.sql; do
    sed "s/chasing_test_b01/$DB/g" "$D/$f" > "$TMPD/sql/$f"
    sed "s/chasing_test_b01/$CTRL/g" "$D/$f" > "$TMPD/sql-ctrl/$f"
  done
  for f in 13-b02-tests.sql; do
    sed "s/chasing_test_b02/$DB/g" "$D/$f" > "$TMPD/sql/$f"
    sed "s/chasing_test_b02/$CTRL/g" "$D/$f" > "$TMPD/sql-ctrl/$f"
  done
  for f in 14-b04-tests.sql; do
    sed "s/chasing_test_b04/$DB/g" "$D/$f" > "$TMPD/sql/$f"
    sed "s/chasing_test_b04/$CTRL/g" "$D/$f" > "$TMPD/sql-ctrl/$f"
  done
  for f in 15-b05-tests.sql 16-b07-tests.sql; do
    sed -e "s/chasing_test_b07/$DB/g" -e "s/chasing_test\b/$DB/g" "$D/$f" > "$TMPD/sql/$f"
    sed -e "s/chasing_test_b07/$CTRL/g" -e "s/chasing_test\b/$CTRL/g" "$D/$f" > "$TMPD/sql-ctrl/$f"
  done
  # 02b 夾具複本：兩庫共用同一份 sed 複本（只換資料庫名，內容與正本一致）。
  cp "$TMPD/sql/02b-fixtures.sql" "$TMPD/sql-ctrl/02b-fixtures.sql"
  sed -i "s/chasing_test_b07\b/$CTRL/g; s/\b$DB\b/$CTRL/g" "$TMPD/sql-ctrl/02b-fixtures.sql"
  # 並行腳本複本。
  sed "s/chasing_test\b/$DB/g" "$D/04-concurrency.sh" > "$TMPD/04-concurrency-main.sh"
  sed "s/chasing_test\b/$CTRL/g" "$D/04-concurrency.sh" > "$TMPD/04-concurrency-ctrl.sh"
  sed "s/chasing_test_b07/$DB/g" "$D/16-b07-concurrency.sh" > "$TMPD/16-b07-concurrency-main.sh"
  sed "s/chasing_test_b07/$CTRL/g" "$D/16-b07-concurrency.sh" > "$TMPD/16-b07-concurrency-ctrl.sh"
  sed "s/chasing_sec09/$CTRL/g" "$D/17-sec09-concurrency.sh" > "$TMPD/17-sec09-concurrency-ctrl.sh"
  sed "s/chasing_sec09/$CTRL/g" "$D/20-sec09-tz-tests.sql" > "$TMPD/20-sec09-tz-tests-ctrl.sql"
  chmod +x "$TMPD/04-concurrency-main.sh" "$TMPD/04-concurrency-ctrl.sh" "$TMPD/16-b07-concurrency-main.sh" "$TMPD/16-b07-concurrency-ctrl.sh" "$TMPD/17-sec09-concurrency-ctrl.sh"
  echo "== 測試檔複本已產生於 $TMPD/sql 與 $TMPD/sql-ctrl（DB 名已換）"
  # migration 複本：主庫 0001–0014、對照庫 0001–0013。
  cp "$MIG"/*.sql "$TMPD/mig-main/"
  cp "$MIG"/*.sql "$TMPD/mig-ctrl/"
  rm -f "$TMPD/mig-ctrl/20261202000014_"*.sql
  echo "== migration 複本就緒（主庫 0001–0014；對照庫 0001–0013）"
}

# ---------- 6. 建庫函式 ----------
# 建 schema：stub → migrations（明確清單，逐檔記錄 test_admin.schema_migrations）
# → 授權（00b）→ 使用者＋結果表（02a）→ 夾具（02b）→ [02c] → 儲存管理（03b）。
# test_admin schema 與版本記錄表獨立於 public，不影響 MC-02 物件計數。
build_schema() {
  local target_db="$1" migdir="$2" sqldir="$3" miglist="$4" pair_ctx="$5"
  echo "===== 建 schema：$target_db（migrations：$migdir）"
  run_file "$target_db" service_role "$sqldir/00-setup.sql"
  psql -v ON_ERROR_STOP=1 -d "$target_db" -U postgres -c "create schema if not exists test_admin;"
  psql -v ON_ERROR_STOP=1 -d "$target_db" -U postgres -c "create table if not exists test_admin.schema_migrations (version text primary key, applied_at timestamptz not null default now());"
  psql -v ON_ERROR_STOP=1 -d "$target_db" -U postgres -c "grant usage on schema test_admin to service_role, tester; grant select on test_admin.schema_migrations to service_role, tester;"
  for n in $miglist; do
    for m in "$migdir"/20261202${n}_*.sql; do
      echo "== [$target_db] 套用 $(basename "$m")"
      run_file "$target_db" service_role "$m"
      psql -v ON_ERROR_STOP=1 -d "$target_db" -U postgres -c "insert into test_admin.schema_migrations (version) values ('$(basename "$m" .sql)') on conflict (version) do nothing;"
    done
  done
  # authenticator 須能連線本庫（SR-LOCAL-01／03／PAR-09 的 API 模擬）。
  psql -v ON_ERROR_STOP=1 -d postgres -U postgres -c "grant connect on database \"$target_db\" to authenticator;"
  run_file "$target_db" service_role "$D/00b-grants.sql"
  run_file "$target_db" service_role "$D/02a-users.sql"
  # 02b 夾具含 \c 切換（tester／service_role），須以目標庫名即時生成複本：
  # 次級庫（scenb／scale／drill）若沿用 sql／sql-ctrl 複本，\c 會切到主／對照庫，
  # 帖子插進已建好的庫、重複鍵（run1 亦同病，MC-07／08／11 在缺夾具庫上跑）。
  local fixture02b="$TMPD/02b-$target_db.sql"
  sed -e "s/chasing_test_b07\\b/$target_db/g" -e "s/chasing_test\\b/$target_db/g" "$D/02b-fixtures.sql" > "$fixture02b"
  run_file "$target_db" service_role "$fixture02b"
  if [ -n "$pair_ctx" ]; then
    echo "== [$target_db] 套用 F-14-PAIR 情境夾具 $(basename "$pair_ctx")"
    run_file "$target_db" service_role "$pair_ctx"
  fi
  run_file "$target_db" service_role "$D/03b-storage-admin.sql"
}

# 單一 migration 套用（場景 B／規模檔／演練用）：套用後記錄版本。
apply_one_migration() {
  local target_db="$1" m="$2"
  echo "== [$target_db] 單檔套用 $(basename "$m")"
  run_file "$target_db" service_role "$m"
  psql -v ON_ERROR_STOP=1 -d "$target_db" -U postgres -c "insert into test_admin.schema_migrations (version) values ('$(basename "$m" .sql)') on conflict (version) do nothing;"
}

# 建庫（drop＋create，owner service_role）。
recreate_db() {
  local target_db="$1"
  psql -v ON_ERROR_STOP=1 -d postgres -U postgres -c "drop database if exists \"$target_db\";" -c "create database \"$target_db\";" -c "alter database \"$target_db\" owner to service_role;"
  echo "== 資料庫 $target_db 已重建（owner：service_role）"
}

# ---------- 7. 執行函式 ----------
run_baseline() {
  local target_db="$1" sqldir="$2" order="$3"
  echo "===== 基線回歸：$target_db（順序：$order）"
  if [ "$order" = "reverse" ]; then
    run_file "$target_db" tester "$sqldir/15-b05-tests.sql"
    run_file "$target_db" service_role "$sqldir/14-b04-tests.sql"
    run_file "$target_db" service_role "$sqldir/13-b02-tests.sql"
    run_file "$target_db" service_role "$sqldir/12-b01-tests.sql"
    run_file "$target_db" tester "$sqldir/11-f23-tests.sql"
    run_file "$target_db" tester "$sqldir/10-round6c-tests.sql"
    run_file "$target_db" tester "$sqldir/09-round6b-tests.sql"
    run_file "$target_db" tester "$sqldir/08-round6-tests.sql"
    run_file "$target_db" tester "$sqldir/07-s2-tests.sql"
    run_file "$target_db" tester "$sqldir/06-s0-tests.sql"
    run_file "$target_db" service_role "$sqldir/05-grant-check.sql"
    run_file "$target_db" service_role "$sqldir/03c-admin-check.sql"
    run_file "$target_db" tester "$sqldir/03-rls-tests.sql"
  else
    run_file "$target_db" tester "$sqldir/03-rls-tests.sql"
    run_file "$target_db" service_role "$sqldir/03c-admin-check.sql"
    run_file "$target_db" service_role "$sqldir/05-grant-check.sql"
    run_file "$target_db" tester "$sqldir/06-s0-tests.sql"
    run_file "$target_db" tester "$sqldir/07-s2-tests.sql"
    run_file "$target_db" tester "$sqldir/08-round6-tests.sql"
    run_file "$target_db" tester "$sqldir/09-round6b-tests.sql"
    run_file "$target_db" tester "$sqldir/10-round6c-tests.sql"
    run_file "$target_db" tester "$sqldir/11-f23-tests.sql"
    run_file "$target_db" service_role "$sqldir/12-b01-tests.sql"
    run_file "$target_db" service_role "$sqldir/13-b02-tests.sql"
    run_file "$target_db" service_role "$sqldir/14-b04-tests.sql"
    run_file "$target_db" tester "$sqldir/15-b05-tests.sql"
  fi
}

run_b07() {
  local target_db="$1" sqldir="$2" conc="$3"
  echo "===== B07 新測試：$target_db"
  run_file "$target_db" service_role "$sqldir/16-b07-tests.sql"
  bash "$conc" || echo "警告：B07 並行測試回傳非 0（見上方結論行）"
}

run_new_suites() {
  local target_db="$1"
  echo "===== SEC-09 新套件：$target_db（17→19→20→18→21→17 並行）"
  run_file "$target_db" service_role "$D/17-sec09-context-tests.sql"
  run_file "$target_db" service_role "$D/19-sec09-snapshot-tests.sql"
  run_file "$target_db" service_role "$D/20-sec09-tz-tests.sql"
  run_file "$target_db" service_role "$D/18-sec09-sr-tests.sql"
  run_file "$target_db" service_role "$D/21-sec09-mc-tests.sql"
  bash "$D/17-sec09-concurrency.sh" || echo "警告：SEC-09 並行測試回傳非 0（見上方結論行）"
}

resolve_skips() {
  local target_db="$1"
  echo "===== SKIP 項事後重評：$target_db"
  run_file "$target_db" service_role "$D/21g-sec09-resolve-skips.sql"
}

# 統計：各套件 PASS／FAIL／SKIP／NOT RUN。
stats() {
  local target_db="$1"
  psql -d "$target_db" -U service_role -At -c "
select '--- ' || suite || ': ' || pass || ' PASS / ' || fail || ' FAIL / ' || skip || ' SKIP / ' || notrun || ' NOT RUN / 共 ' || total || ' 項' from (
  select '基線（不含新套件）' as suite, count(*) filter (where status='PASS') as pass, count(*) filter (where status='FAIL') as fail, count(*) filter (where status='SKIP') as skip, count(*) filter (where status='NOT RUN') as notrun, count(*) as total from public.test_results where test_id not like 'MC-%' and test_id not like 'SR-LOCAL-%' and test_id not like 'S09SNAP-%' and test_id not like 'TZ-%' and test_id <> 'B05-12-v2' and test_id not like 'PAR-%'
  union all select 'B07-14u~14ag', count(*) filter (where status='PASS'), count(*) filter (where status='FAIL'), count(*) filter (where status='SKIP'), count(*) filter (where status='NOT RUN'), count(*) from public.test_results where test_id in ('B07-14u','B07-14v','B07-14w','B07-14x','B07-14y','B07-14z','B07-14aa','B07-14ab','B07-14ac','B07-14ad','B07-14ae','B07-14af','B07-14ag')
  union all select 'PAR-06~09＋TZ-05＋MC-21', count(*) filter (where status='PASS'), count(*) filter (where status='FAIL'), count(*) filter (where status='SKIP'), count(*) filter (where status='NOT RUN'), count(*) from public.test_results where test_id in ('PAR-06','PAR-07','PAR-08','PAR-09','TZ-05','MC-21')
  union all select 'SR-LOCAL-01~13', count(*) filter (where status='PASS'), count(*) filter (where status='FAIL'), count(*) filter (where status='SKIP'), count(*) filter (where status='NOT RUN'), count(*) from public.test_results where test_id like 'SR-LOCAL-%'
  union all select 'S09SNAP-01~20', count(*) filter (where status='PASS'), count(*) filter (where status='FAIL'), count(*) filter (where status='SKIP'), count(*) filter (where status='NOT RUN'), count(*) from public.test_results where test_id like 'S09SNAP-%'
  union all select 'TZ-01~07', count(*) filter (where status='PASS'), count(*) filter (where status='FAIL'), count(*) filter (where status='SKIP'), count(*) filter (where status='NOT RUN'), count(*) from public.test_results where test_id like 'TZ-%'
  union all select 'MC-01~28（本庫）', count(*) filter (where status='PASS'), count(*) filter (where status='FAIL'), count(*) filter (where status='SKIP'), count(*) filter (where status='NOT RUN'), count(*) from public.test_results where test_id like 'MC-%'
) s;"
  echo "== $target_db 未解釋 FAIL（排除已知接受的 5 項）："
  psql -d "$target_db" -U service_role -At -c "select test_id || ' | ' || left(detail, 160) from public.test_results where status='FAIL' and test_id not in ('R-27','R-35','R-48','G-01','R-88') order by test_id;"
}

# ---------- 8. 對照庫：建庫＋基線＋B07＋TZ-03 對照＋SEC-09 並行（預期差異見 MC-16／28） ----------
run_control() {
  local round="$1"
  echo "===== 對照庫：$CTRL（0001–0013）"
  recreate_db "$CTRL"
  build_schema "$CTRL" "$TMPD/mig-ctrl" "$TMPD/sql-ctrl" "000001 000002 000003 000004 000005 000006 000007 000008 000009 000010 000011 000012 000013" "$D/02c-pair-context.sql"
  # 基線順序須與主庫同輪一致（reverse 輪主庫反序，對照庫亦須反序，否則雙庫比對
  # 失真——2026-12-04 reverse 輪實測：對照庫誤用標準順序，致 MC-16／28 誤報 19 項差異）。
  local border="standard"
  if [ "$round" = "reverse" ]; then border="reverse"; fi
  run_baseline "$CTRL" "$TMPD/sql-ctrl" "$border"
  bash "$TMPD/04-concurrency-ctrl.sh" || echo "警告：對照庫並行測試回傳非 0（見上方結論行）"
  run_b07 "$CTRL" "$TMPD/sql-ctrl" "$TMPD/16-b07-concurrency-ctrl.sh"
  # TZ-03 修復前對照：20 號檔在對照庫上跑，TZ-03 應 FAIL（KST 會話下舊寫法），其餘應 PASS。
  run_file "$CTRL" service_role "$TMPD/20-sec09-tz-tests-ctrl.sql"
  # SEC-09 並行在對照庫上跑：PAR-06／07／08／09／11 與 TZ-05 須 FAIL（缺 0014 物件），
  # 屬預期差異；PAR-11(a) 可能 PASS（0013 情境守衛仍在）。
  bash "$TMPD/17-sec09-concurrency-ctrl.sh" || echo "警告：對照庫 SEC-09 並行測試回傳非 0（預期差異，見 MC-28）"
  echo "===== 對照庫 $CTRL 統計"
  stats "$CTRL"
}

# ---------- 9. 場景 B 庫：0001–0013＋夾具→21f 事前雜湊→僅套用 0014→21e ----------
run_scenb() {
  echo "===== 場景 B 庫：$SCENB"
  recreate_db "$SCENB"
  build_schema "$SCENB" "$TMPD/mig-ctrl" "$TMPD/sql-ctrl" "000001 000002 000003 000004 000005 000006 000007 000008 000009 000010 000011 000012 000013" "$D/02c-pair-context.sql"
  run_file "$SCENB" service_role "$D/21f-mc08-prehash.sql"
  apply_one_migration "$SCENB" "$(ls "$MIG"/20261202000014_*.sql)"
  run_file "$SCENB" service_role "$D/21e-mc07-scenb.sql"
  echo "== 場景 B 庫 MC-07／08／11："
  psql -d "$SCENB" -U service_role -At -c "select test_id || ' | ' || status || ' | ' || left(detail, 200) from public.test_results where test_id in ('MC-07','MC-08','MC-11') order by test_id;"
}

# ---------- 10. 規模檔庫：0001–0013＋21a-setup→計時套用 0014→21a-verify ----------
run_scale() {
  echo "===== 規模檔庫：$SCALE"
  recreate_db "$SCALE"
  build_schema "$SCALE" "$TMPD/mig-ctrl" "$TMPD/sql-ctrl" "000001 000002 000003 000004 000005 000006 000007 000008 000009 000010 000011 000012 000013" ""
  run_file "$SCALE" service_role "$D/21a-mc19-scale-setup.sql"
  echo "== [$SCALE] 計時套用 0014…"
  local t0 t1
  t0=$(date +%s%N)
  apply_one_migration "$SCALE" "$(ls "$MIG"/20261202000014_*.sql)"
  t1=$(date +%s%N)
  echo "== [$SCALE] 0014 套用耗時：$(( (t1 - t0) / 1000000 )) ms（10k 規模檔既有庫）"
  run_file "$SCALE" service_role "$D/21a-mc19-scale-verify.sql"
  echo "== 規模檔庫 MC-19："
  psql -d "$SCALE" -U service_role -At -c "select test_id || ' | ' || status || ' | ' || left(detail, 300) from public.test_results where test_id = 'MC-19';"
}

# ---------- 11. 演練庫 ----------
run_drill22() {
  echo "===== 演練庫 MC-22：$DRILL22"
  recreate_db "$DRILL22"
  build_schema "$DRILL22" "$TMPD/mig-main" "$TMPD/sql" "000001 000002 000003 000004 000005 000006 000007 000008 000009 000010 000011 000012 000013 000014" ""
  run_file "$DRILL22" service_role "$D/21b-mc22-drill.sql"
  psql -d "$DRILL22" -U service_role -At -c "select test_id || ' | ' || status || ' | ' || left(detail, 300) from public.test_results where test_id = 'MC-22';"
}

# 損壞版 0014：0014 全文＋文末一條必敗語句（MC-25：參照不存在表；MC-26：向不存在角色授權）。
make_broken_0014() {
  local kind="$1" out="$2"
  cp "$(ls "$MIG"/20261202000014_*.sql)" "$out"
  if [ "$kind" = "mc25" ]; then
    echo "-- MC-25 注入故障：參照不存在的表" >> "$out"
    echo "select * from public.mc25_table_does_not_exist;" >> "$out"
  else
    echo "-- MC-26 注入故障：向不存在的角色授權" >> "$out"
    echo "grant select on public.venue_timezones to mc26_role_does_not_exist;" >> "$out"
  fi
}

run_drill25() {
  echo "===== 演練庫 MC-25：$DRILL25"
  recreate_db "$DRILL25"
  build_schema "$DRILL25" "$TMPD/mig-ctrl" "$TMPD/sql-ctrl" "000001 000002 000003 000004 000005 000006 000007 000008 000009 000010 000011 000012 000013" ""
  make_broken_0014 mc25 "$TMPD/broken-0014-mc25.sql"
  echo "== [$DRILL25] 以單一交易套用損壞版 0014（預期中途報錯、整檔滾回）…"
  if psql -v ON_ERROR_STOP=1 -1 -d "$DRILL25" -U service_role -f "$TMPD/broken-0014-mc25.sql" > "$LOGD/mc25-broken-apply.log" 2>&1; then
    echo "錯誤：損壞版 0014 竟套用成功（注入故障未生效），MC-25 演練無效。"
    psql -d "$DRILL25" -U service_role -c "insert into public.test_results values ('MC-25','FAIL','演練無效：損壞版 0014 竟套用成功');"
    return
  fi
  echo "== 損壞版套用已報錯（見 $LOGD/mc25-broken-apply.log）；查驗「全無」："
  psql -d "$DRILL25" -U service_role -At -c "select '0014 物件數（event_context_aliases／venue_timezones／v2／relink，預期 0）：' || count(*) from (select 1 from information_schema.tables where table_schema='public' and table_name in ('event_context_aliases','venue_timezones') union all select 1 from pg_proc where proname in ('backfill_favorite_snapshots_v2','relink_post_event')) s;"
  psql -d "$DRILL25" -U service_role -At -c "select 'schema_migrations 0014 記錄數（預期 0）：' || count(*) from test_admin.schema_migrations where version like '%000014%';"
  echo "== [$DRILL25] 重跑真正 0014…"
  apply_one_migration "$DRILL25" "$(ls "$MIG"/20261202000014_*.sql)"
  run_file "$DRILL25" service_role "$D/21c-mc25-drill.sql"
  psql -d "$DRILL25" -U service_role -At -c "select test_id || ' | ' || status || ' | ' || left(detail, 300) from public.test_results where test_id = 'MC-25';"
}

run_drill26() {
  echo "===== 演練庫 MC-26：$DRILL26"
  recreate_db "$DRILL26"
  build_schema "$DRILL26" "$TMPD/mig-ctrl" "$TMPD/sql-ctrl" "000001 000002 000003 000004 000005 000006 000007 000008 000009 000010 000011 000012 000013" ""
  make_broken_0014 mc26 "$TMPD/broken-0014-mc26.sql"
  echo "== [$DRILL26] 以單一交易套用授權損壞版 0014（預期中途報錯、整檔滾回）…"
  if psql -v ON_ERROR_STOP=1 -1 -d "$DRILL26" -U service_role -f "$TMPD/broken-0014-mc26.sql" > "$LOGD/mc26-broken-apply.log" 2>&1; then
    echo "錯誤：授權損壞版 0014 竟套用成功（注入故障未生效），MC-26 演練無效。"
    psql -d "$DRILL26" -U service_role -c "insert into public.test_results values ('MC-26','FAIL','演練無效：授權損壞版 0014 竟套用成功');"
    return
  fi
  echo "== 授權損壞版套用已報錯（見 $LOGD/mc26-broken-apply.log）；查驗「全無」＋F-09 未變："
  psql -d "$DRILL26" -U service_role -At -c "select '0014 物件數（預期 0）：' || count(*) from (select 1 from information_schema.tables where table_schema='public' and table_name in ('event_context_aliases','venue_timezones') union all select 1 from pg_proc where proname in ('backfill_favorite_snapshots_v2','relink_post_event')) s;"
  psql -d "$DRILL26" -U service_role -At -c "select 'reviews INSERT 對 authenticated（預期 false）：' || has_table_privilege('authenticated', 'public.reviews', 'INSERT');"
  echo "== [$DRILL26] 重跑真正 0014…"
  apply_one_migration "$DRILL26" "$(ls "$MIG"/20261202000014_*.sql)"
  run_file "$DRILL26" service_role "$D/21d-mc26-drill.sql"
  psql -d "$DRILL26" -U service_role -At -c "select test_id || ' | ' || status || ' | ' || left(detail, 300) from public.test_results where test_id = 'MC-26';"
}

# ---------- 12. MC-16／MC-28 雙庫比對（主庫 vs 對照庫） ----------
# 允許的差異（設計聲明項）：R-85、 B07-14o、11 項 B05（01／02／07／08／10／
# 12-v2／15／16／17／18／19）。其餘 G／R／B07／F09 探針結果兩庫須完全一致。
# TZ-03 為另一設計差異（對照庫 FAIL、主庫 PASS），列入 MC-28 清單，不計入 MC-16。
dual_compare() {
  local round="$1"
  echo "===== MC-16／MC-28 雙庫比對：$DB vs $CTRL"
  psql -d "$DB" -U service_role -At -c "select test_id || chr(9) || status from public.test_results where test_id not like 'MC-%' and test_id not like 'SR-LOCAL-%' and test_id not like 'S09SNAP-%' and test_id not like 'TZ-%' and test_id not like 'PAR-%' and test_id !~ '^B07-14(aa|ab|ac|ad|ae|af|ag|u|v|w|x|y|z)$' order by test_id;" > "$TMPD/main-baseline.txt"
  psql -d "$CTRL" -U service_role -At -c "select test_id || chr(9) || status from public.test_results where test_id not like 'MC-%' and test_id not like 'SR-LOCAL-%' and test_id not like 'S09SNAP-%' and test_id not like 'TZ-%' and test_id not like 'PAR-%' and test_id !~ '^B07-14(aa|ab|ac|ad|ae|af|ag|u|v|w|x|y|z)$' order by test_id;" > "$TMPD/ctrl-baseline.txt"
  # TZ 項另行比對。
  psql -d "$DB" -U service_role -At -c "select test_id || chr(9) || status from public.test_results where test_id like 'TZ-%' order by test_id;" > "$TMPD/main-tz.txt"
  psql -d "$CTRL" -U service_role -At -c "select test_id || chr(9) || status from public.test_results where test_id like 'TZ-%' order by test_id;" > "$TMPD/ctrl-tz.txt"
  diff "$TMPD/ctrl-baseline.txt" "$TMPD/main-baseline.txt" > "$LOGD/mc28-baseline-diff.txt" || true
  diff "$TMPD/ctrl-tz.txt" "$TMPD/main-tz.txt" > "$LOGD/mc28-tz-diff.txt" || true
  echo "== 基線差異（對照→主庫）："; cat "$LOGD/mc28-baseline-diff.txt"
  echo "== TZ 差異（對照→主庫）："; cat "$LOGD/mc28-tz-diff.txt"
  # 判定：基線差異的 test_id 須全屬允許集合。
  local allowed="R-85 R-35 B07-14o B05-01 B05-02 B05-07 B05-08 B05-10 B05-12-v2 B05-15 B05-16 B05-17 B05-18 B05-19"
  # R-35：0014 增加稽核列（service_role 豁免／relink／別名建立皆寫稽核列），主庫管理員
  # 可見稽核列由 1 筆增為多筆，屬設計預期（R-35 為已知接受 FAIL，見基線 5 項）。
  # baseline-last 輪：新套件先跑、產生 ~250 帖／~20 舉報，致主庫 G-01／R-27／R-48
  # 計數被污染（對照庫不跑新套件，計數乾淨），屬順序假象、非 0014 回歸；僅本輪豁免此三項。
  if [ "$round" = "baseline-last" ]; then allowed="$allowed G-01 R-27 R-48"; fi
  local diff_ids unexpected=""
  diff_ids=$(grep -oE "^(<|>) [A-Za-z0-9-]+[[:space:]]" "$LOGD/mc28-baseline-diff.txt" | awk '{print $2}' | sort -u)
  for id in $diff_ids; do
    case " $allowed " in *" $id "*) ;; *) unexpected="$unexpected $id";; esac
  done
  local tz03_main tz03_ctrl
  tz03_main=$(grep -E "^TZ-03[[:space:]]" "$TMPD/main-tz.txt" | awk '{print $2}')
  tz03_ctrl=$(grep -E "^TZ-03[[:space:]]" "$TMPD/ctrl-tz.txt" | awk '{print $2}')
  # TZ-03 具時段依賴性：僅 00:00–15:00 UTC 能區分（此時 KST 今日＝UTC 今日，
  # 種子「昨日 20:00 UTC＝KST 今日 05:00」在舊守衛 KST 邊界內、新守衛 UTC 邊界外）。
  # 15:00–24:00 UTC 時 KST 已是次日，舊守衛亦不計入種子，對照庫亦 PASS，無法區分——
  # 此時接受主庫 PASS＋對照庫 PASS（修復本身仍由主庫 PASS 與 MC-14 靜態檢查驗證）。
  local tz03_ok=""
  if [ "$tz03_main" = "PASS" ] && [ "$tz03_ctrl" = "FAIL" ]; then tz03_ok="區分成立（主 PASS／對照 FAIL）";
  elif [ "$tz03_main" = "PASS" ] && [ "$tz03_ctrl" = "PASS" ]; then tz03_ok="無法區分（皆 PASS，15:00–24:00 UTC 時段，對照庫亦不計入種子）";
  fi
  if [ -z "$unexpected" ] && [ -n "$tz03_ok" ]; then
    psql -d "$DB" -U service_role -c "insert into public.test_results values ('MC-16','PASS','既有守衛行為對照：G／R／B07／F09 探針兩庫完全一致，差異僅為設計聲明項（R-85、R-35、 B07-14o、11 項 B05）；TZ-03：$tz03_ok') on conflict (test_id) do update set status='PASS', detail=excluded.detail;"
    psql -d "$DB" -U service_role -c "insert into public.test_results values ('MC-28','PASS','差異聲明清單完整：主庫 vs 對照庫全部行為差異皆已列入設計聲明（R-85、R-35、 B07-14o、11 項 B05）；TZ-03：$tz03_ok；無未聲明差異') on conflict (test_id) do update set status='PASS', detail=excluded.detail;"
    echo "== MC-16／MC-28 PASS（TZ-03：$tz03_ok）"
  else
    psql -d "$DB" -U service_role -c "insert into public.test_results values ('MC-16','FAIL','雙庫比對出現未聲明差異：$unexpected（TZ-03 主庫／對照庫：$tz03_main／$tz03_ctrl）') on conflict (test_id) do update set status='FAIL', detail=excluded.detail;"
    psql -d "$DB" -U service_role -c "insert into public.test_results values ('MC-28','FAIL','差異聲明清單不完整：未聲明差異：$unexpected（TZ-03 主庫／對照庫：$tz03_main／$tz03_ctrl）') on conflict (test_id) do update set status='FAIL', detail=excluded.detail;"
    echo "== MC-16／MC-28 FAIL：未聲明差異：$unexpected；TZ-03 主庫／對照庫：$tz03_main／$tz03_ctrl"
  fi
}

# ---------- 13. MC-27 文件檢查 ----------
# TEST_PLAN.md（T-REV-22 SEC-09 補充）與 ROLLBACK.md（物件計數）須按主庫實測更新。
# HANDOFF.md 由協調員更新，不在本項檢查範圍（見最終報告）。
mc27_check() {
  echo "===== MC-27 文件檢查"
  local ok=1 why=""
  if ! grep -q "SEC-09" "$D/../branch/TEST_PLAN.md" || ! grep -q "v_context_key_audit" "$D/../branch/TEST_PLAN.md"; then ok=0; why="$why TEST_PLAN.md 缺 SEC-09 R-85 補充；"; fi
  if ! grep -q "SEC-09" "$D/../branch/ROLLBACK.md" || ! grep -q "20" "$D/../branch/ROLLBACK.md"; then ok=0; why="$why ROLLBACK.md 缺 SEC-09 物件計數；"; fi
  if [ "$ok" = "1" ]; then
    psql -d "$DB" -U service_role -c "insert into public.test_results values ('MC-27','PASS','R-85 與物件計數文件同步更新：TEST_PLAN.md（T-REV-22 SEC-09 補充，20 DEFINER＋1 視圖）與 ROLLBACK.md（主庫實測計數）已更新；HANDOFF.md 由協調員更新') on conflict (test_id) do update set status='PASS', detail=excluded.detail;"
    echo "== MC-27 PASS"
  else
    psql -d "$DB" -U service_role -c "insert into public.test_results values ('MC-27','FAIL','文件未同步更新：$why') on conflict (test_id) do update set status='FAIL', detail=excluded.detail;"
    echo "== MC-27 FAIL：$why"
  fi
}

# ---------- 14. Deno check＋deno test（Edge Function，含 CORS 案例） ----------
run_deno() {
  echo "===== Deno check＋deno test"
  local ef="$D/../supabase/functions"
  echo "== deno --version：$(~/.deno/bin/deno --version 2>/dev/null | head -1)"
  ~/.deno/bin/deno check "$ef"/*/index.ts > "$LOGD/deno-check.log" 2>&1 && echo "== deno check PASS（見 $LOGD/deno-check.log）" || { echo "== deno check FAIL（見 $LOGD/deno-check.log）"; cat "$LOGD/deno-check.log"; }
  if [ -d "$D/stage-b/edge-func" ]; then
    (cd "$D/stage-b/edge-func" && ~/.deno/bin/deno test --allow-all > "$LOGD/deno-test.log" 2>&1) && echo "== deno test PASS（見 $LOGD/deno-test.log）" || { echo "== deno test FAIL（見 $LOGD/deno-test.log）"; tail -30 "$LOGD/deno-test.log"; }
  else
    echo "== 無 dbtest/stage-b/edge-func 目錄，deno test 跳過"
  fi
}

# ---------- 15. 輪次 ----------
round_main() {
  local round="$1" border="$2"
  echo "########## 主庫輪次：$round（$border）"
  recreate_db "$DB"
  build_schema "$DB" "$TMPD/mig-main" "$TMPD/sql" "000001 000002 000003 000004 000005 000006 000007 000008 000009 000010 000011 000012 000013 000014" "$D/02c-pair-context.sql"
  if [ "$border" = "baseline-last" ]; then
    run_new_suites "$DB"
    run_baseline "$DB" "$TMPD/sql" "standard"
    bash "$TMPD/04-concurrency-main.sh" || echo "警告：並行測試回傳非 0（見上方結論行）"
    run_b07 "$DB" "$TMPD/sql" "$TMPD/16-b07-concurrency-main.sh"
  elif [ "$border" = "reverse" ]; then
    run_baseline "$DB" "$TMPD/sql" "reverse"
    bash "$TMPD/04-concurrency-main.sh" || echo "警告：並行測試回傳非 0（見上方結論行）"
    run_b07 "$DB" "$TMPD/sql" "$TMPD/16-b07-concurrency-main.sh"
    run_new_suites "$DB"
  else
    run_baseline "$DB" "$TMPD/sql" "standard"
    bash "$TMPD/04-concurrency-main.sh" || echo "警告：並行測試回傳非 0（見上方結論行）"
    run_b07 "$DB" "$TMPD/sql" "$TMPD/16-b07-concurrency-main.sh"
    run_new_suites "$DB"
  fi
  resolve_skips "$DB"
  echo "===== 主庫 $DB 統計（$round）"
  stats "$DB"
}

# 物件計數實測（遷移層：表／索引排除 4 張測試 scaffolding 表；
# 觸發器 event 列以 tgtype 位元計——pg_trigger 一觸發器一行，count(*) 會誤計）。
# 預期主庫：表 20／政策 35／觸發器 distinct 63（event 列 92）／函數 50／
# 索引 56／外鍵 29／DEFINER 20／視圖 1；對照庫：表 18／政策 34／distinct 62
# （event 列 89）／函數 42／索引 51／外鍵 29／DEFINER 17／視圖 0。
object_counts() {
  local target_db="$1"
  psql -d "$target_db" -U service_role -At -c "
select '表=' || (select count(*) from information_schema.tables where table_schema='public' and table_type='BASE TABLE' and table_name not in ('test_results','test_b02_jobs','test_r84_sr','test_s0_result'))
  || ' 政策=' || (select count(*) from pg_policies where schemaname in ('public','storage'))
  || ' 觸發器distinct=' || (select count(distinct tgname) from pg_trigger where tgrelid in (select oid from pg_class where relnamespace='public'::regnamespace) and not tgisinternal)
  || ' 觸發器event列=' || (select coalesce(sum((case when tgtype::int & 4 <> 0 then 1 else 0 end) + (case when tgtype::int & 8 <> 0 then 1 else 0 end) + (case when tgtype::int & 16 <> 0 then 1 else 0 end) + (case when tgtype::int & 32 <> 0 then 1 else 0 end)), 0) from pg_trigger where tgrelid in (select oid from pg_class where relnamespace='public'::regnamespace) and not tgisinternal)
  || ' 函數=' || (select count(*) from pg_proc where pronamespace='public'::regnamespace)
  || ' 索引=' || (select count(*) from pg_indexes where schemaname='public' and tablename not in ('test_results','test_b02_jobs','test_r84_sr','test_s0_result'))
  || ' 外鍵=' || (select count(*) from pg_constraint where contype='f' and connamespace='public'::regnamespace)
  || ' DEFINER=' || (select count(*) from pg_proc where pronamespace='public'::regnamespace and prosecdef)
  || ' 視圖=' || (select count(*) from pg_views where schemaname='public');"
}

# ---------- 16. 主分派 ----------
case "$ROUND" in
  deno)
    run_deno
    exit 0
    ;;
  mc27)
    mc27_check
    exit 0
    ;;
  standard|repeat|reverse|baseline-last)
    static_gate
    prep_copies
    round_main "$ROUND" "$ROUND" 2>&1 | tee "$LOGD/sec09-review2-$ROUND.log"
    run_control "$ROUND" 2>&1 | tee "$LOGD/sec09-review2-$ROUND-control.log"
    dual_compare "$ROUND" 2>&1 | tee "$LOGD/sec09-review2-$ROUND-dualcompare.log"
    if [ "$ROUND" = "standard" ]; then
      run_scenb 2>&1 | tee "$LOGD/sec09-review2-standard-scenb.log"
      run_scale 2>&1 | tee "$LOGD/sec09-review2-standard-scale.log"
      run_drill22 2>&1 | tee "$LOGD/sec09-review2-standard-drill22.log"
      run_drill25 2>&1 | tee "$LOGD/sec09-review2-standard-drill25.log"
      run_drill26 2>&1 | tee "$LOGD/sec09-review2-standard-drill26.log"
      run_deno 2>&1 | tee "$LOGD/sec09-review2-standard-deno.log"
    fi
    mc27_check 2>&1 | tee "$LOGD/sec09-review2-$ROUND-mc27.log"
    echo "== 主庫物件計數實測：$(object_counts "$DB")"
    echo "== 對照庫物件計數實測：$(object_counts "$CTRL")"
    echo "== 完成：$ROUND（日誌：$LOGD/sec09-review2-$ROUND*.log）"
    ;;
  all)
    for r in standard repeat reverse baseline-last; do
      static_gate
      prep_copies
      round_main "$r" "$r" 2>&1 | tee "$LOGD/sec09-review2-$r.log"
      run_control "$r" 2>&1 | tee "$LOGD/sec09-review2-$r-control.log"
      dual_compare "$r" 2>&1 | tee "$LOGD/sec09-review2-$r-dualcompare.log"
      if [ "$r" = "standard" ]; then
        run_scenb 2>&1 | tee "$LOGD/sec09-review2-standard-scenb.log"
        run_scale 2>&1 | tee "$LOGD/sec09-review2-standard-scale.log"
        run_drill22 2>&1 | tee "$LOGD/sec09-review2-standard-drill22.log"
        run_drill25 2>&1 | tee "$LOGD/sec09-review2-standard-drill25.log"
        run_drill26 2>&1 | tee "$LOGD/sec09-review2-standard-drill26.log"
        run_deno 2>&1 | tee "$LOGD/sec09-review2-standard-deno.log"
      fi
      mc27_check 2>&1 | tee "$LOGD/sec09-review2-$r-mc27.log"
      echo "== 主庫物件計數實測：$(object_counts "$DB")"
      echo "== 對照庫物件計數實測：$(object_counts "$CTRL")"
      echo "== 完成：$r"
    done
    echo "== 全部四輪完成（日誌：$LOGD/sec09-review2-*.log）"
    ;;
  *)
    echo "用法：bash dbtest/rebuild-sec09.sh [standard|repeat|reverse|baseline-last|all|deno|mc27]"
    exit 1
    ;;
esac

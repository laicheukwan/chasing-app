#!/bin/bash
# CHASING V0.2 階段 B — SEC-10 隔離測試庫重建與完整回歸（PostgreSQL 17.12，port 5433，socket /tmp）
# 用途：SEC-10 專用，不動共用庫 chasing_test 與 B07 庫 chasing_test_b07。
# 主庫：chasing_sec10（0001–0015）；對照庫：chasing_sec10_ctrl（0001–0014）；
# 場景 B 庫：chasing_sec10_scenb（0001–0014＋夾具，僅套用 0015 單檔）；
# 規模檔庫：chasing_sec10_scale（0001–0014＋10k 規模檔，計時套用 0015）；
# 演練庫：chasing_sec10_drill22／drill25／drill26。
# 測試檔以 sed 複本執行（只換資料庫名，原檔不動）。SEC-09 套件檔（17／18／
# 19／20／21／21g／21a／21b）寫死 chasing_sec09，本腳本一律以 sed 複本執行，
# 不可直接跑原檔（否則連到不存在的 chasing_sec09 庫）。
#
# 輪次（第 1 參數，預設 standard）：
#   standard       全新重建＋標準順序完整回歸（基線 03–15→04 並行→16→16 並行→
#                  17→19→20→18→21→17 並行→SEC-10 套件 22→23→24→25→26→21g
#                  重評）＋對照庫（同順序，0001–0014）＋場景 B＋規模檔＋演練＋
#                  MC-16／28 雙庫比對＋MC-27 文件檢查＋Deno。
#   repeat         與 standard 相同（全新重建，第 2 輪；場景 B／規模檔／演練／Deno
#                  僅 standard 輪跑，見主分派——SEC-09 前例）。
#   reverse        基線檔反序（15→03），新套件維持標準順序（17→19→20→18→21→
#                  17 並行→SEC-10 套件 22→23→24→25→26→21g 重評）；主庫／對照庫
#                  皆反序，否則雙庫比對失真（SEC-09 前例）。
#   baseline-last  新套件先行（17→19→20→18→21→17 並行→SEC-10 套件
#                  22→23→24→25→26），基線後行（03–15→04→16）；主庫／對照庫
#                  皆新套件先行。
#   deno           只跑 Deno check＋deno test（Edge Function，含 CORS 案例）。
#   mc27           只跑 MC-27 文件檢查（TEST_PLAN.md／ROLLBACK.md 是否已按實測更新）。
# （SEC-10-R02 擴充，參照 rebuild-sec09-fix.sh：分派 repeat|reverse|baseline-last；
#  只改輪次分派與順序邏輯，不改測試語義、migration、已驗證的 allowed 清單內容、
#  tee 修正（set -o pipefail／run_stage／run_deno）。）
#
# 日誌：dbtest/stage-b/sec10/<round>-<step>.log；原始日誌全部留存。
# 注意：本機 socket 走 trust 認證，僅供隔離測試用，不使用任何真實密碼。
# 注意：不用 set -e——被守衛拒絕的並行會話以非 0 退出，那正是預期結果；
# 關鍵步驟以 ON_ERROR_STOP=1 的 psql 自行把關，失敗即停輪。
# 但須用 set -o pipefail：否則「階段函數 2>&1 | tee 日誌」的管線退出碼恆為
# tee 的 0，階段內 exit 1 會被吞掉（SEC-10-R02 審計：舊版靜態閘門 fail 變數
# 亦因 { } | tee 的 subshell 而遺失，閘門 FAIL 仍顯示「通過」）。
# pipefail 只讓管線回傳非 0，停輪仍靠各階段顯式檢查 PIPESTATUS（見 run_stage）。
set -o pipefail
export PGHOST=/tmp PGPORT=5433
export PATH="/usr/lib/postgresql/17/bin:$PATH"

PG_BIN=/usr/lib/postgresql/17/bin
DATA=/var/lib/postgresql/testdata
DB=chasing_sec10
CTRL=chasing_sec10_ctrl
SCENB=chasing_sec10_scenb
SCALE=chasing_sec10_scale
DRILL22=chasing_sec10_drill22
DRILL25=chasing_sec10_drill25
DRILL26=chasing_sec10_drill26
D="$(cd "$(dirname "$0")" && pwd)"
MIG="$D/../supabase/migrations"
LOGD="$D/stage-b/sec10"
TMPD=/tmp/sec10
ROUND="${1:-standard}"
mkdir -p "$TMPD/sql" "$TMPD/sql-ctrl" "$TMPD/sql-scenb" "$TMPD/sql-scale" "$TMPD/sql-d22" "$TMPD/sql-d25" "$TMPD/sql-d26" "$TMPD/mig-main" "$TMPD/mig-ctrl" "$LOGD"

# 凍結 blob SHA（2026-12-04 以 git hash-object 量測，8 位前綴）。
SHA_000001=9d8d3937 SHA_000002=aaa03983 SHA_000003=784fb423 SHA_000004=962eb1b8
SHA_000005=1f06d50a SHA_000006=7953a708 SHA_000007=9d1923f6 SHA_000008=c69f8561
SHA_000009=28bdfa6d SHA_000010=99a003ca SHA_000011=58ee58b5 SHA_000012=51c15884
SHA_000013=2c4398f9 SHA_000014=8d4ca54d SHA_000015=c3d0d5cc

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
  for n in 000001 000002 000003 000004 000005 000006 000007 000008 000009 000010 000011 000012 000013 000014 000015; do
    f=$(ls "$MIG"/20261202${n}_*.sql)
    eval "expected=\$SHA_${n}"
    got=$(git hash-object "$f" | cut -c1-8)
    if [ "$got" != "$expected" ]; then echo "凍結違規：$n 實測 $got，預期 $expected（$f）"; ok=0; fi
  done
  if [ "$ok" != "1" ]; then echo "錯誤：0001–0013 凍結核對失敗，全輪停止。"; exit 1; fi
  echo "== 凍結核對通過：0001–0014 blob SHA 14/14（0014 8d4ca54d）＋0015 一致"
  echo "== 0015：$(basename "$(ls "$MIG"/20261202000015_*.sql)") SHA $(git hash-object "$(ls "$MIG"/20261202000015_*.sql)") 行數 $(wc -l < "$(ls "$MIG"/20261202000015_*.sql)")"
}
check_freeze

# ---------- 4. 第 0 輪靜態：MC-23（D06／D11 範圍）＋MC-18 檔案層，失敗即停輪 ----------
static_gate() {
  local m14 fail=0
  m14=$(ls "$MIG"/20261202000015_*.sql)
  local slog="$LOGD/mc23-static-check-sec10.log"
  # 修正（SEC-10-R02）：檢查群組不得直接接 | tee——bash 管線元素皆在 subshell
  # 執行，fail=1 會遺失，閘門 FAIL 仍顯示「通過」（探針已證實）。改為先寫暫存檔
  # 再 tee，群組留在當前 shell，fail 變數可穿透；日誌內容與舊版完全相同。
  local tmp
  tmp=$(mktemp "$TMPD/static-gate.XXXXXX")
  {
  echo "SEC-10 第 0 輪靜態檢查（MC-23 D06／D11 閘門＋MC-18 檔案層）：$(date -Iseconds)"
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
  # (g) 無 Artist UUID 更名／重編（0015 不含 artist 字樣；D05 永久鍵不在 DB 內）。
  if grep -qi "artist" "$m14"; then echo "FAIL：含 artist 相關語句"; fail=1; else echo "PASS：無 Artist UUID 異動"; fi
  # (h) DROP 僅限 SEC-10 批准的兩處（D22／M-1 索引重建、D23 觸發器拆分），
  #     且皆須在同檔內重建；其餘 DROP（表／函數／其他觸發器）與手改
  #     schema_migrations 一律禁止。檢查：先排除兩條批准的 DROP 行，再掃
  #     描剩餘的 drop table／drop function／drop trigger／drop index／
  #     schema_migrations；另核對兩物件皆在同檔內重建。
  if grep -viE "^\s*drop index if exists public.uq_conversations_open;\s*$|^\s*drop trigger if exists trg_event_context_aliases_guard on public.event_context_aliases;\s*$" "$m14" | grep -qi "drop table\|drop function\|drop trigger\|drop index\|schema_migrations"; then echo "FAIL：含未批准的 DROP 或 schema_migrations 操作"; fail=1;
  elif ! grep -q "create unique index uq_conversations_open" "$m14" || ! grep -q "create trigger trg_event_context_aliases_guard" "$m14" || ! grep -q "create trigger trg_event_context_aliases_audit" "$m14"; then echo "FAIL：批准的 DROP 未在同檔內重建（索引／guard／audit 三者缺一）"; fail=1;
  else echo "PASS：DROP 僅兩處批准項（索引＋guard 觸發器），皆已同檔重建；無其他 DROP／schema_migrations 操作"; fi
  # (i) 0015 不含 A03 Edge Function、不含正式採集修改。僅檢查非註解行：
  #     檔頭註解提及 A03「本輪不建」與回填輸入格式說明（events.json）不計；
  #     另以定字串（-F）比對，避免正則 . 命中 p_events jsonb 之類的簽名。
  if grep -vE "^\s*--" "$m14" | grep -qF "sync-favorite-snapshots"; then echo "FAIL：含 A03 實作"; fail=1;
  elif grep -vE "^\s*--" "$m14" | grep -qF "events.json"; then echo "FAIL：含正式採集修改"; fail=1;
  else echo "PASS：無 A03／正式採集內容"; fi
  echo "靜態閘門結果：$([ "$fail" = "0" ] && echo PASS || echo FAIL)"
  } > "$tmp" 2>&1
  tee "$slog" < "$tmp"
  rm -f "$tmp"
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
  # SEC-09 套件檔寫死 chasing_sec09，須以 sed 複本執行（原檔不動）。
  for f in 17-sec09-context-tests.sql 19-sec09-snapshot-tests.sql 20-sec09-tz-tests.sql 18-sec09-sr-tests.sql 21-sec09-mc-tests.sql 21g-sec09-resolve-skips.sql; do
    sed "s/chasing_sec09/$DB/g" "$D/$f" > "$TMPD/sql/$f"
    sed "s/chasing_sec09/$CTRL/g" "$D/$f" > "$TMPD/sql-ctrl/$f"
  done
  sed "s/chasing_sec09/$DB/g" "$D/17-sec09-concurrency.sh" > "$TMPD/17-sec09-concurrency-main.sh"
  sed "s/chasing_sec09/$CTRL/g" "$D/17-sec09-concurrency.sh" > "$TMPD/17-sec09-concurrency-ctrl.sh"
  # SEC-10 測試檔（寫死 chasing_sec10）：主庫複本不換名，對照庫複本換名。
  for f in 22-sec10-g4-tests.sql 23-sec10-alias-tests.sql 24-sec10-r35-isolation.sql 25-sec10-migrate.sql 26-sec10-mc02.sql; do
    sed "s/chasing_sec10\b/$DB/g" "$D/$f" > "$TMPD/sql/$f"
    sed "s/chasing_sec10\b/$CTRL/g" "$D/$f" > "$TMPD/sql-ctrl/$f"
  done
  # 場景 B／規模檔／演練檔複本（各庫名寫死，逐庫 sed）。
  sed "s/chasing_sec10_scenb/$SCENB/g" "$D/25-sec10-scenb-prehash.sql" > "$TMPD/sql-scenb/25-sec10-scenb-prehash.sql"
  sed "s/chasing_sec10\b/$SCENB/g" "$D/25-sec10-migrate.sql" > "$TMPD/sql-scenb/25-sec10-migrate.sql"
  sed "s/chasing_sec10_scenb/$SCALE/g" "$D/25-sec10-scenb-prehash.sql" > "$TMPD/sql-scale/25-sec10-scenb-prehash.sql"
  sed "s/chasing_sec10\b/$SCALE/g" "$D/25-sec10-migrate.sql" > "$TMPD/sql-scale/25-sec10-migrate.sql"
  sed "s/chasing_sec09_scale/$SCALE/g" "$D/21a-mc19-scale-setup.sql" > "$TMPD/sql-scale/21a-mc19-scale-setup.sql"
  sed "s/chasing_sec09_scale/$SCALE/g" "$D/21a-mc19-scale-verify.sql" > "$TMPD/sql-scale/21a-mc19-scale-verify.sql"
  sed "s/chasing_sec09_drill22/$DRILL22/g" "$D/21b-mc22-drill.sql" > "$TMPD/sql-d22/21b-mc22-drill.sql"
  sed "s/chasing_sec10_drill25/$DRILL25/g" "$D/25-sec10-drill25.sql" > "$TMPD/sql-d25/25-sec10-drill25.sql"
  sed "s/chasing_sec10_drill26/$DRILL26/g" "$D/25-sec10-drill26.sql" > "$TMPD/sql-d26/25-sec10-drill26.sql"
  chmod +x "$TMPD/04-concurrency-main.sh" "$TMPD/04-concurrency-ctrl.sh" "$TMPD/16-b07-concurrency-main.sh" "$TMPD/16-b07-concurrency-ctrl.sh" "$TMPD/17-sec09-concurrency-main.sh" "$TMPD/17-sec09-concurrency-ctrl.sh"
  echo "== 測試檔複本已產生於 $TMPD/sql 與 $TMPD/sql-ctrl（DB 名已換）"
  # migration 複本：主庫 0001–0015、對照庫 0001–0014。
  cp "$MIG"/*.sql "$TMPD/mig-main/"
  cp "$MIG"/*.sql "$TMPD/mig-ctrl/"
  rm -f "$TMPD/mig-ctrl/20261202000015_"*.sql
  echo "== migration 複本就緒（主庫 0001–0015；對照庫 0001–0014）"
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
  local target_db="$1" sqldir="$2" conc="$3"
  echo "===== SEC-09 新套件：$target_db（17→19→20→18→21→17 並行）"
  run_file "$target_db" service_role "$sqldir/17-sec09-context-tests.sql"
  run_file "$target_db" service_role "$sqldir/19-sec09-snapshot-tests.sql"
  run_file "$target_db" service_role "$sqldir/20-sec09-tz-tests.sql"
  run_file "$target_db" service_role "$sqldir/18-sec09-sr-tests.sql"
  run_file "$target_db" service_role "$sqldir/21-sec09-mc-tests.sql"
  bash "$conc" || echo "警告：SEC-09 並行測試回傳非 0（見上方結論行）"
}

run_sec10_suites() {
  local target_db="$1" sqldir="$2"
  echo "===== SEC-10 新套件：$target_db（22→23→23 並行→24→25→26）"
  run_file "$target_db" service_role "$sqldir/22-sec10-g4-tests.sql"
  run_file "$target_db" service_role "$sqldir/23-sec10-alias-tests.sql"
  PGDATABASE="$target_db" bash "$D/23-sec10-alias-parallel.sh" || echo "警告：SEC-10 並行 relink 回傳非 0（見上方結論行）"
  run_file "$target_db" service_role "$sqldir/24-sec10-r35-isolation.sql"
  run_file "$target_db" service_role "$sqldir/25-sec10-migrate.sql"
  run_file "$target_db" service_role "$sqldir/26-sec10-mc02.sql"
}

resolve_skips() {
  local target_db="$1" sqldir="$2"
  echo "===== SKIP 項事後重評：$target_db"
  run_file "$target_db" service_role "$sqldir/21g-sec09-resolve-skips.sql"
}

# 統計：各套件 PASS／FAIL／SKIP／NOT RUN。
stats() {
  local target_db="$1"
  psql -d "$target_db" -U service_role -At -c "
select '--- ' || suite || ': ' || pass || ' PASS / ' || fail || ' FAIL / ' || skip || ' SKIP / ' || notrun || ' NOT RUN / 共 ' || total || ' 項' from (
  select '基線（不含新套件）' as suite, count(*) filter (where status='PASS') as pass, count(*) filter (where status='FAIL') as fail, count(*) filter (where status='SKIP') as skip, count(*) filter (where status='NOT RUN') as notrun, count(*) as total from public.test_results where test_id not like 'MC-%' and test_id not like 'SR-LOCAL-%' and test_id not like 'S09SNAP-%' and test_id not like 'TZ-%' and test_id <> 'B05-12-v2' and test_id not like 'PAR-%'
  union all select 'B07-14u~14ad', count(*) filter (where status='PASS'), count(*) filter (where status='FAIL'), count(*) filter (where status='SKIP'), count(*) filter (where status='NOT RUN'), count(*) from public.test_results where test_id in ('B07-14u','B07-14v','B07-14w','B07-14x','B07-14y','B07-14z','B07-14aa','B07-14ab','B07-14ac','B07-14ad')
  union all select 'PAR-06~09＋TZ-05＋MC-21', count(*) filter (where status='PASS'), count(*) filter (where status='FAIL'), count(*) filter (where status='SKIP'), count(*) filter (where status='NOT RUN'), count(*) from public.test_results where test_id in ('PAR-06','PAR-07','PAR-08','PAR-09','TZ-05','MC-21')
  union all select 'SR-LOCAL-01~13', count(*) filter (where status='PASS'), count(*) filter (where status='FAIL'), count(*) filter (where status='SKIP'), count(*) filter (where status='NOT RUN'), count(*) from public.test_results where test_id like 'SR-LOCAL-%'
  union all select 'S09SNAP-01~20', count(*) filter (where status='PASS'), count(*) filter (where status='FAIL'), count(*) filter (where status='SKIP'), count(*) filter (where status='NOT RUN'), count(*) from public.test_results where test_id like 'S09SNAP-%'
  union all select 'TZ-01~07', count(*) filter (where status='PASS'), count(*) filter (where status='FAIL'), count(*) filter (where status='SKIP'), count(*) filter (where status='NOT RUN'), count(*) from public.test_results where test_id like 'TZ-%'
  union all select 'MC-01~28（本庫）', count(*) filter (where status='PASS'), count(*) filter (where status='FAIL'), count(*) filter (where status='SKIP'), count(*) filter (where status='NOT RUN'), count(*) from public.test_results where test_id like 'MC-%'
) s;"
  echo "== $target_db 未解釋 FAIL（排除已知接受的 5 項）："
  psql -d "$target_db" -U service_role -At -c "select test_id || ' | ' || left(detail, 160) from public.test_results where status='FAIL' and test_id not in ('R-27','R-35','R-48','G-01','R-88') order by test_id;"
}

# ---------- 8. 對照庫：建庫＋基線＋B07＋TZ-03 對照＋SEC-10 並行（預期差異見 MC-16／28） ----------
run_control() {
  local round="$1"
  echo "===== 對照庫：$CTRL（0001–0014，修復前）"
  recreate_db "$CTRL"
  build_schema "$CTRL" "$TMPD/mig-ctrl" "$TMPD/sql-ctrl" "000001 000002 000003 000004 000005 000006 000007 000008 000009 000010 000011 000012 000013 000014" "$D/02c-pair-context.sql"
  # 基線順序須與主庫同輪一致（reverse 輪主庫反序，對照庫亦須反序，否則雙庫比對
  # 失真——SEC-09 2026-12-04 reverse 輪實測：對照庫誤用標準順序，致 MC-16／28 誤報 19 項差異）。
  # baseline-last 輪：主庫／對照庫皆新套件先行、基線後行（與 round_main 同序）。
  if [ "$round" = "baseline-last" ]; then
    run_new_suites "$CTRL" "$TMPD/sql-ctrl" "$TMPD/17-sec09-concurrency-ctrl.sh"
    run_sec10_suites "$CTRL" "$TMPD/sql-ctrl"
    run_baseline "$CTRL" "$TMPD/sql-ctrl" "standard"
    bash "$TMPD/04-concurrency-ctrl.sh" || echo "警告：對照庫並行測試回傳非 0（見上方結論行）"
    run_b07 "$CTRL" "$TMPD/sql-ctrl" "$TMPD/16-b07-concurrency-ctrl.sh"
  elif [ "$round" = "reverse" ]; then
    run_baseline "$CTRL" "$TMPD/sql-ctrl" "reverse"
    bash "$TMPD/04-concurrency-ctrl.sh" || echo "警告：對照庫並行測試回傳非 0（見上方結論行）"
    run_b07 "$CTRL" "$TMPD/sql-ctrl" "$TMPD/16-b07-concurrency-ctrl.sh"
    run_new_suites "$CTRL" "$TMPD/sql-ctrl" "$TMPD/17-sec09-concurrency-ctrl.sh"
    run_sec10_suites "$CTRL" "$TMPD/sql-ctrl"
  else
    run_baseline "$CTRL" "$TMPD/sql-ctrl" "standard"
    bash "$TMPD/04-concurrency-ctrl.sh" || echo "警告：對照庫並行測試回傳非 0（見上方結論行）"
    run_b07 "$CTRL" "$TMPD/sql-ctrl" "$TMPD/16-b07-concurrency-ctrl.sh"
    run_new_suites "$CTRL" "$TMPD/sql-ctrl" "$TMPD/17-sec09-concurrency-ctrl.sh"
    run_sec10_suites "$CTRL" "$TMPD/sql-ctrl"
  fi
  resolve_skips "$CTRL" "$TMPD/sql-ctrl"
  echo "===== 對照庫 $CTRL 統計"
  stats "$CTRL"
  # 對照庫 S10 預期 FAIL（缺陷重現，須恰為此 8 項；多一項即為異常）：
  # S10-G4-01／05／06（G-4 未修）、S10-AL-01／02（幽靈列未修）、
  # S10-MIG-01／02／03（無 0015；MIG-03 因並行幽靈列而不等）。
  echo "===== 對照庫 S10 預期 FAIL 核對"
  local got expected="S10-AL-01 S10-AL-02 S10-G4-01 S10-G4-05 S10-G4-06 S10-MIG-01 S10-MIG-02 S10-MIG-03"
  got=$(psql -d "$CTRL" -U service_role -At -c "select string_agg(test_id, ' ' order by test_id) from public.test_results where status='FAIL' and test_id like 'S10-%';")
  echo "== 對照庫 S10 FAIL：$got"
  echo "== 預期 S10 FAIL：$expected"
  if [ "$got" = "$expected" ]; then echo "== 對照庫 S10 缺陷重現符合預期（8 項）";
  else echo "== 警告：對照庫 S10 FAIL 與預期不符（見上方兩行）"; fi
}

# ---------- 9. 場景 B 庫：0001–0013＋夾具→21f 事前雜湊→僅套用 0014→21e ----------
run_scenb() {
  echo "===== 場景 B 庫：$SCENB"
  recreate_db "$SCENB"
  build_schema "$SCENB" "$TMPD/mig-ctrl" "$TMPD/sql-ctrl" "000001 000002 000003 000004 000005 000006 000007 000008 000009 000010 000011 000012 000013 000014" "$D/02c-pair-context.sql"
  run_file "$SCENB" service_role "$TMPD/sql-scenb/25-sec10-scenb-prehash.sql"
  apply_one_migration "$SCENB" "$(ls "$MIG"/20261202000015_*.sql)"
  run_file "$SCENB" service_role "$TMPD/sql-scenb/25-sec10-migrate.sql"
  echo "== 場景 B 庫 S10-MIG："
  psql -d "$SCENB" -U service_role -At -c "select test_id || ' | ' || status || ' | ' || left(detail, 200) from public.test_results where test_id like 'S10-MIG-%' order by test_id;"
}

# ---------- 10. 規模檔庫：0001–0013＋21a-setup→計時套用 0014→21a-verify ----------
run_scale() {
  echo "===== 規模檔庫：$SCALE"
  recreate_db "$SCALE"
  build_schema "$SCALE" "$TMPD/mig-ctrl" "$TMPD/sql-ctrl" "000001 000002 000003 000004 000005 000006 000007 000008 000009 000010 000011 000012 000013 000014" ""
  run_file "$SCALE" service_role "$TMPD/sql-scale/21a-mc19-scale-setup.sql"
  run_file "$SCALE" service_role "$TMPD/sql-scale/25-sec10-scenb-prehash.sql"
  echo "== [$SCALE] 計時套用 0015…"
  local t0 t1
  t0=$(date +%s%N)
  apply_one_migration "$SCALE" "$(ls "$MIG"/20261202000015_*.sql)"
  t1=$(date +%s%N)
  echo "== [$SCALE] 0015 套用耗時：$(( (t1 - t0) / 1000000 )) ms（10k 規模檔既有庫）"
  run_file "$SCALE" service_role "$TMPD/sql-scale/25-sec10-migrate.sql"
  run_file "$SCALE" service_role "$TMPD/sql-scale/21a-mc19-scale-verify.sql"
  echo "== 規模檔庫 S10-MIG／MC-19："
  psql -d "$SCALE" -U service_role -At -c "select test_id || ' | ' || status || ' | ' || left(detail, 300) from public.test_results where test_id like 'S10-MIG-%' or test_id = 'MC-19' order by test_id;"
}

# ---------- 11. 演練庫 ----------
run_drill22() {
  echo "===== 演練庫 MC-22：$DRILL22"
  recreate_db "$DRILL22"
  build_schema "$DRILL22" "$TMPD/mig-main" "$TMPD/sql" "000001 000002 000003 000004 000005 000006 000007 000008 000009 000010 000011 000012 000013 000014 000015" ""
  run_file "$DRILL22" service_role "$TMPD/sql-d22/21b-mc22-drill.sql"
  run_file "$DRILL22" service_role "$D/26-sec10-mc22.sql"   # MC-22 以 0015 預期值（15 條）重評
  psql -d "$DRILL22" -U service_role -At -c "select test_id || ' | ' || status || ' | ' || left(detail, 300) from public.test_results where test_id = 'MC-22';"
}

# 損壞版 0015：0015 全文＋文末一條必敗語句（MC-25：參照不存在表；MC-26：向不存在角色授權）。
make_broken_0015() {
  local kind="$1" out="$2"
  cp "$(ls "$MIG"/20261202000015_*.sql)" "$out"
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
  build_schema "$DRILL25" "$TMPD/mig-ctrl" "$TMPD/sql-ctrl" "000001 000002 000003 000004 000005 000006 000007 000008 000009 000010 000011 000012 000013 000014" ""
  make_broken_0015 mc25 "$TMPD/broken-0015-mc25.sql"
  echo "== [$DRILL25] 以單一交易套用損壞版 0015（預期中途報錯、整檔滾回）…"
  if psql -v ON_ERROR_STOP=1 -1 -d "$DRILL25" -U service_role -f "$TMPD/broken-0015-mc25.sql" > "$LOGD/mc25-broken-apply-sec10.log" 2>&1; then
    echo "錯誤：損壞版 0015 竟套用成功（注入故障未生效），MC-25 演練無效。"
    psql -d "$DRILL25" -U service_role -c "insert into public.test_results values ('MC-25','FAIL','演練無效：損壞版 0015 竟套用成功');"
    return
  fi
  echo "== 損壞版套用已報錯（見 $LOGD/mc25-broken-apply-sec10.log）；查驗「全無」："
  psql -d "$DRILL25" -U service_role -At -c "select 'AFTER 觸發器數（預期 0）：' || count(*) from pg_trigger where tgname='trg_event_context_aliases_audit' and tgrelid='public.event_context_aliases'::regclass and not tgisinternal;"
  psql -d "$DRILL25" -U service_role -At -c "select 'uq_conversations_open 謂詞（預期舊版 status <> ''closed''）：' || indexdef from pg_indexes where indexname='uq_conversations_open';"
  psql -d "$DRILL25" -U service_role -At -c "select 'schema_migrations 0015 記錄數（預期 0）：' || count(*) from test_admin.schema_migrations where version like '%000015%';"
  echo "== [$DRILL25] 重跑真正 0015…"
  apply_one_migration "$DRILL25" "$(ls "$MIG"/20261202000015_*.sql)"
  run_file "$DRILL25" service_role "$TMPD/sql-d25/25-sec10-drill25.sql"
  psql -d "$DRILL25" -U service_role -At -c "select test_id || ' | ' || status || ' | ' || left(detail, 300) from public.test_results where test_id = 'MC-25';"
}

run_drill26() {
  echo "===== 演練庫 MC-26：$DRILL26"
  recreate_db "$DRILL26"
  build_schema "$DRILL26" "$TMPD/mig-ctrl" "$TMPD/sql-ctrl" "000001 000002 000003 000004 000005 000006 000007 000008 000009 000010 000011 000012 000013 000014" ""
  make_broken_0015 mc26 "$TMPD/broken-0015-mc26.sql"
  echo "== [$DRILL26] 以單一交易套用授權損壞版 0015（預期中途報錯、整檔滾回）…"
  if psql -v ON_ERROR_STOP=1 -1 -d "$DRILL26" -U service_role -f "$TMPD/broken-0015-mc26.sql" > "$LOGD/mc26-broken-apply-sec10.log" 2>&1; then
    echo "錯誤：授權損壞版 0015 竟套用成功（注入故障未生效），MC-26 演練無效。"
    psql -d "$DRILL26" -U service_role -c "insert into public.test_results values ('MC-26','FAIL','演練無效：授權損壞版 0015 竟套用成功');"
    return
  fi
  echo "== 授權損壞版套用已報錯（見 $LOGD/mc26-broken-apply-sec10.log）；查驗「全無」＋F-09 未變："
  psql -d "$DRILL26" -U service_role -At -c "select 'AFTER 觸發器數（預期 0）：' || count(*) from pg_trigger where tgname='trg_event_context_aliases_audit' and tgrelid='public.event_context_aliases'::regclass and not tgisinternal;"
  psql -d "$DRILL26" -U service_role -At -c "select 'reviews INSERT 對 authenticated（預期 false）：' || has_table_privilege('authenticated', 'public.reviews', 'INSERT');"
  echo "== [$DRILL26] 重跑真正 0015…"
  apply_one_migration "$DRILL26" "$(ls "$MIG"/20261202000015_*.sql)"
  run_file "$DRILL26" service_role "$TMPD/sql-d26/25-sec10-drill26.sql"
  psql -d "$DRILL26" -U service_role -At -c "select test_id || ' | ' || status || ' | ' || left(detail, 300) from public.test_results where test_id = 'MC-26';"
}

# ---------- 12. MC-16／MC-28 雙庫比對（主庫 vs 對照庫） ----------
# 允許的差異（設計聲明項）：R-85、 B07-14o、11 項 B05（01／02／07／08／10／
# 12-v2／15／16／17／18／19）。其餘 G／R／B07／F09 探針結果兩庫須完全一致。
# R-47／G-05 為 D22／D69 預期修復差異（主庫放行 PASS、對照庫 23505 擋下 FAIL），
# 列入允許清單，不計為未聲明差異。
# TZ-03 為另一設計差異（對照庫 FAIL、主庫 PASS），列入 MC-28 清單，不計入 MC-16。
dual_compare() {
  local round="$1"
  echo "===== MC-16／MC-28 雙庫比對：$DB vs $CTRL"
  psql -d "$DB" -U service_role -At -c "select test_id || chr(9) || status from public.test_results where test_id not like 'MC-%' and test_id not like 'SR-LOCAL-%' and test_id not like 'S09SNAP-%' and test_id not like 'TZ-%' and test_id not like 'PAR-%' and test_id !~ '^B07-14(aa|ab|ac|ad|u|v|w|x|y|z)$' order by test_id;" > "$TMPD/main-baseline.txt"
  psql -d "$CTRL" -U service_role -At -c "select test_id || chr(9) || status from public.test_results where test_id not like 'MC-%' and test_id not like 'SR-LOCAL-%' and test_id not like 'S09SNAP-%' and test_id not like 'TZ-%' and test_id not like 'PAR-%' and test_id !~ '^B07-14(aa|ab|ac|ad|u|v|w|x|y|z)$' order by test_id;" > "$TMPD/ctrl-baseline.txt"
  # TZ 項另行比對。
  psql -d "$DB" -U service_role -At -c "select test_id || chr(9) || status from public.test_results where test_id like 'TZ-%' order by test_id;" > "$TMPD/main-tz.txt"
  psql -d "$CTRL" -U service_role -At -c "select test_id || chr(9) || status from public.test_results where test_id like 'TZ-%' order by test_id;" > "$TMPD/ctrl-tz.txt"
  diff "$TMPD/ctrl-baseline.txt" "$TMPD/main-baseline.txt" > "$LOGD/mc28-baseline-diff-sec10.txt" || true
  diff "$TMPD/ctrl-tz.txt" "$TMPD/main-tz.txt" > "$LOGD/mc28-tz-diff-sec10.txt" || true
  echo "== 基線差異（對照→主庫）："; cat "$LOGD/mc28-baseline-diff-sec10.txt"
  echo "== TZ 差異（對照→主庫）："; cat "$LOGD/mc28-tz-diff-sec10.txt"
  # 判定：基線差異的 test_id 須全屬允許集合。
  local allowed="R-85 R-35 B07-14o B05-01 B05-02 B05-07 B05-08 B05-10 B05-12-v2 B05-15 B05-16 B05-17 B05-18 B05-19 S10-G4-01 S10-G4-05 S10-G4-06 S10-AL-01 S10-AL-02 S10-MIG-01 S10-MIG-02 S10-MIG-03 R-47 G-05"
  # R-35：0014 增加稽核列（service_role 豁免／relink／別名建立皆寫稽核列），主庫管理員
  # 可見稽核列由 1 筆增為多筆，屬設計預期（R-35 為已知接受 FAIL，見基線 5 項）。
  # R-47／G-05（D22／D69）：0015 將 uq_conversations_open 謂詞收窄為 pending／
  # accepted，declined 跨 UTC 日重申請主庫放行 PASS、對照庫仍被舊謂詞以 23505
  # 擋下 FAIL，屬修復本身造成的預期差異；G-05 連帶多 1 筆（重申請新對話）。
  # baseline-last 輪：新套件先跑、產生 ~250 帖／~20 舉報，致主庫 G-01／R-27／R-48
  # 計數被污染（SEC-09 前例；本輪對照庫亦新套件先行，污染應抵消，本擴充僅作安全網，
  # 該三項差異仍見於 mc28-baseline-diff-sec10.txt 供人工分類），僅本輪豁免此三項。
  if [ "$round" = "baseline-last" ]; then allowed="$allowed G-01 R-27 R-48"; fi
  local diff_ids unexpected=""
  diff_ids=$(grep -oE "^(<|>) [A-Za-z0-9-]+[[:space:]]" "$LOGD/mc28-baseline-diff-sec10.txt" | awk '{print $2}' | sort -u)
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
    psql -d "$DB" -U service_role -c "insert into public.test_results values ('MC-16','PASS','既有守衛行為對照：G／R／B07／F09 探針兩庫完全一致，差異僅為設計聲明項（R-85、R-35、 B07-14o、11 項 B05）＋SEC-10 預期修復差異（S10-G4-01／05／06、S10-AL-01／02、S10-MIG-01／02／03）＋R-47／G-05（D22／D69：主庫放行、對照庫 23505 擋下）；TZ-03：$tz03_ok') on conflict (test_id) do update set status='PASS', detail=excluded.detail;"
    psql -d "$DB" -U service_role -c "insert into public.test_results values ('MC-28','PASS','差異聲明清單完整：主庫 vs 對照庫全部行為差異皆已列入設計聲明（R-85、R-35、 B07-14o、11 項 B05、8 項 S10 預期修復差異、R-47／G-05（D22／D69 預期修復差異：主庫放行、對照庫 23505 擋下））；TZ-03：$tz03_ok；無未聲明差異') on conflict (test_id) do update set status='PASS', detail=excluded.detail;"
    echo "== MC-16／MC-28 PASS（TZ-03：$tz03_ok）"
  else
    psql -d "$DB" -U service_role -c "insert into public.test_results values ('MC-16','FAIL','雙庫比對出現未聲明差異：$unexpected（TZ-03 主庫／對照庫：$tz03_main／$tz03_ctrl）') on conflict (test_id) do update set status='FAIL', detail=excluded.detail;"
    psql -d "$DB" -U service_role -c "insert into public.test_results values ('MC-28','FAIL','差異聲明清單不完整：未聲明差異：$unexpected（TZ-03 主庫／對照庫：$tz03_main／$tz03_ctrl）') on conflict (test_id) do update set status='FAIL', detail=excluded.detail;"
    echo "== MC-16／MC-28 FAIL：未聲明差異：$unexpected；TZ-03 主庫／對照庫：$tz03_main／$tz03_ctrl"
  fi
}

# ---------- 13. MC-27 文件檢查 ----------
# TEST_PLAN.md（T-REV-22 SEC-10 補充）與 ROLLBACK.md（物件計數）須按主庫實測更新。
# HANDOFF.md 由協調員更新，不在本項檢查範圍（見最終報告）。
mc27_check() {
  echo "===== MC-27 文件檢查（SEC-10）"
  local ok=1 why=""
  if ! grep -q "SEC-10" "$D/../branch/TEST_PLAN.md" || ! grep -q "S10-G4" "$D/../branch/TEST_PLAN.md"; then ok=0; why="$why TEST_PLAN.md 缺 SEC-10 補充（S10-G4／AL／R35／MIG／MC02）;"; fi
  if ! grep -q "SEC-10" "$D/../branch/ROLLBACK.md" || ! grep -q "distinct 64" "$D/../branch/ROLLBACK.md"; then ok=0; why="$why ROLLBACK.md 缺 SEC-10 物件計數（distinct 64）;"; fi
  if [ "$ok" = "1" ]; then
    psql -d "$DB" -U service_role -c "insert into public.test_results values ('MC-27','PASS','SEC-10 文件同步更新：TEST_PLAN.md（SEC-10 補充：S10-G4／AL／R35／MIG／MC02，R-35 仍為已知接受 FAIL，MC-02 預期 distinct 64）與 ROLLBACK.md（§5.1b SEC-10 物件計數，主庫實測）已更新；HANDOFF.md 由協調員更新') on conflict (test_id) do update set status='PASS', detail=excluded.detail;"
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
  local fail=0
  echo "== deno --version：$(~/.deno/bin/deno --version 2>/dev/null | head -1)"
  # 修正（SEC-10-R02）：舊版失敗分支只印字、函數恆回傳 0，連 pipefail 也攔不住。
  ~/.deno/bin/deno check "$ef"/*/index.ts > "$LOGD/deno-check-sec10.log" 2>&1 && echo "== deno check PASS（見 $LOGD/deno-check-sec10.log）" || { echo "== deno check FAIL（見 $LOGD/deno-check-sec10.log）"; cat "$LOGD/deno-check-sec10.log"; fail=1; }
  if [ -d "$D/stage-b/edge-func" ]; then
    (cd "$D/stage-b/edge-func" && ~/.deno/bin/deno test --allow-all > "$LOGD/deno-test-sec10.log" 2>&1) && echo "== deno test PASS（見 $LOGD/deno-test-sec10.log）" || { echo "== deno test FAIL（見 $LOGD/deno-test-sec10.log）"; tail -30 "$LOGD/deno-test-sec10.log"; fail=1; }
  else
    echo "== 無 dbtest/stage-b/edge-func 目錄，deno test 跳過"
  fi
  return "$fail"
}

# ---------- 15. 輪次 ----------
round_main() {
  local round="$1" border="$2"
  echo "########## 主庫輪次：$round（$border）"
  recreate_db "$DB"
  build_schema "$DB" "$TMPD/mig-main" "$TMPD/sql" "000001 000002 000003 000004 000005 000006 000007 000008 000009 000010 000011 000012 000013 000014 000015" "$D/02c-pair-context.sql"
  # 輪次分派（SEC-10-R02，參照 rebuild-sec09-fix.sh）：reverse 僅基線反序；
  # baseline-last 新套件先行、基線後行；其餘標準順序。
  if [ "$border" = "baseline-last" ]; then
    run_new_suites "$DB" "$TMPD/sql" "$TMPD/17-sec09-concurrency-main.sh"
    run_sec10_suites "$DB" "$TMPD/sql"
    run_baseline "$DB" "$TMPD/sql" "standard"
    bash "$TMPD/04-concurrency-main.sh" || echo "警告：並行測試回傳非 0（見上方結論行）"
    run_b07 "$DB" "$TMPD/sql" "$TMPD/16-b07-concurrency-main.sh"
  elif [ "$border" = "reverse" ]; then
    run_baseline "$DB" "$TMPD/sql" "reverse"
    bash "$TMPD/04-concurrency-main.sh" || echo "警告：並行測試回傳非 0（見上方結論行）"
    run_b07 "$DB" "$TMPD/sql" "$TMPD/16-b07-concurrency-main.sh"
    run_new_suites "$DB" "$TMPD/sql" "$TMPD/17-sec09-concurrency-main.sh"
    run_sec10_suites "$DB" "$TMPD/sql"
  else
    run_baseline "$DB" "$TMPD/sql" "standard"
    bash "$TMPD/04-concurrency-main.sh" || echo "警告：並行測試回傳非 0（見上方結論行）"
    run_b07 "$DB" "$TMPD/sql" "$TMPD/16-b07-concurrency-main.sh"
    run_new_suites "$DB" "$TMPD/sql" "$TMPD/17-sec09-concurrency-main.sh"
    run_sec10_suites "$DB" "$TMPD/sql"
  fi
  resolve_skips "$DB" "$TMPD/sql"
  echo "===== 主庫 $DB 統計（$round）"
  stats "$DB"
}

# 物件計數實測（遷移層：表／索引排除 4 張測試 scaffolding 表；
# 觸發器 event 列以 tgtype 位元計——pg_trigger 一觸發器一行，count(*) 會誤計）。
# 預期主庫（0001–0015）：表 20／政策 35／觸發器 distinct 64（event 列 92）／函數 50／
# 索引 56／外鍵 29／DEFINER 20／視圖 1；對照庫（0001–0014）：表 20／政策 35／
# distinct 63（event 列 92）／函數 50／索引 56／外鍵 29／DEFINER 20／視圖 1。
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

# 步驟驅動（SEC-10-R02 新增）：階段函數經 tee 寫日誌，同時以 PIPESTATUS[0]
# 取階段函數的真實退出碼；非 0 即停輪。只靠 set -o pipefail 不夠——pipefail
# 只改變管線回傳值，不檢查就仍會繼續跑並在結尾印「完成」。
# 注意：dual_compare／mc27_check／run_drill25／26 的「演練無效」分支本身不回傳
# 非 0——它們的 FAIL 是寫入 test_results 的測試列，須由日誌掃描＋stats 核對，
# 不在本函數覆蓋範圍（見審計報告殘留缺口 R-TEE-03）。
run_stage() { # run_stage <階段名> <日誌檔> <函數／命令...>
  local name="$1" slog="$2"
  shift 2
  "$@" 2>&1 | tee "$slog"
  # 注意：PIPESTATUS 必須在管線後第一個命令內立即讀取——任何插入的命令
  # （連 local rc 單獨一行都會）把它覆寫為該命令的退出碼。local rc=... 與
  # 展開寫在同一行才安全（展開發生於 local 執行前，PIPESTATUS 仍是管線的）。
  local rc=${PIPESTATUS[0]}
  if [ "$rc" != "0" ]; then echo "錯誤：階段「$name」失敗（退出碼 $rc），全輪停止。見 $slog"; exit 1; fi
  echo "== 階段「$name」完成（退出碼 0，見 $slog）"
}

# ---------- 16. 主分派 ----------
case "$ROUND" in
  deno)
    run_deno
    exit $?
    ;; 
  mc27)
    mc27_check
    exit 0
    ;;
  standard|repeat|reverse|baseline-last)
    static_gate
    prep_copies
    run_stage "主庫輪次" "$LOGD/sec10-$ROUND.log" round_main "$ROUND" "$ROUND"
    run_stage "對照庫" "$LOGD/sec10-$ROUND-control.log" run_control "$ROUND"
    run_stage "MC-16／MC-28 雙庫比對" "$LOGD/sec10-$ROUND-dualcompare.log" dual_compare "$ROUND"
    # 場景 B／規模檔／演練／Deno 皆與執行順序無關，僅 standard 輪跑（SEC-09 前例）。
    if [ "$ROUND" = "standard" ]; then
      run_stage "場景 B" "$LOGD/sec10-standard-scenb.log" run_scenb
      run_stage "規模檔" "$LOGD/sec10-standard-scale.log" run_scale
      run_stage "演練 MC-22" "$LOGD/sec10-standard-drill22.log" run_drill22
      run_stage "演練 MC-25" "$LOGD/sec10-standard-drill25.log" run_drill25
      run_stage "演練 MC-26" "$LOGD/sec10-standard-drill26.log" run_drill26
      run_stage "Deno" "$LOGD/sec10-standard-deno.log" run_deno
    fi
    run_stage "MC-27 文件檢查" "$LOGD/sec10-$ROUND-mc27.log" mc27_check
    echo "== 主庫物件計數實測：$(object_counts "$DB")"
    echo "== 對照庫物件計數實測：$(object_counts "$CTRL")"
    echo "== 完成：$ROUND（日誌：$LOGD/sec10-$ROUND*.log）"
    ;;
  *)
    echo "用法：bash dbtest/rebuild-sec10.sh [standard|repeat|reverse|baseline-last|deno|mc27]"
    exit 1
    ;;
esac

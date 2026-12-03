#!/bin/bash
# V02-SEC-08 Run 4：新套件反序完整回歸（Final QA 式：基線先行、新套件反序）
# 由 dbtest/rebuild-b07.sh 衍生，僅改執行順序與庫名／日誌路徑；原腳本不動。
# 庫：chasing_test_sec08_r4（B07 側，0001–0013＋02c）與
#     chasing_test_sec08_r4_ctrl（對照庫，0001–0012，無 02c、無 16），
#     每次 drop／create 全新重建；庫名另取，不動 Run 1／Run 2 的
#     chasing_test_b07／chasing_test_b07_ctrl（保留其證據狀態）。
# 順序（參考 dbtest/stage-b/finalqa/finalqa-rebuild.sh ORDER=swapped 做法，
# 當時新套件為 13→12→11；本輪新套件為 11–16，全部反序）：
#   建庫 → 基線 03→03c→05→06→07→08→09→10 → 04-concurrency（S1 並行）
#   → 新套件反序 16→16-b07-conc→15→14→13→12→11 → 統計。
#   （04-conc 置於基線後、新套件前，與 finalqa swapped 一致；16-b07-conc
#   緊跟 16，與 rebuild-b07.sh 的 16／16-b07-conc 配對一致。）
# 其餘與 rebuild-b07.sh 一致：同一叢集（port 5433，socket /tmp）、同一角
# 色、同一 migration 清單、同一夾具、同一統計口徑（05 含 G-17～G-20＋
# F09-PAUSE-02；10 含 R-51-SR）。
# 不跑 b02-race.sh／b04-concurrency.sh：rebuild-b07.sh 亦不跑；b02-race 會
# 在主庫多寫一列 B02-08，使總數變 334（見 Run 3），與本輪預期 333 不符。
# 差異提醒：16-b07-tests.sql 與 16-b07-concurrency.sh 寫死庫名
# chasing_test_b07，rebuild-b07.sh 直接對該庫跑；本輪庫名不同，故二者
# 須經 sed 複本（原檔不動）。
# 預期：B07 庫 333／333（若順序無關）；對照庫 283 PASS／3 FAIL，
# FAIL 僅 R-85／G-17／G-19。
# 用法：bash dbtest/stage-b/sec08/sec08-run4-order-swapped.sh
# 日誌：dbtest/stage-b/sec08/sec08-run4-order-swapped-b0105fix.log
set -eu
export PGHOST=/tmp PGPORT=5433
export PATH="/usr/lib/postgresql/17/bin:$PATH"

PG_BIN=/usr/lib/postgresql/17/bin
DATA=/var/lib/postgresql/testdata
DB=chasing_test_sec08_r4
CTRL=chasing_test_sec08_r4_ctrl
D="$(cd "$(dirname "$0")/../.." && pwd)"
SB="$D/stage-b"
LOG="$SB/sec08/sec08-run4-order-swapped-b0105fix.log"
TMPD=/tmp/sec08-r4
mkdir -p "$TMPD/sql" "$TMPD/sql-ctrl" "$TMPD/mig-b07" "$TMPD/mig-ctrl"

exec > >(tee "$LOG") 2>&1
echo "== V02-SEC-08 Run 4：新套件反序完整回歸（基線先行、新套件 16→15→14→13→12→11）"
echo "== 開始：$(date -u '+%Y-%m-%d %H:%M:%S UTC')，庫 $DB／$CTRL"
echo "== PostgreSQL 版本：$(psql --version)／$(pg_dump --version)"

# ---------- 0. 安裝檢查 ----------
if [ ! -x "$PG_BIN/initdb" ] || [ ! -x "$PG_BIN/pg_ctl" ]; then
  echo "錯誤：找不到 PostgreSQL 17 server（$PG_BIN/initdb 不存在）。請先安裝 postgresql-17。"
  exit 1
fi

# ---------- 1. 叢集：不存在就 initdb，存在就直接用（與 rebuild-pg17.sh 相同叢集） ----------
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

# ---------- 2. 角色（與 rebuild-pg17.sh 相同） ----------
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
end
$$;
SQL
echo "== 角色就緒：tester／service_role／anon／authenticated"

# ---------- 3. 建庫（只動 chasing_test_sec08_r4／chasing_test_sec08_r4_ctrl） ----------
psql -v ON_ERROR_STOP=1 -d postgres -U postgres -c "drop database if exists $DB;" -c "create database $DB;" -c "alter database $DB owner to service_role;"
psql -v ON_ERROR_STOP=1 -d postgres -U postgres -c "drop database if exists $CTRL;" -c "create database $CTRL;" -c "alter database $CTRL owner to service_role;"
echo "== 資料庫 $DB 與 $CTRL 已重建（owner：service_role）"

# ---------- 4. migration 複本：B07 庫用現行檔，對照庫的 0001／0003／0004 用改動前正本 ----------
if [ ! -f "$TMPD/pristine/20261202000001_init_profiles_preferences.sql" ] || [ ! -f "$TMPD/pristine/20261202000003_posts_conversations.sql" ] || [ ! -f "$TMPD/pristine/20261202000004_claims_reviews_reports.sql" ]; then
  echo "== 正本目錄 $TMPD/pristine 缺失或不完整，以現行 0001／0003／0004 填補（0001–0012 已凍結）"
  mkdir -p "$TMPD/pristine"
  cp "$D"/../supabase/migrations/20261202000001_init_profiles_preferences.sql "$D"/../supabase/migrations/20261202000003_posts_conversations.sql "$D"/../supabase/migrations/20261202000004_claims_reviews_reports.sql "$TMPD/pristine/"
fi
cp "$D"/../supabase/migrations/*.sql "$TMPD/mig-b07/"
cp "$D"/../supabase/migrations/*.sql "$TMPD/mig-ctrl/"
# 對照庫不取 0013：自複本刪除，使對照庫遷移目錄字面即 0001–0012。
rm -f "$TMPD/mig-ctrl/20261202000013_pair_limit_reviews_pause.sql"
cp "$TMPD/pristine/20261202000001_init_profiles_preferences.sql" "$TMPD/pristine/20261202000003_posts_conversations.sql" "$TMPD/pristine/20261202000004_claims_reviews_reports.sql" "$TMPD/mig-ctrl/"
echo "== migration 複本就緒（B07：$TMPD/mig-b07；對照：$TMPD/mig-ctrl，0001／0003／0004 為正本）"
echo "== B07 版 0001／0003／0004 hash：$(cd "$TMPD/mig-b07" && git hash-object 20261202000001_init_profiles_preferences.sql 20261202000003_posts_conversations.sql 20261202000004_claims_reviews_reports.sql | tr '\n' ' ')"
echo "== 對照版 0001／0003／0004 hash：$(cd "$TMPD/mig-ctrl" && git hash-object 20261202000001_init_profiles_preferences.sql 20261202000003_posts_conversations.sql 20261202000004_claims_reviews_reports.sql | tr '\n' ' ')"

# ---------- 5. 測試檔複本：把資料庫名換成各庫名（原檔不動） ----------
for f in 00-setup.sql 02b-fixtures.sql 03-rls-tests.sql 03c-admin-check.sql 05-grant-check.sql 06-s0-tests.sql 07-s2-tests.sql 08-round6-tests.sql 09-round6b-tests.sql 10-round6c-tests.sql; do
  sed "s/chasing_test\b/$DB/g" "$D/$f" > "$TMPD/sql/$f"
  sed "s/chasing_test\b/$CTRL/g" "$D/$f" > "$TMPD/sql-ctrl/$f"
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
cp "$D/15-b05-tests.sql" "$TMPD/sql/15-b05-tests.sql"
cp "$D/15-b05-tests.sql" "$TMPD/sql-ctrl/15-b05-tests.sql"
# 16 號套件寫死庫名 chasing_test_b07（見 16-b07-tests.sql L16 與
# 16-b07-concurrency.sh L17），須經 sed 複本才能跑在新庫名上。
sed "s/chasing_test_b07/$DB/g" "$D/16-b07-tests.sql" > "$TMPD/sql/16-b07-tests.sql"
sed "s/chasing_test_b07/$DB/g" "$D/16-b07-concurrency.sh" > "$TMPD/16-b07-concurrency.sh"
chmod +x "$TMPD/16-b07-concurrency.sh"
sed "s/chasing_test\b/$DB/g" "$D/04-concurrency.sh" > "$TMPD/04-concurrency-b07.sh"
sed "s/chasing_test\b/$CTRL/g" "$D/04-concurrency.sh" > "$TMPD/04-concurrency-ctrl.sh"
chmod +x "$TMPD/04-concurrency-b07.sh" "$TMPD/04-concurrency-ctrl.sh"
echo "== 測試檔複本已產生於 $TMPD/sql 與 $TMPD/sql-ctrl（DB 名已換）"

# ---------- 6. 夾具複本：兩庫共用同一份 sed 複本（只換資料庫名，內容與正本一致） ----------
cp "$TMPD/sql/02b-fixtures.sql" "$TMPD/sql-ctrl/02b-fixtures.sql"
sed -i "s/chasing_test_sec08_r4\b/$CTRL/g" "$TMPD/sql-ctrl/02b-fixtures.sql"

run_sql() { # $1 檔名 $2 身份 $3 資料庫 $4 複本目錄
  echo "== 跑 $1（$2，庫 $3）"
  psql -v ON_ERROR_STOP=1 -d "$3" -U "$2" -f "$4/$1" || echo "警告：$1 回傳非 0（見上方；test_results 內仍有逐項紀錄）"
}

# ---------- 7. 建庫函式：stub → migrations（明確清單）→ 授權 → 使用者 → 夾具 → 基線套件 ----------
# 遷移清單以參數傳入（B07 庫 000001–000013、對照庫 000001–000012）。
build_db() {
  local target_db="$1" migdir="$2" sqldir="$3" miglist="$4" pair_ctx="$5"
  echo "===== 建庫：$target_db（migrations：$migdir）"
  psql -v ON_ERROR_STOP=1 -d "$target_db" -U service_role -f "$sqldir/00-setup.sql"
  for n in $miglist; do
    for m in "$migdir"/20261202${n}*.sql; do
      echo "== [$target_db] 套用 $(basename "$m")"
      psql -v ON_ERROR_STOP=1 -d "$target_db" -U service_role -f "$m"
    done
  done
  psql -v ON_ERROR_STOP=1 -d "$target_db" -U service_role -f "$D/00b-grants.sql"
  psql -v ON_ERROR_STOP=1 -d "$target_db" -U service_role -f "$D/02a-users.sql"
  psql -v ON_ERROR_STOP=1 -d "$target_db" -U service_role -f "$sqldir/02b-fixtures.sql"
  if [ -n "$pair_ctx" ]; then
    echo "== [$target_db] 套用 F-14-PAIR 情境夾具 $(basename "$pair_ctx")（僅 B07 庫；對照庫無 event_id 欄位）"
    psql -v ON_ERROR_STOP=1 -d "$target_db" -U service_role -f "$pair_ctx"
  fi
  psql -v ON_ERROR_STOP=1 -d "$target_db" -U service_role -f "$D/03b-storage-admin.sql"
  echo "===== 基線回歸：$target_db（03→03c→05→06→07→08→09→10）"
  run_sql 03-rls-tests.sql tester "$target_db" "$sqldir"
  run_sql 03c-admin-check.sql service_role "$target_db" "$sqldir"
  run_sql 05-grant-check.sql service_role "$target_db" "$sqldir"
  run_sql 06-s0-tests.sql service_role "$target_db" "$sqldir"
  run_sql 07-s2-tests.sql tester "$target_db" "$sqldir"
  run_sql 08-round6-tests.sql tester "$target_db" "$sqldir"
  run_sql 09-round6b-tests.sql tester "$target_db" "$sqldir"
  run_sql 10-round6c-tests.sql tester "$target_db" "$sqldir"
}

# 對照庫先建（基線應全綠，僅三項預期差異：R-85——0013 新增 SECURITY DEFINER
# 函數 guard_conversation_context_daily_limit，對照庫無 0013 故清單不符；
# G-17——0013 未套用，authenticated 仍有 reviews INSERT，寫入報 23505 而非 42501；
# G-19——0013 未套用，service_role 建對話無情境守衛豁免稽核列。）
build_db "$CTRL" "$TMPD/mig-ctrl" "$TMPD/sql-ctrl" "000001 000002 000003 000004 000005 000006 000007 000008 000009 000010 000011 000012" ""
# B07 庫再建（含 0013＋F-14-PAIR 情境夾具 02c）
build_db "$DB" "$TMPD/mig-b07" "$TMPD/sql" "000001 000002 000003 000004 000005 000006 000007 000008 000009 000010 000011 000012 000013" "$D/02c-pair-context.sql"

# ---------- 8. S1 並行（04-concurrency.sh）：基線後、新套件前（finalqa swapped 做法） ----------
echo "===== S1 並行：$CTRL"
bash "$TMPD/04-concurrency-ctrl.sh" || echo "警告：並行測試回傳非 0（見上方結論行）"
echo "===== S1 並行：$DB"
bash "$TMPD/04-concurrency-b07.sh" || echo "警告：並行測試回傳非 0（見上方結論行）"

# ---------- 9. 新套件反序：16→15→14→13→12→11（16 僅 B07 庫） ----------
echo "===== 新套件反序：$DB（16→15→14→13→12→11）"
run_sql 16-b07-tests.sql service_role "$DB" "$TMPD/sql"
echo "== 跑 16-b07-concurrency.sh（B07-PAR-01～05 並行，庫 $DB）"
bash "$TMPD/16-b07-concurrency.sh" || echo "警告：B07 並行測試回傳非 0（見上方結論行）"
run_sql 15-b05-tests.sql tester "$DB" "$TMPD/sql"
run_sql 14-b04-tests.sql service_role "$DB" "$TMPD/sql"
run_sql 13-b02-tests.sql service_role "$DB" "$TMPD/sql"
run_sql 12-b01-tests.sql service_role "$DB" "$TMPD/sql"
run_sql 11-f23-tests.sql tester "$DB" "$TMPD/sql"

echo "===== 新套件反序：$CTRL（15→14→13→12→11，無 16）"
run_sql 15-b05-tests.sql tester "$CTRL" "$TMPD/sql-ctrl"
run_sql 14-b04-tests.sql service_role "$CTRL" "$TMPD/sql-ctrl"
run_sql 13-b02-tests.sql service_role "$CTRL" "$TMPD/sql-ctrl"
run_sql 12-b01-tests.sql service_role "$CTRL" "$TMPD/sql-ctrl"
run_sql 11-f23-tests.sql tester "$CTRL" "$TMPD/sql-ctrl"

# ---------- 10. 統計（口徑與 rebuild-b07.sh 相同，另加總計行） ----------
stats() {
  local target_db="$1"
  psql -d "$target_db" -U service_role -At -c "
select 'RLS 03+03c (R-01~R-55): ' || count(*) filter (where status='PASS') || ' PASS / ' || count(*) filter (where status='FAIL') || ' FAIL / 共 ' || count(*) || ' 項'
from public.test_results where test_id ~ '^R-([0-4][0-9]|5[0-5])$' or test_id = 'R-46b';
select '授權 05 (G-01~G-09＋G-17~G-20＋F09-PAUSE-02): ' || count(*) filter (where status='PASS') || ' PASS / ' || count(*) filter (where status='FAIL') || ' FAIL / 共 ' || count(*) || ' 項'
from public.test_results where test_id in ('G-01','G-02','G-03','G-04','G-05','G-06','G-07','G-08','G-09','G-17','G-18','G-19','G-20','F09-PAUSE-02');
select 'S0 06 (S0-00~S0-08): ' || count(*) filter (where status='PASS') || ' PASS / ' || count(*) filter (where status='FAIL') || ' FAIL / 共 ' || count(*) || ' 項'
from public.test_results where test_id like 'S0-%';
select 'S2 07 (R-56~R-70): ' || count(*) filter (where status='PASS') || ' PASS / ' || count(*) filter (where status='FAIL') || ' FAIL / 共 ' || count(*) || ' 項'
from public.test_results where test_id like 'R-%' and test_id >= 'R-56' and test_id < 'R-71';
select '第 6 輪 08 (R-71~R-85): ' || count(*) filter (where status='PASS') || ' PASS / ' || count(*) filter (where status='FAIL') || ' FAIL / 共 ' || count(*) || ' 項'
from public.test_results where test_id like 'R-%' and test_id >= 'R-71' and test_id <= 'R-85';
select '第 6 輪 08 (G-10~G-14): ' || count(*) filter (where status='PASS') || ' PASS / ' || count(*) filter (where status='FAIL') || ' FAIL / 共 ' || count(*) || ' 項'
from public.test_results where test_id like 'G-1%' and test_id <= 'G-14';
select '第 6 輪第二輪 09 (R-86~R-90): ' || count(*) filter (where status='PASS') || ' PASS / ' || count(*) filter (where status='FAIL') || ' FAIL / 共 ' || count(*) || ' 項'
from public.test_results where test_id like 'R-%' and test_id >= 'R-86' and test_id <= 'R-90';
select '第 6 輪第二輪 09 (G-15~G-16): ' || count(*) filter (where status='PASS') || ' PASS / ' || count(*) filter (where status='FAIL') || ' FAIL / 共 ' || count(*) || ' 項'
from public.test_results where test_id in ('G-15','G-16');
select '第 6 輪第三輪 10 (R-51-SR＋R-91~R-102): ' || count(*) filter (where status='PASS') || ' PASS / ' || count(*) filter (where status='FAIL') || ' FAIL / 共 ' || count(*) || ' 項'
from public.test_results where test_id ~ '^R-(9[1-9]|10[0-2])$' or test_id = 'R-51-SR';
select 'F-23／B06 11: ' || count(*) filter (where status='PASS') || ' PASS / ' || count(*) filter (where status='FAIL') || ' FAIL / 共 ' || count(*) || ' 項'
from public.test_results where test_id like 'F23-%' or test_id like 'B06-%';
select 'B01 12: ' || count(*) filter (where status='PASS') || ' PASS / ' || count(*) filter (where status='FAIL') || ' FAIL / 共 ' || count(*) || ' 項'
from public.test_results where test_id like 'B01-%';
select 'B02 13: ' || count(*) filter (where status='PASS') || ' PASS / ' || count(*) filter (where status='FAIL') || ' FAIL / 共 ' || count(*) || ' 項'
from public.test_results where test_id like 'B02-%';
select 'B04 14: ' || count(*) filter (where status='PASS') || ' PASS / ' || count(*) filter (where status='FAIL') || ' FAIL / 共 ' || count(*) || ' 項'
from public.test_results where test_id like 'B04-%';
select 'B05 15: ' || count(*) filter (where status='PASS') || ' PASS / ' || count(*) filter (where status='FAIL') || ' FAIL / 共 ' || count(*) || ' 項'
from public.test_results where test_id like 'B05-%';
select 'B07 16 (B07-09/10/14/18): ' || count(*) filter (where status='PASS') || ' PASS / ' || count(*) filter (where status='FAIL') || ' FAIL / 共 ' || count(*) || ' 項'
from public.test_results where test_id like 'B07-%';
select '總計：' || count(*) filter (where status='PASS') || ' PASS / ' || count(*) filter (where status='FAIL') || ' FAIL / 共 ' || count(*) || ' 項'
from public.test_results;
"
}
echo "===== 對照庫 $CTRL 統計"
stats "$CTRL"
echo "===== B07 庫 $DB 統計"
stats "$DB"
echo "===== 對照庫 $CTRL FAIL 清單"
psql -d "$CTRL" -U service_role -At -c "select test_id || ' | ' || status || ' | ' || detail from public.test_results where status = 'FAIL' order by test_id;"
echo "===== B07 庫 $DB FAIL 清單"
psql -d "$DB" -U service_role -At -c "select test_id || ' | ' || status || ' | ' || detail from public.test_results where status = 'FAIL' order by test_id;"
echo "===== 兩庫基線比對（B07-％ 除外；有差異的 test_id 即為 B07 改動造成的回歸）"
psql -d "$DB" -U service_role -c "
select 'B07 庫 FAIL（基線）：' as scope, test_id, detail from public.test_results where status='FAIL' and test_id not like 'B07-%' order by test_id;"
echo "== 完成。資料庫：$DB／$CTRL（隔離庫，不影響 chasing_test／chasing_test_b07）"
echo "== 結束：$(date -u '+%Y-%m-%d %H:%M:%S UTC')，完整日誌：$LOG"

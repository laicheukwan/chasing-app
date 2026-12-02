#!/bin/bash
# CHASING V0.2 階段 B — Final QA 完整回歸（B-FINAL-01＋B-FINAL-02，2026-12-03）
# 由 dbtest/stage-b/final-rebuild.sh 複製，僅改輸出路徑與順序選項；
# 原檔與階段 B 證據（final-rebuild.log、final-object-counts.txt、
# b02-race-*.log）一律不動。本腳本的日誌、副本、物件計數全部寫入
# dbtest/stage-b/finalqa/；b02-race 用 finalqa/b02-race.sh 副本
# （日誌亦寫 finalqa，不覆蓋 stage-b 的 b02-race-*.log）。
# 用法：
#   bash dbtest/stage-b/finalqa/finalqa-rebuild.sh <run-name> [--db-only]
#   ORDER=swapped bash ... <run-name>   # 新套件改跑 13→12→11（反序驗證）
#   ORDER=standard（預設）：基線先，11→12→13→b02-race→14→b04→15→16
# 資料庫：chasing_test_final（並行庫 chasing_test_final_conc），每次重建。
# 前置：PostgreSQL 17 叢集已在執行（/var/lib/postgresql/testdata，
# port 5433，socket /tmp）；角色 tester／service_role／anon／
# authenticated 已存在。本機 socket 走 trust 認證，不用密碼、不碰遠端。
set -u
export PGHOST=/tmp PGPORT=5433
export PATH="/usr/lib/postgresql/17/bin:$PATH"

D="$(cd "$(dirname "$0")/../.." && pwd)"
SB="$D/stage-b"
QA="$SB/finalqa"
RUN_NAME="${1:-finalqa-run}"
RUN="$QA/final-run"
DB=chasing_test_final
CONC_DB=chasing_test_final_conc
LOG="$QA/$RUN_NAME.log"
DB_ONLY=0
ORDER="${ORDER:-standard}"
[ "${2:-}" = "--db-only" ] && DB_ONLY=1

exec > >(tee "$LOG") 2>&1
echo "== Final QA 完整回歸：run=$RUN_NAME，order=$ORDER"
echo "== 開始：$(date -u '+%Y-%m-%d %H:%M:%S UTC')，庫 $DB"
echo "== PostgreSQL 客戶端：$(psql --version)"
echo "== PostgreSQL 伺服器：$(psql -d postgres -U postgres -At -c 'select version();')"
echo "== 分支 HEAD（git ls-remote）：$(git ls-remote https://github.com/laicheukwan/chasing-app.git v0.2-accounts-sync | awk '{print $1}')"
echo "== migration SHA（git hash-object）："
for m in "$D"/../supabase/migrations/*.sql; do echo "   $(basename "$m"): $(git hash-object "$m")"; done
echo "== 測試檔 SHA（git hash-object）："
for f in 13-b02-tests.sql 11-f23-tests.sql 12-b01-tests.sql; do echo "   $f: $(git hash-object "$D/$f")"; done

# ---------- 0. 測試檔／建庫檔副本（佔位符單次 sed，原檔不動） ----------
# 00-setup.sql 與 02b-fixtures.sql 內也有 \c chasing_test，須先換名再跑；
# 其餘檔案在第 5 節一次複製。
mkdir -p "$RUN"
sed -e 's/chasing_test_b07/__FINALDB__/g' \
    -e 's/chasing_test_f23/__FINALDB__/g' \
    -e 's/chasing_test_b01/__FINALDB__/g' \
    -e 's/chasing_test_b02/__FINALDB__/g' \
    -e 's/chasing_test_b04/__FINALDB__/g' \
    -e 's/chasing_test/__FINALDB__/g' \
    -e 's/__FINALDB__/chasing_test_final/g' \
    "$D/00-setup.sql" > "$RUN/00-setup.sql"
sed -e 's/chasing_test_b07/__FINALDB__/g' \
    -e 's/chasing_test_f23/__FINALDB__/g' \
    -e 's/chasing_test_b01/__FINALDB__/g' \
    -e 's/chasing_test_b02/__FINALDB__/g' \
    -e 's/chasing_test_b04/__FINALDB__/g' \
    -e 's/chasing_test/__FINALDB__/g' \
    -e 's/__FINALDB__/chasing_test_final/g' \
    "$D/02b-fixtures.sql" > "$RUN/02b-fixtures.sql"
echo "== 建庫檔副本完成：$RUN/00-setup.sql、$RUN/02b-fixtures.sql"

# ---------- 1. 建庫 ----------
psql -v ON_ERROR_STOP=1 -d postgres -U postgres \
  -c "drop database if exists $DB;" \
  -c "create database $DB;" \
  -c "alter database $DB owner to service_role;"
echo "== 資料庫 $DB 已重建（owner：service_role）"

# ---------- 2. stub → migrations 0001–0012 → 授權 ----------
psql -v ON_ERROR_STOP=1 -d $DB -U service_role -f "$RUN/00-setup.sql"
for m in "$D"/../supabase/migrations/*.sql; do
  echo "== 套用 $(basename "$m")"
  psql -v ON_ERROR_STOP=1 -d $DB -U service_role -f "$m"
done
psql -v ON_ERROR_STOP=1 -d $DB -U service_role -f "$D/00b-grants.sql"

# ---------- 3. 物件計數（00b 之後、02a 之前） ----------
echo "== 物件計數（migration 0001–0012，尚未建 test_results）"
psql -d $DB -U service_role -At -c "
select 'public 表：' || count(*) from pg_tables where schemaname = 'public';
select 'public 表（RLS 已啟用）：' || count(*) from pg_tables where schemaname = 'public' and rowsecurity;
select 'public 政策：' || count(*) from pg_policies where schemaname = 'public';
select 'storage.objects 政策：' || count(*) from pg_policies where schemaname = 'storage' and tablename = 'objects';
select 'public 觸發器：' || count(*) from information_schema.triggers where trigger_schema = 'public';
select 'auth.users 觸發器：' || count(*) from information_schema.triggers where event_object_schema = 'auth' and event_object_table = 'users';
select 'public 函數：' || count(*) from pg_proc p join pg_namespace n on n.oid = p.pronamespace where n.nspname = 'public';
select 'public 索引：' || count(*) from pg_indexes where schemaname = 'public';
select 'public 外鍵：' || count(*) from pg_constraint c join pg_class t on t.oid = c.conrelid join pg_namespace n on n.oid = t.relnamespace where n.nspname = 'public' and c.contype = 'f';
select 'SECURITY DEFINER 函數：' || count(*) from pg_proc p join pg_namespace n on n.oid = p.pronamespace where n.nspname = 'public' and p.prosecdef;
select 'SECURITY DEFINER 清單：' || string_agg(p.proname, ',' order by p.proname) from pg_proc p join pg_namespace n on n.oid = p.pronamespace where n.nspname = 'public' and p.prosecdef;
select 'public 表清單：' || string_agg(tablename, ',' order by tablename) from pg_tables where schemaname = 'public';
select 'public 政策清單（表：政策）：' || string_agg(tablename || ':' || policyname, ',' order by tablename, policyname) from pg_policies where schemaname = 'public';
select 'public 觸發器清單：' || string_agg(trigger_name, ',' order by trigger_name) from information_schema.triggers where trigger_schema = 'public';
" | tee "$QA/$RUN_NAME-object-counts.txt"

# ---------- 4. 使用者＋夾具 ----------
psql -v ON_ERROR_STOP=1 -d $DB -U service_role -f "$D/02a-users.sql"
psql -v ON_ERROR_STOP=1 -d $DB -U service_role -f "$RUN/02b-fixtures.sql"
psql -v ON_ERROR_STOP=1 -d $DB -U service_role -f "$D/03b-storage-admin.sql"
echo "== 夾具完成"

if [ "$DB_ONLY" = "1" ]; then
  echo "== --db-only：跳過測試套件"
  echo "== 結束：$(date -u '+%Y-%m-%d %H:%M:%S UTC')"
  exit 0
fi

# ---------- 5. 測試檔副本（佔位符單次 sed，原檔不動） ----------
mkdir -p "$RUN"
for f in 03-rls-tests.sql 03c-admin-check.sql 05-grant-check.sql 06-s0-tests.sql \
         07-s2-tests.sql 08-round6-tests.sql 09-round6b-tests.sql 10-round6c-tests.sql \
         11-f23-tests.sql 12-b01-tests.sql 13-b02-tests.sql 14-b04-tests.sql \
         15-b05-tests.sql 16-b07-tests.sql; do
  sed -e 's/chasing_test_b07/__FINALDB__/g' \
      -e 's/chasing_test_f23/__FINALDB__/g' \
      -e 's/chasing_test_b01/__FINALDB__/g' \
      -e 's/chasing_test_b02/__FINALDB__/g' \
      -e 's/chasing_test_b04/__FINALDB__/g' \
      -e 's/chasing_test/__FINALDB__/g' \
      -e 's/__FINALDB__/chasing_test_final/g' \
      "$D/$f" > "$RUN/$f"
done
sed -e 's/chasing_test_b07/__FINALDB__/g' \
    -e 's/chasing_test/__FINALDB__/g' \
    -e 's/__FINALDB__/chasing_test_final/g' \
    "$D/04-concurrency.sh" > "$RUN/04-concurrency.sh"
sed -e 's/chasing_test_b07/__FINALDB__/g' \
    -e 's/chasing_test/__FINALDB__/g' \
    -e 's/__FINALDB__/chasing_test_final/g' \
    "$D/16-b07-concurrency.sh" > "$RUN/16-b07-concurrency.sh"
echo "== 副本完成：$RUN（核對無殘留舊庫名）"
grep -rn "chasing_test_b07\|chasing_test_f23\|chasing_test_b01\|chasing_test_b02\|chasing_test_b04" "$RUN" && { echo "錯誤：副本仍有舊庫名"; exit 1; }
grep -c "chasing_test_final" "$RUN"/*.sql "$RUN"/*.sh | sed 's/^/  /'
echo "== 副本核對通過（無舊庫名；chasing_test_final 出現次數見上）"

run_sql() { # $1 檔名 $2 身份
  echo "== 跑 $1（$2）"
  psql -v ON_ERROR_STOP=1 -d $DB -U "$2" -f "$RUN/$1" || echo "警告：$1 回傳非 0（見上方；test_results 內仍有逐項紀錄）"
}

# ---------- 6. 基線套件先 ----------
run_sql 03-rls-tests.sql tester
run_sql 03c-admin-check.sql service_role
run_sql 05-grant-check.sql service_role
run_sql 06-s0-tests.sql service_role
run_sql 07-s2-tests.sql tester
run_sql 08-round6-tests.sql tester
run_sql 09-round6b-tests.sql tester
run_sql 10-round6c-tests.sql tester
echo "== 跑 04-concurrency.sh（S1 並行）"
bash "$RUN/04-concurrency.sh" || echo "警告：04-concurrency.sh 回傳非 0（見上方結論行）"

# ---------- 7. 新套件 ----------
# ORDER=swapped：新套件反序 13→12→11（b02-race 緊跟 13 之後），
# 驗證 13 不依賴 12／11 先跑（B-FINAL-01 夾具隔離）。
if [ "$ORDER" = "swapped" ]; then
  run_sql 13-b02-tests.sql service_role
  echo "== 跑 b02-race.sh（B02-08 並行）"
  bash "$QA/b02-race.sh" "$DB" || echo "警告：b02-race.sh 回傳非 0（見上方）"
  run_sql 12-b01-tests.sql service_role
  run_sql 11-f23-tests.sql tester
else
  run_sql 11-f23-tests.sql tester
  run_sql 12-b01-tests.sql service_role
  run_sql 13-b02-tests.sql service_role
  echo "== 跑 b02-race.sh（B02-08 並行）"
  bash "$QA/b02-race.sh" "$DB" || echo "警告：b02-race.sh 回傳非 0（見上方）"
fi
run_sql 14-b04-tests.sql service_role
echo "== 跑 b04-concurrency.sh（B04-PAR-01／02，獨立庫 $CONC_DB，0001–0008＋0011）"
B04_CONC_DB="$CONC_DB" bash "$SB/b04-concurrency.sh" || echo "警告：b04-concurrency.sh 回傳非 0（見上方）"
run_sql 15-b05-tests.sql tester
run_sql 16-b07-tests.sql service_role
echo "== 跑 16-b07-concurrency.sh（B07-PAR-01 並行）"
bash "$RUN/16-b07-concurrency.sh" || echo "警告：16-b07-concurrency.sh 回傳非 0（見上方結論行）"

# ---------- 8. 統計 ----------
echo "== 各套件統計（test_results，庫 $DB）"
psql -d $DB -U service_role -At -c "
select 'RLS 03+03c (R-01~R-55): ' || count(*) filter (where status='PASS') || ' PASS / ' || count(*) filter (where status='FAIL') || ' FAIL / 共 ' || count(*) || ' 項' from public.test_results where test_id ~ '^R-([0-4][0-9]|5[0-5])$' or test_id = 'R-46b';
select '授權 05 (G-01~G-09): ' || count(*) filter (where status='PASS') || ' PASS / ' || count(*) filter (where status='FAIL') || ' FAIL / 共 ' || count(*) || ' 項' from public.test_results where test_id like 'G-%' and test_id < 'G-10';
select 'S0 06 (S0-00~S0-08): ' || count(*) filter (where status='PASS') || ' PASS / ' || count(*) filter (where status='FAIL') || ' FAIL / 共 ' || count(*) || ' 項' from public.test_results where test_id like 'S0-%';
select 'S2 07 (R-56~R-70): ' || count(*) filter (where status='PASS') || ' PASS / ' || count(*) filter (where status='FAIL') || ' FAIL / 共 ' || count(*) || ' 項' from public.test_results where test_id like 'R-%' and test_id >= 'R-56' and test_id < 'R-71';
select '第 6 輪 08 (R-71~R-85): ' || count(*) filter (where status='PASS') || ' PASS / ' || count(*) filter (where status='FAIL') || ' FAIL / 共 ' || count(*) || ' 項' from public.test_results where test_id like 'R-%' and test_id >= 'R-71' and test_id <= 'R-85';
select '第 6 輪 08 (G-10~G-14): ' || count(*) filter (where status='PASS') || ' PASS / ' || count(*) filter (where status='FAIL') || ' FAIL / 共 ' || count(*) || ' 項' from public.test_results where test_id like 'G-1%' and test_id <= 'G-14';
select '第 6 輪第二輪 09 (R-86~R-90): ' || count(*) filter (where status='PASS') || ' PASS / ' || count(*) filter (where status='FAIL') || ' FAIL / 共 ' || count(*) || ' 項' from public.test_results where test_id like 'R-%' and test_id >= 'R-86' and test_id <= 'R-90';
select '第 6 輪第二輪 09 (G-15~G-16): ' || count(*) filter (where status='PASS') || ' PASS / ' || count(*) filter (where status='FAIL') || ' FAIL / 共 ' || count(*) || ' 項' from public.test_results where test_id like 'G-1%' and test_id >= 'G-15';
select '第 6 輪第三輪 10 (R-91~R-102): ' || count(*) filter (where status='PASS') || ' PASS / ' || count(*) filter (where status='FAIL') || ' FAIL / 共 ' || count(*) || ' 項' from public.test_results where test_id ~ '^R-(9[1-9]|10[0-2])$';
select 'F-23 11 (F23-*): ' || count(*) filter (where status='PASS') || ' PASS / ' || count(*) filter (where status='FAIL') || ' FAIL / 共 ' || count(*) || ' 項' from public.test_results where test_id like 'F23-%';
select 'B06 11 (B06-*): ' || count(*) filter (where status='PASS') || ' PASS / ' || count(*) filter (where status='FAIL') || ' FAIL / 共 ' || count(*) || ' 項' from public.test_results where test_id like 'B06-%';
select 'B01 12 (B01-*): ' || count(*) filter (where status='PASS') || ' PASS / ' || count(*) filter (where status='FAIL') || ' FAIL / 共 ' || count(*) || ' 項' from public.test_results where test_id like 'B01-%';
select 'B02 13 (B02-*): ' || count(*) filter (where status='PASS') || ' PASS / ' || count(*) filter (where status='FAIL') || ' FAIL / 共 ' || count(*) || ' 項' from public.test_results where test_id like 'B02-%';
select 'B04 14 (B04-*): ' || count(*) filter (where status='PASS') || ' PASS / ' || count(*) filter (where status='FAIL') || ' FAIL / 共 ' || count(*) || ' 項' from public.test_results where test_id like 'B04-%';
select 'B05 15 (B05-*): ' || count(*) filter (where status='PASS') || ' PASS / ' || count(*) filter (where status='FAIL') || ' FAIL / 共 ' || count(*) || ' 項' from public.test_results where test_id like 'B05-%';
select 'B07 16 (B07-*): ' || count(*) filter (where status='PASS') || ' PASS / ' || count(*) filter (where status='FAIL') || ' FAIL / 共 ' || count(*) || ' 項' from public.test_results where test_id like 'B07-%';
select '總計：' || count(*) filter (where status='PASS') || ' PASS / ' || count(*) filter (where status='FAIL') || ' FAIL / 共 ' || count(*) || ' 項' from public.test_results;
"
echo "== FAIL 清單（test_results）"
psql -d $DB -U service_role -At -c "select test_id || ' | ' || status || ' | ' || detail from public.test_results where status = 'FAIL' order by test_id;"
echo "== B04 並行結果（獨立庫 $CONC_DB）"
psql -d $CONC_DB -U service_role -At -c "select test_id || ' | ' || status || ' | ' || detail from public.test_results where test_id like 'B04-PAR-%' order by test_id;" 2>/dev/null || echo "（並行庫無紀錄，見上方 b04-concurrency.sh 輸出）"
echo "== 結束：$(date -u '+%Y-%m-%d %H:%M:%S UTC')，完整日誌：$LOG"

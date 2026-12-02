#!/bin/bash
# CHASING V0.2 本地測試庫重建（PostgreSQL 16，port 5433，socket /tmp）
# 依序：建庫 → stub schema → migrations 0001–0006（＋0007 授權）→ 授權 → 使用者 → fixtures → RLS 測試
# 用法：bash rebuild.sh（結束時印出 test_results 全表）
set -e
export PGHOST=/tmp PGPORT=5433
D="$(cd "$(dirname "$0")" && pwd)"
psql -v ON_ERROR_STOP=1 -d postgres -U postgres -c "drop database if exists chasing_test;" -c "create database chasing_test;" -c "alter database chasing_test owner to service_role;"
# Supabase API 角色替身（須超級使用者建角色；service_role 無權）
psql -v ON_ERROR_STOP=1 -d chasing_test -U postgres -c "do \$\$ begin if not exists (select 1 from pg_roles where rolname = 'anon') then create role anon login nosuperuser nocreatedb nocreaterole; end if; if not exists (select 1 from pg_roles where rolname = 'authenticated') then create role authenticated login nosuperuser nocreatedb nocreaterole; end if; end \$\$;"
psql -v ON_ERROR_STOP=1 -d chasing_test -U service_role -f "$D/00-setup.sql"
for m in "$D"/../supabase/migrations/*.sql; do
  echo "== 套用 $(basename "$m")"
  psql -v ON_ERROR_STOP=1 -d chasing_test -U service_role -f "$m"
done
psql -v ON_ERROR_STOP=1 -d chasing_test -U service_role -f "$D/00b-grants.sql"
psql -v ON_ERROR_STOP=1 -d chasing_test -U service_role -f "$D/02a-users.sql"
psql -v ON_ERROR_STOP=1 -d chasing_test -U service_role -f "$D/02b-fixtures.sql"
psql -v ON_ERROR_STOP=1 -d chasing_test -U service_role -f "$D/03b-storage-admin.sql"
psql -v ON_ERROR_STOP=1 -d chasing_test -U tester -f "$D/03-rls-tests.sql"
psql -v ON_ERROR_STOP=1 -d chasing_test -U service_role -f "$D/03c-admin-check.sql"
psql -v ON_ERROR_STOP=1 -d chasing_test -U service_role -f "$D/05-grant-check.sql"
echo "== 測試結果"
psql -d chasing_test -U service_role -c "select test_id, status, detail from public.test_results order by test_id;"

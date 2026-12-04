-- CHASING V0.2 階段 B — SEC-09 情境測試：17-sec09-context-tests.sql
-- 對應設計 sec09/02（任務 2：standalone 上限 K＝2、版本化重新關聯、
-- 過渡別名表、canonical 等價鍵歸併、改指封口、唯讀稽核視圖）。
-- 執行方式：先以 rebuild-sec09.sh 建 chasing_sec09（0001–0014＋夾具＋基線＋16），
-- 再以 service_role 跑本檔：
--   PGHOST=/tmp PGPORT=5433 psql -d chasing_sec09 -U service_role -f 17-sec09-context-tests.sql
-- 並行測試另見 17-sec09-concurrency.sh（PAR-06～08）。
-- 測試帳號：U20=20202020-2020-4202-8202-020202020202／
-- U21=21212121-2121-4212-8212-121212121212／U22=23232323-2323-4232-8232-323232323232；
-- U23=24242424-2424-4242-8242-242424242424／U24=25252525-2525-4252-8252-252525252525／
-- U25=26262626-2626-4262-8262-262626262626（14ae～14ag 專用，見下）。
-- 一律用新對（U20→U21 等），不用 U6／U7——U6 在 14 系列已用 14／15 條
-- 對話額度，撞 15 條總上限（見 16 號檔頭）。
-- 發起人成功建立數預算（15／日）：U20＝14u 2＋14v 2＋14w 2＋14z 2＋14ac 1＝9；
-- U21＝14x 1＋14aa 2＝3；U22＝14y 1＋14ab 2＋14ad-setup 1＝4（14ad 本體由
-- service_role 建立，不計入任何發起人額度）；U23＝14ae 2＋14af 1＋14ag 2＝5；
-- U25＝14af 1＋14ag 1＝2。皆低於 15。
-- 每項測試一個或多個 DO 區塊，結果寫入 public.test_results（PASS／FAIL＋說明）。
-- 注意：本檔以 \c 切換 tester／service_role；資料庫名寫死 chasing_sec09
--（本任務的隔離庫）。情境鍵 test-ctx-15x／16x 皆為本檔專用。

\c chasing_sec09 service_role

-- ---------- 測試帳號 U20／U21／U22（service_role 直接寫入；handle_new_user 自動建 profiles） ----------
insert into auth.users (id, email) values
  ('20202020-2020-4202-8202-020202020202', 'u20@test.local'),
  ('21212121-2121-4212-8212-121212121212', 'u21@test.local'),
  ('23232323-2323-4232-8232-323232323232', 'u22@test.local'),
  ('24242424-2424-4242-8242-242424242424', 'u23@test.local'),
  ('25252525-2525-4252-8252-252525252525', 'u24@test.local'),
  ('26262626-2626-4262-8262-262626262626', 'u25@test.local')
on conflict (id) do nothing;

-- ---------- 夾具帖子（published，created_at 為昨日，不佔作者今日額度） ----------
-- 01–03：14u（未連結帖 ×3）；04–05：14v（跨作者未連結帖 ×2）；
-- 06：14w（test-ctx-15w）；07–08：14x（有對話／無對話）；
-- 09：14y（test-ctx-15y-a）；10–11：14z（test-ctx-15z-a／b）；
-- 12：14aa（未連結，補填用）；13：14ab（test-ctx-15ab，斷開用）；
-- 14：14ac（test-ctx-15ac）；15–16：14ad（test-ctx-15ad-old ×2）；
-- 17–18：14ae（test-ctx-15ae-a ×2）；19–20：14af（test-ctx-15af-a ×2）；
-- 21–23：14ag（test-ctx-15ag-a ×3）。
insert into public.posts (id, author_id, kind, title, body, status, created_at, event_id) values
  ('aaaaaaaa-1601-4000-8000-000000000001', '21212121-2121-4212-8212-121212121212', 'free', '14u 帖 1', '內文', 'published', now() - interval '1 day', null),
  ('aaaaaaaa-1602-4000-8000-000000000002', '21212121-2121-4212-8212-121212121212', 'free', '14u 帖 2', '內文', 'published', now() - interval '1 day', null),
  ('aaaaaaaa-1603-4000-8000-000000000003', '21212121-2121-4212-8212-121212121212', 'free', '14u 帖 3', '內文', 'published', now() - interval '1 day', null),
  ('aaaaaaaa-1604-4000-8000-000000000004', '21212121-2121-4212-8212-121212121212', 'free', '14v 帖 1', '內文', 'published', now() - interval '1 day', null),
  ('aaaaaaaa-1605-4000-8000-000000000005', '20202020-2020-4202-8202-020202020202', 'free', '14v 帖 2', '內文', 'published', now() - interval '1 day', null),
-- 註：1605 作者為 U20（非 U22），使 14v 可以 U22 為同一發起人就兩位作者
-- （U21／U20）的未連結帖各建 1 條；若 1605 作者為 U22，發起人 U22 即與
-- 帖主相同，無法發起。14u 已用 (U20,U21) 對佔滿 K=2，故 14v 不用 U20。
  ('aaaaaaaa-1606-4000-8000-000000000006', '21212121-2121-4212-8212-121212121212', 'free', '14w 帖', '內文', 'published', now() - interval '1 day', 'test-ctx-15w'),
  ('aaaaaaaa-1607-4000-8000-000000000007', '20202020-2020-4202-8202-020202020202', 'free', '14x 帖 1（有對話）', '內文', 'published', now() - interval '1 day', 'test-ctx-15x-a'),
  ('aaaaaaaa-1608-4000-8000-000000000008', '20202020-2020-4202-8202-020202020202', 'free', '14x 帖 2（無對話）', '內文', 'published', now() - interval '1 day', 'test-ctx-15x-b'),
  ('aaaaaaaa-1609-4000-8000-000000000009', '21212121-2121-4212-8212-121212121212', 'free', '14y 帖', '內文', 'published', now() - interval '1 day', 'test-ctx-15y-a'),
  ('aaaaaaaa-1610-4000-8000-000000000010', '21212121-2121-4212-8212-121212121212', 'free', '14z 帖 1', '內文', 'published', now() - interval '1 day', 'test-ctx-15z-a'),
  ('aaaaaaaa-1611-4000-8000-000000000011', '21212121-2121-4212-8212-121212121212', 'free', '14z 帖 2', '內文', 'published', now() - interval '1 day', 'test-ctx-15z-b'),
  ('aaaaaaaa-1612-4000-8000-000000000012', '23232323-2323-4232-8232-323232323232', 'free', '14aa 帖（未連結）', '內文', 'published', now() - interval '1 day', null),
  ('aaaaaaaa-1613-4000-8000-000000000013', '21212121-2121-4212-8212-121212121212', 'free', '14ab 帖', '內文', 'published', now() - interval '1 day', 'test-ctx-15ab'),
  ('aaaaaaaa-1614-4000-8000-000000000014', '21212121-2121-4212-8212-121212121212', 'free', '14ac 帖', '內文', 'published', now() - interval '1 day', 'test-ctx-15ac'),
  ('aaaaaaaa-1615-4000-8000-000000000015', '23232323-2323-4232-8232-323232323232', 'free', '14ad 帖（別名）', '內文', 'published', now() - interval '1 day', 'test-ctx-15ad-old'),
  ('aaaaaaaa-1616-4000-8000-000000000016', '21212121-2121-4212-8212-121212121212', 'free', '14ad 設局帖', '內文', 'published', now() - interval '1 day', 'test-ctx-15ad-old'),
  ('aaaaaaaa-1620-4000-8000-000000000020', '25252525-2525-4252-8252-252525252525', 'free', '14ae 帖 1', '內文', 'published', now() - interval '1 day', 'test-ctx-15ae-a'),
  ('aaaaaaaa-1621-4000-8000-000000000021', '25252525-2525-4252-8252-252525252525', 'free', '14ae 帖 2', '內文', 'published', now() - interval '1 day', 'test-ctx-15ae-a'),
  ('aaaaaaaa-1622-4000-8000-000000000022', '25252525-2525-4252-8252-252525252525', 'free', '14af 帖 1', '內文', 'published', now() - interval '1 day', 'test-ctx-15af-a'),
  ('aaaaaaaa-1623-4000-8000-000000000023', '25252525-2525-4252-8252-252525252525', 'free', '14af 帖 2', '內文', 'published', now() - interval '1 day', 'test-ctx-15af-a'),
  ('aaaaaaaa-1624-4000-8000-000000000024', '25252525-2525-4252-8252-252525252525', 'free', '14ag 帖 1', '內文', 'published', now() - interval '1 day', 'test-ctx-15ag-a'),
  ('aaaaaaaa-1625-4000-8000-000000000025', '25252525-2525-4252-8252-252525252525', 'free', '14ag 帖 2', '內文', 'published', now() - interval '1 day', 'test-ctx-15ag-a'),
  ('aaaaaaaa-1626-4000-8000-000000000026', '25252525-2525-4252-8252-252525252525', 'free', '14ag 帖 3（未動別名帖）', '內文', 'published', now() - interval '1 day', 'test-ctx-15ag-a')
on conflict (id) do nothing;

-- ---------- B07-14u：standalone 每對每日上限 K＝2——第 1、2 條放行，第 3 條 [F14_CTX_STANDALONE_DAILY] ----------
\c chasing_sec09 tester
do $$
declare k1 text; k2 text;
begin
  perform set_config('app.current_user', '20202020-2020-4202-8202-020202020202', false);
  insert into public.conversations (id, post_id, initiator_id, owner_id)
  values ('bbbbbbbb-1601-4000-8000-000000000001', 'aaaaaaaa-1601-4000-8000-000000000001',
          '20202020-2020-4202-8202-020202020202', '21212121-2121-4212-8212-121212121212');
  insert into public.conversations (id, post_id, initiator_id, owner_id)
  values ('bbbbbbbb-1602-4000-8000-000000000002', 'aaaaaaaa-1602-4000-8000-000000000002',
          '20202020-2020-4202-8202-020202020202', '21212121-2121-4212-8212-121212121212');
  select context_key into k1 from public.conversations where id = 'bbbbbbbb-1601-4000-8000-000000000001';
  select context_key into k2 from public.conversations where id = 'bbbbbbbb-1602-4000-8000-000000000002';
  if k1 <> 'standalone:aaaaaaaa-1601-4000-8000-000000000001' or k2 <> 'standalone:aaaaaaaa-1602-4000-8000-000000000002' then
    insert into public.test_results values ('B07-14u','FAIL','前兩條情境鍵為 '||coalesce(k1,'NULL')||'／'||coalesce(k2,'NULL'));
    return;
  end if;
  begin
    insert into public.conversations (id, post_id, initiator_id, owner_id)
    values ('bbbbbbbb-1603-4000-8000-000000000003', 'aaaaaaaa-1603-4000-8000-000000000003',
            '20202020-2020-4202-8202-020202020202', '21212121-2121-4212-8212-121212121212');
    insert into public.test_results values ('B07-14u','FAIL','第 3 條 standalone 對話竟寫入成功（應為每對每日上限）');
    return;
  exception when others then
    if sqlerrm not like '%[F14_CTX_STANDALONE_DAILY]%' then
      insert into public.test_results values ('B07-14u','FAIL','第 3 條被拒但不是 standalone 日上限：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  insert into public.test_results values ('B07-14u','PASS','standalone 每對每日上限 K＝2：第 1、2 條放行（各為獨立 standalone 鍵），第 3 條被 [F14_CTX_STANDALONE_DAILY] 拒絕');
exception when others then
  insert into public.test_results values ('B07-14u','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B07-14v：跨作者抄襲為已知殘留——同發起人就兩位作者的未連結帖各建 1 條，兩條皆放行；稽核信號查詢 ≥2 列 ----------
\c chasing_sec09 tester
do $$
declare n int; k1 text; k2 text;
begin
  perform set_config('app.current_user', '23232323-2323-4232-8232-323232323232', false);
  insert into public.conversations (id, post_id, initiator_id, owner_id)
  values ('bbbbbbbb-1604-4000-8000-000000000004', 'aaaaaaaa-1604-4000-8000-000000000004',
          '23232323-2323-4232-8232-323232323232', '21212121-2121-4212-8212-121212121212');
  insert into public.conversations (id, post_id, initiator_id, owner_id)
  values ('bbbbbbbb-1605-4000-8000-000000000005', 'aaaaaaaa-1605-4000-8000-000000000005',
          '23232323-2323-4232-8232-323232323232', '20202020-2020-4202-8202-020202020202');
  select context_key into k1 from public.conversations where id = 'bbbbbbbb-1604-4000-8000-000000000004';
  select context_key into k2 from public.conversations where id = 'bbbbbbbb-1605-4000-8000-000000000005';
  -- Q-05 信號：同發起人當日 standalone 對話數（跨作者合計）。
  select count(*) into n from public.conversations
  where initiator_id = '23232323-2323-4232-8232-323232323232'
    and context_key like 'standalone:%'
    and created_at >= (date_trunc('day', now() AT TIME ZONE 'UTC') AT TIME ZONE 'UTC');
  if k1 = 'standalone:aaaaaaaa-1604-4000-8000-000000000004'
    and k2 = 'standalone:aaaaaaaa-1605-4000-8000-000000000005' and n >= 2 then
    insert into public.test_results values ('B07-14v','PASS','跨作者抄襲為已知殘留（D-3）：同發起人就兩位作者的未連結帖各建 1 條，兩條皆放行；Q-05 信號查詢當日 standalone 計數='||n||'（≥2，可供月度稽核發現）');
  else
    insert into public.test_results values ('B07-14v','FAIL','情境鍵／信號計數為 '||coalesce(k1,'NULL')||'／'||coalesce(k2,'NULL')||'／'||n);
  end if;
exception when others then
  insert into public.test_results values ('B07-14v','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B07-14w：版本化改寫＋別名歸併——同日 [F14_CTX_DAILY]、別名列＋稽核列、次日放行鍵 evt:B ----------
\c chasing_sec09 tester
do $$
declare k text;
begin
  perform set_config('app.current_user', '20202020-2020-4202-8202-020202020202', false);
  insert into public.conversations (id, post_id, initiator_id, owner_id)
  values ('bbbbbbbb-1606-4000-8000-000000000006', 'aaaaaaaa-1606-4000-8000-000000000006',
          '20202020-2020-4202-8202-020202020202', '21212121-2121-4212-8212-121212121212');
  select context_key into k from public.conversations where id = 'bbbbbbbb-1606-4000-8000-000000000006';
  if k <> 'evt:test-ctx-15w' then
    insert into public.test_results values ('B07-14w','FAIL','首條情境鍵為 '||coalesce(k, 'NULL')||'，預期 evt:test-ctx-15w');
    return;
  end if;
  update public.conversations set status = 'closed' where id = 'bbbbbbbb-1606-4000-8000-000000000006';
exception when others then
  insert into public.test_results values ('B07-14w','FAIL','意外錯誤：'||sqlerrm);
end $$;
\c chasing_sec09 service_role
do $$
declare n int; v_alias int; v_ret text;
begin
  select count(*) into n from public.test_results where test_id = 'B07-14w' and status = 'FAIL';
  if n > 0 then return; end if;
  select public.relink_post_event('aaaaaaaa-1606-4000-8000-000000000006', 'test-ctx-15w-b', 'B07-14w 測試：活動改名') into v_ret;
  select count(*) into v_alias from public.event_context_aliases
  where alias_event_id = 'test-ctx-15w' and canonical_event_id = 'test-ctx-15w-b';
  if v_alias <> 1 then
    insert into public.test_results values ('B07-14w','FAIL','別名列缺失（test-ctx-15w → test-ctx-15w-b）：'||v_alias||' 筆');
    return;
  end if;
exception when others then
  insert into public.test_results values ('B07-14w','FAIL','意外錯誤：'||sqlerrm);
end $$;
\c chasing_sec09 tester
do $$
declare n int;
begin
  select count(*) into n from public.test_results where test_id = 'B07-14w' and status = 'FAIL';
  if n > 0 then return; end if;
  perform set_config('app.current_user', '20202020-2020-4202-8202-020202020202', false);
  -- 同日重申請 → [F14_CTX_DAILY]（舊鍵屬新 canonical 的等價鍵集合）。
  begin
    insert into public.conversations (id, post_id, initiator_id, owner_id)
    values ('bbbbbbbb-1607-4000-8000-000000000007', 'aaaaaaaa-1606-4000-8000-000000000006',
            '20202020-2020-4202-8202-020202020202', '21212121-2121-4212-8212-121212121212');
    insert into public.test_results values ('B07-14w','FAIL','改寫後同日重申請竟寫入成功（應為情境日上限）');
    return;
  exception when others then
    if sqlerrm not like '%[F14_CTX_DAILY]%' then
      insert into public.test_results values ('B07-14w','FAIL','同日重申請被拒但不是情境日上限：'||left(sqlerrm, 80));
      return;
    end if;
  end;
exception when others then
  insert into public.test_results values ('B07-14w','FAIL','意外錯誤：'||sqlerrm);
end $$;
\c chasing_sec09 service_role
do $$
declare n int;
begin
  select count(*) into n from public.test_results where test_id = 'B07-14w' and status = 'FAIL';
  if n > 0 then return; end if;
  update public.conversations set created_at = now() - interval '1 day'
  where id = 'bbbbbbbb-1606-4000-8000-000000000006';
exception when others then
  insert into public.test_results values ('B07-14w','FAIL','移動舊對話 created_at 失敗：'||sqlerrm);
end $$;
\c chasing_sec09 tester
do $$
declare n int; k text;
begin
  select count(*) into n from public.test_results where test_id = 'B07-14w' and status = 'FAIL';
  if n > 0 then return; end if;
  perform set_config('app.current_user', '20202020-2020-4202-8202-020202020202', false);
  insert into public.conversations (id, post_id, initiator_id, owner_id)
  values ('bbbbbbbb-1607-4000-8000-000000000007', 'aaaaaaaa-1606-4000-8000-000000000006',
          '20202020-2020-4202-8202-020202020202', '21212121-2121-4212-8212-121212121212');
  select context_key into k from public.conversations where id = 'bbbbbbbb-1607-4000-8000-000000000007';
  if k = 'evt:test-ctx-15w-b' then insert into public.test_results values ('B07-14w','PASS','版本化改寫＋別名歸併：relink 成功（別名列 test-ctx-15w → test-ctx-15w-b）；同日重申請被 [F14_CTX_DAILY] 拒絕；舊對話移為昨日後重申請放行、鍵為 canonical evt:test-ctx-15w-b');
  else insert into public.test_results values ('B07-14w','FAIL','次日重申請情境鍵為 '||coalesce(k, 'NULL')||'，預期 evt:test-ctx-15w-b'); end if;
exception when others then
  insert into public.test_results values ('B07-14w','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B07-14x：直接改寫禁令——有對話 → [F14_CTX_RELINK] 值不變無稽核列；無對話 → 放行 ----------
\c chasing_sec09 tester
do $$
declare k text;
begin
  perform set_config('app.current_user', '21212121-2121-4212-8212-121212121212', false);
  insert into public.conversations (id, post_id, initiator_id, owner_id)
  values ('bbbbbbbb-1608-4000-8000-000000000008', 'aaaaaaaa-1607-4000-8000-000000000007',
          '21212121-2121-4212-8212-121212121212', '20202020-2020-4202-8202-020202020202');
  select context_key into k from public.conversations where id = 'bbbbbbbb-1608-4000-8000-000000000008';
  if k <> 'evt:test-ctx-15x-a' then
    insert into public.test_results values ('B07-14x','FAIL','情境鍵為 '||coalesce(k, 'NULL')||'，預期 evt:test-ctx-15x-a');
    return;
  end if;
exception when others then
  insert into public.test_results values ('B07-14x','FAIL','意外錯誤：'||sqlerrm);
end $$;
\c chasing_sec09 service_role
do $$
declare n int; v_ev text; v_audit int;
begin
  select count(*) into n from public.test_results where test_id = 'B07-14x' and status = 'FAIL';
  if n > 0 then return; end if;
  -- (a) 有對話的帖子直接改寫 → [F14_CTX_RELINK]，值不變、無稽核列。
  begin
    update public.posts set event_id = 'test-ctx-15x-c' where id = 'aaaaaaaa-1607-4000-8000-000000000007';
    insert into public.test_results values ('B07-14x','FAIL','有對話帖子直接改 event_id 竟成功');
    return;
  exception when others then
    if sqlerrm not like '%[F14_CTX_RELINK]%' then
      insert into public.test_results values ('B07-14x','FAIL','有對話改寫被拒但不是版本化禁令：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  select event_id into v_ev from public.posts where id = 'aaaaaaaa-1607-4000-8000-000000000007';
  select count(*) into v_audit from public.audit_log
  where target_type = 'posts' and target_id = 'aaaaaaaa-1607-4000-8000-000000000007'
    and action like 'post.event_link.changed%';
  if v_ev <> 'test-ctx-15x-a' or v_audit <> 0 then
    insert into public.test_results values ('B07-14x','FAIL','被拒後 event_id='||coalesce(v_ev,'NULL')||'／稽核列='||v_audit||'（預期 test-ctx-15x-a／0）');
    return;
  end if;
  -- (b) 無對話的帖子直接改寫 → 放行（初次連結），值已改、稽核列 1 筆。
  update public.posts set event_id = 'test-ctx-15x-c' where id = 'aaaaaaaa-1608-4000-8000-000000000008';
  select event_id into v_ev from public.posts where id = 'aaaaaaaa-1608-4000-8000-000000000008';
  select count(*) into v_audit from public.audit_log
  where target_type = 'posts' and target_id = 'aaaaaaaa-1608-4000-8000-000000000008'
    and action like 'post.event_link.changed: test-ctx-15x-b -> test-ctx-15x-c%';
  if v_ev = 'test-ctx-15x-c' and v_audit = 1 then
    insert into public.test_results values ('B07-14x','PASS','直接改寫禁令：有對話帖子直接改 event_id 被 [F14_CTX_RELINK] 拒絕（值不變、無稽核列）；無對話帖子直接改寫放行（初次連結），值已改、稽核列 1 筆');
  else
    insert into public.test_results values ('B07-14x','FAIL','無對話改寫後 event_id='||coalesce(v_ev,'NULL')||'／稽核列='||v_audit||'（預期 test-ctx-15x-c／1）');
  end if;
exception when others then
  insert into public.test_results values ('B07-14x','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B07-14y：別名鏈 A→B→C 解析為 C；成環 C→A 被拒 ----------
\c chasing_sec09 tester
do $$
declare k text;
begin
  perform set_config('app.current_user', '23232323-2323-4232-8232-323232323232', false);
  insert into public.conversations (id, post_id, initiator_id, owner_id)
  values ('bbbbbbbb-1609-4000-8000-000000000009', 'aaaaaaaa-1609-4000-8000-000000000009',
          '23232323-2323-4232-8232-323232323232', '21212121-2121-4212-8212-121212121212');
  select context_key into k from public.conversations where id = 'bbbbbbbb-1609-4000-8000-000000000009';
  if k <> 'evt:test-ctx-15y-a' then
    insert into public.test_results values ('B07-14y','FAIL','情境鍵為 '||coalesce(k, 'NULL')||'，預期 evt:test-ctx-15y-a');
    return;
  end if;
  update public.conversations set status = 'closed' where id = 'bbbbbbbb-1609-4000-8000-000000000009';
exception when others then
  insert into public.test_results values ('B07-14y','FAIL','意外錯誤：'||sqlerrm);
end $$;
\c chasing_sec09 service_role
do $$
declare n int; v_canon text;
begin
  select count(*) into n from public.test_results where test_id = 'B07-14y' and status = 'FAIL';
  if n > 0 then return; end if;
  perform public.relink_post_event('aaaaaaaa-1609-4000-8000-000000000009', 'test-ctx-15y-b', 'B07-14y 測試：A→B');
  perform public.relink_post_event('aaaaaaaa-1609-4000-8000-000000000009', 'test-ctx-15y-c', 'B07-14y 測試：B→C');
  select public.resolve_event_canonical('test-ctx-15y-a') into v_canon;
  if v_canon <> 'test-ctx-15y-c' then
    insert into public.test_results values ('B07-14y','FAIL','別名鏈 A→B→C 解析為 '||coalesce(v_canon, 'NULL')||'，預期 test-ctx-15y-c');
    return;
  end if;
  -- 成環 C→A：新值 A 沿鏈解析回指舊值 C，應拒絕。
  begin
    perform public.relink_post_event('aaaaaaaa-1609-4000-8000-000000000009', 'test-ctx-15y-a', 'B07-14y 測試：C→A 成環');
    insert into public.test_results values ('B07-14y','FAIL','成環重連 C→A 竟成功');
    return;
  exception when others then
    if sqlerrm not like '%成環%' then
      insert into public.test_results values ('B07-14y','FAIL','成環重連被拒但訊息不符：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  select event_id into v_canon from public.posts where id = 'aaaaaaaa-1609-4000-8000-000000000009';
  if v_canon = 'test-ctx-15y-c' then
    insert into public.test_results values ('B07-14y','PASS','別名鏈 A→B→C 解析為 C；成環 C→A 被拒（fail-closed），event_id 維持 test-ctx-15y-c');
  else
    insert into public.test_results values ('B07-14y','FAIL','成環拒絕後 event_id 為 '||coalesce(v_canon, 'NULL'));
  end if;
exception when others then
  insert into public.test_results values ('B07-14y','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B07-14z：跨帖合併歸併——帖 2 的活動 B 合併入 A 後，同日重申請 [F14_CTX_DAILY]、次日放行鍵 evt:A ----------
\c chasing_sec09 tester
do $$
declare k text;
begin
  perform set_config('app.current_user', '20202020-2020-4202-8202-020202020202', false);
  insert into public.conversations (id, post_id, initiator_id, owner_id)
  values ('bbbbbbbb-1610-4000-8000-000000000010', 'aaaaaaaa-1610-4000-8000-000000000010',
          '20202020-2020-4202-8202-020202020202', '21212121-2121-4212-8212-121212121212');
  select context_key into k from public.conversations where id = 'bbbbbbbb-1610-4000-8000-000000000010';
  if k <> 'evt:test-ctx-15z-a' then
    insert into public.test_results values ('B07-14z','FAIL','首條情境鍵為 '||coalesce(k, 'NULL')||'，預期 evt:test-ctx-15z-a');
    return;
  end if;
  update public.conversations set status = 'closed' where id = 'bbbbbbbb-1610-4000-8000-000000000010';
exception when others then
  insert into public.test_results values ('B07-14z','FAIL','意外錯誤：'||sqlerrm);
end $$;
\c chasing_sec09 tester
do $$
declare n int;
begin
  select count(*) into n from public.test_results where test_id = 'B07-14z' and status = 'FAIL';
  if n > 0 then return; end if;
  -- 帖 2 尚無對話：先由 U20→U22 在帖 2 建一條對話（當日、已關閉），
  -- 再由 service_role relink——直接改寫（無對話）雖放行、但不寫別名列，
  -- 歸併不成立，故須先有對話才走版本化程序。
  perform set_config('app.current_user', '20202020-2020-4202-8202-020202020202', false);
  insert into public.conversations (id, post_id, initiator_id, owner_id)
  values ('bbbbbbbb-1611-4000-8000-000000000011', 'aaaaaaaa-1611-4000-8000-000000000011',
          '20202020-2020-4202-8202-020202020202', '21212121-2121-4212-8212-121212121212');
  update public.conversations set status = 'closed' where id = 'bbbbbbbb-1611-4000-8000-000000000011';
exception when others then
  insert into public.test_results values ('B07-14z','FAIL','意外錯誤：'||sqlerrm);
end $$;
\c chasing_sec09 service_role
do $$
declare n int; v_alias int;
begin
  select count(*) into n from public.test_results where test_id = 'B07-14z' and status = 'FAIL';
  if n > 0 then return; end if;
  perform public.relink_post_event('aaaaaaaa-1611-4000-8000-000000000011', 'test-ctx-15z-a', 'B07-14z 測試：跨帖合併 B→A');
  select count(*) into v_alias from public.event_context_aliases
  where alias_event_id = 'test-ctx-15z-b' and canonical_event_id = 'test-ctx-15z-a';
  if v_alias <> 1 then
    insert into public.test_results values ('B07-14z','FAIL','別名列缺失（test-ctx-15z-b → test-ctx-15z-a）：'||v_alias||' 筆');
    return;
  end if;
exception when others then
  insert into public.test_results values ('B07-14z','FAIL','意外錯誤：'||sqlerrm);
end $$;
\c chasing_sec09 tester
do $$
declare n int;
begin
  select count(*) into n from public.test_results where test_id = 'B07-14z' and status = 'FAIL';
  if n > 0 then return; end if;
  perform set_config('app.current_user', '20202020-2020-4202-8202-020202020202', false);
  -- 帖 2 同日重申請 → [F14_CTX_DAILY]（帖 1 的舊對話鍵屬同一 canonical
  -- 的等價鍵集合，當日已計 1 條）。owner 須為帖作者 U21（帖 1611 作者）。
  begin
    insert into public.conversations (post_id, initiator_id, owner_id)
    values ('aaaaaaaa-1611-4000-8000-000000000011', '20202020-2020-4202-8202-020202020202', '21212121-2121-4212-8212-121212121212');
    insert into public.test_results values ('B07-14z','FAIL','合併後同日重申請竟寫入成功（應為情境日上限）');
    return;
  exception when others then
    if sqlerrm not like '%[F14_CTX_DAILY]%' then
      insert into public.test_results values ('B07-14z','FAIL','同日重申請被拒但不是情境日上限：'||left(sqlerrm, 80));
      return;
    end if;
  end;
exception when others then
  insert into public.test_results values ('B07-14z','FAIL','意外錯誤：'||sqlerrm);
end $$;
\c chasing_sec09 service_role
do $$
declare n int;
begin
  select count(*) into n from public.test_results where test_id = 'B07-14z' and status = 'FAIL';
  if n > 0 then return; end if;
  update public.conversations set created_at = now() - interval '1 day'
  where id in ('bbbbbbbb-1610-4000-8000-000000000010', 'bbbbbbbb-1611-4000-8000-000000000011');
exception when others then
  insert into public.test_results values ('B07-14z','FAIL','移動舊對話 created_at 失敗：'||sqlerrm);
end $$;
\c chasing_sec09 tester
do $$
declare n int; k text;
begin
  select count(*) into n from public.test_results where test_id = 'B07-14z' and status = 'FAIL';
  if n > 0 then return; end if;
  perform set_config('app.current_user', '20202020-2020-4202-8202-020202020202', false);
  insert into public.conversations (id, post_id, initiator_id, owner_id)
  values ('bbbbbbbb-1612-4000-8000-000000000012', 'aaaaaaaa-1611-4000-8000-000000000011',
          '20202020-2020-4202-8202-020202020202', '21212121-2121-4212-8212-121212121212');
  select context_key into k from public.conversations where id = 'bbbbbbbb-1612-4000-8000-000000000012';
  if k = 'evt:test-ctx-15z-a' then insert into public.test_results values ('B07-14z','PASS','跨帖合併歸併：relink B→A 成功（別名列 test-ctx-15z-b → test-ctx-15z-a）；同日重申請被 [F14_CTX_DAILY] 拒絕；舊對話移為昨日後重申請放行、鍵為 canonical evt:test-ctx-15z-a');
  else insert into public.test_results values ('B07-14z','FAIL','次日重申請情境鍵為 '||coalesce(k, 'NULL')||'，預期 evt:test-ctx-15z-a'); end if;
exception when others then
  insert into public.test_results values ('B07-14z','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B07-14aa：補填 NULL→evt——relink 補連結後同日 [F14_CTX_DAILY]（跨家族）、次日放行 ----------
\c chasing_sec09 tester
do $$
declare k text;
begin
  perform set_config('app.current_user', '21212121-2121-4212-8212-121212121212', false);
  insert into public.conversations (id, post_id, initiator_id, owner_id)
  values ('bbbbbbbb-1613-4000-8000-000000000013', 'aaaaaaaa-1612-4000-8000-000000000012',
          '21212121-2121-4212-8212-121212121212', '23232323-2323-4232-8232-323232323232');
  select context_key into k from public.conversations where id = 'bbbbbbbb-1613-4000-8000-000000000013';
  if k <> 'standalone:aaaaaaaa-1612-4000-8000-000000000012' then
    insert into public.test_results values ('B07-14aa','FAIL','首條情境鍵為 '||coalesce(k, 'NULL')||'，預期 standalone 鍵');
    return;
  end if;
  update public.conversations set status = 'closed' where id = 'bbbbbbbb-1613-4000-8000-000000000013';
exception when others then
  insert into public.test_results values ('B07-14aa','FAIL','意外錯誤：'||sqlerrm);
end $$;
\c chasing_sec09 service_role
do $$
declare n int; v_ev text; v_alias int;
begin
  select count(*) into n from public.test_results where test_id = 'B07-14aa' and status = 'FAIL';
  if n > 0 then return; end if;
  -- 補填：舊值 NULL → relink 不寫別名列（無舊身份可歸併），直接改寫放行。
  perform public.relink_post_event('aaaaaaaa-1612-4000-8000-000000000012', 'test-ctx-15aa', 'B07-14aa 測試：補填活動連結');
  select event_id into v_ev from public.posts where id = 'aaaaaaaa-1612-4000-8000-000000000012';
  select count(*) into v_alias from public.event_context_aliases where alias_event_id = 'test-ctx-15aa';
  if v_ev <> 'test-ctx-15aa' or v_alias <> 0 then
    insert into public.test_results values ('B07-14aa','FAIL','補填後 event_id='||coalesce(v_ev,'NULL')||'／別名列='||v_alias||'（預期 test-ctx-15aa／0）');
    return;
  end if;
exception when others then
  insert into public.test_results values ('B07-14aa','FAIL','意外錯誤：'||sqlerrm);
end $$;
\c chasing_sec09 tester
do $$
declare n int;
begin
  select count(*) into n from public.test_results where test_id = 'B07-14aa' and status = 'FAIL';
  if n > 0 then return; end if;
  perform set_config('app.current_user', '21212121-2121-4212-8212-121212121212', false);
  -- 同日重申請 → [F14_CTX_DAILY]（跨家族：舊 standalone 鍵不在新等價鍵集合內）。
  begin
    insert into public.conversations (id, post_id, initiator_id, owner_id)
    values ('bbbbbbbb-1614-4000-8000-000000000014', 'aaaaaaaa-1612-4000-8000-000000000012',
            '21212121-2121-4212-8212-121212121212', '23232323-2323-4232-8232-323232323232');
    insert into public.test_results values ('B07-14aa','FAIL','補填後同日重申請竟寫入成功（應為情境日上限）');
    return;
  exception when others then
    if sqlerrm not like '%[F14_CTX_DAILY]%' then
      insert into public.test_results values ('B07-14aa','FAIL','同日重申請被拒但不是情境日上限：'||left(sqlerrm, 80));
      return;
    end if;
  end;
exception when others then
  insert into public.test_results values ('B07-14aa','FAIL','意外錯誤：'||sqlerrm);
end $$;
\c chasing_sec09 service_role
do $$
declare n int;
begin
  select count(*) into n from public.test_results where test_id = 'B07-14aa' and status = 'FAIL';
  if n > 0 then return; end if;
  update public.conversations set created_at = now() - interval '1 day'
  where id = 'bbbbbbbb-1613-4000-8000-000000000013';
exception when others then
  insert into public.test_results values ('B07-14aa','FAIL','移動舊對話 created_at 失敗：'||sqlerrm);
end $$;
\c chasing_sec09 tester
do $$
declare n int; k text;
begin
  select count(*) into n from public.test_results where test_id = 'B07-14aa' and status = 'FAIL';
  if n > 0 then return; end if;
  perform set_config('app.current_user', '21212121-2121-4212-8212-121212121212', false);
  insert into public.conversations (id, post_id, initiator_id, owner_id)
  values ('bbbbbbbb-1614-4000-8000-000000000014', 'aaaaaaaa-1612-4000-8000-000000000012',
          '21212121-2121-4212-8212-121212121212', '23232323-2323-4232-8232-323232323232');
  select context_key into k from public.conversations where id = 'bbbbbbbb-1614-4000-8000-000000000014';
  if k = 'evt:test-ctx-15aa' then insert into public.test_results values ('B07-14aa','PASS','補填 NULL→evt：relink 補連結成功（不寫別名列）；同日重申請被 [F14_CTX_DAILY] 拒絕（跨家族）；舊對話移為昨日後重申請放行、鍵為 evt:test-ctx-15aa');
  else insert into public.test_results values ('B07-14aa','FAIL','次日重申請情境鍵為 '||coalesce(k, 'NULL')||'，預期 evt:test-ctx-15aa'); end if;
exception when others then
  insert into public.test_results values ('B07-14aa','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B07-14ab：斷開 evt→NULL——relink 斷開後同日 [F14_CTX_DAILY]（跨家族）、次日放行 standalone 鍵 ----------
\c chasing_sec09 tester
do $$
declare k text;
begin
  perform set_config('app.current_user', '23232323-2323-4232-8232-323232323232', false);
  insert into public.conversations (id, post_id, initiator_id, owner_id)
  values ('bbbbbbbb-1615-4000-8000-000000000015', 'aaaaaaaa-1613-4000-8000-000000000013',
          '23232323-2323-4232-8232-323232323232', '21212121-2121-4212-8212-121212121212');
  select context_key into k from public.conversations where id = 'bbbbbbbb-1615-4000-8000-000000000015';
  if k <> 'evt:test-ctx-15ab' then
    insert into public.test_results values ('B07-14ab','FAIL','首條情境鍵為 '||coalesce(k, 'NULL')||'，預期 evt:test-ctx-15ab');
    return;
  end if;
  update public.conversations set status = 'closed' where id = 'bbbbbbbb-1615-4000-8000-000000000015';
exception when others then
  insert into public.test_results values ('B07-14ab','FAIL','意外錯誤：'||sqlerrm);
end $$;
\c chasing_sec09 service_role
do $$
declare n int; v_ev text;
begin
  select count(*) into n from public.test_results where test_id = 'B07-14ab' and status = 'FAIL';
  if n > 0 then return; end if;
  -- 斷開：新值 NULL → relink 不寫別名列，直接改寫放行。
  perform public.relink_post_event('aaaaaaaa-1613-4000-8000-000000000013', null, 'B07-14ab 測試：斷開活動連結');
  select event_id into v_ev from public.posts where id = 'aaaaaaaa-1613-4000-8000-000000000013';
  if v_ev is not null then
    insert into public.test_results values ('B07-14ab','FAIL','斷開後 event_id 為 '||coalesce(v_ev, 'NULL')||'，預期 NULL');
    return;
  end if;
exception when others then
  insert into public.test_results values ('B07-14ab','FAIL','意外錯誤：'||sqlerrm);
end $$;
\c chasing_sec09 tester
do $$
declare n int;
begin
  select count(*) into n from public.test_results where test_id = 'B07-14ab' and status = 'FAIL';
  if n > 0 then return; end if;
  perform set_config('app.current_user', '23232323-2323-4232-8232-323232323232', false);
  -- 同日重申請 → [F14_CTX_DAILY]（跨家族：舊 evt 鍵不在新 standalone 等價鍵集合內）。
  begin
    insert into public.conversations (id, post_id, initiator_id, owner_id)
    values ('bbbbbbbb-1616-4000-8000-000000000016', 'aaaaaaaa-1613-4000-8000-000000000013',
            '23232323-2323-4232-8232-323232323232', '21212121-2121-4212-8212-121212121212');
    insert into public.test_results values ('B07-14ab','FAIL','斷開後同日重申請竟寫入成功（應為情境日上限）');
    return;
  exception when others then
    if sqlerrm not like '%[F14_CTX_DAILY]%' then
      insert into public.test_results values ('B07-14ab','FAIL','同日重申請被拒但不是情境日上限：'||left(sqlerrm, 80));
      return;
    end if;
  end;
exception when others then
  insert into public.test_results values ('B07-14ab','FAIL','意外錯誤：'||sqlerrm);
end $$;
\c chasing_sec09 service_role
do $$
declare n int;
begin
  select count(*) into n from public.test_results where test_id = 'B07-14ab' and status = 'FAIL';
  if n > 0 then return; end if;
  update public.conversations set created_at = now() - interval '1 day'
  where id = 'bbbbbbbb-1615-4000-8000-000000000015';
exception when others then
  insert into public.test_results values ('B07-14ab','FAIL','移動舊對話 created_at 失敗：'||sqlerrm);
end $$;
\c chasing_sec09 tester
do $$
declare n int; k text;
begin
  select count(*) into n from public.test_results where test_id = 'B07-14ab' and status = 'FAIL';
  if n > 0 then return; end if;
  perform set_config('app.current_user', '23232323-2323-4232-8232-323232323232', false);
  insert into public.conversations (id, post_id, initiator_id, owner_id)
  values ('bbbbbbbb-1616-4000-8000-000000000016', 'aaaaaaaa-1613-4000-8000-000000000013',
          '23232323-2323-4232-8232-323232323232', '21212121-2121-4212-8212-121212121212');
  select context_key into k from public.conversations where id = 'bbbbbbbb-1616-4000-8000-000000000016';
  if k = 'standalone:aaaaaaaa-1613-4000-8000-000000000013' then insert into public.test_results values ('B07-14ab','PASS','斷開 evt→NULL：relink 斷開成功（不寫別名列）；同日重申請被 [F14_CTX_DAILY] 拒絕（跨家族）；舊對話移為昨日後重申請放行、鍵為 standalone 鍵');
  else insert into public.test_results values ('B07-14ab','FAIL','次日重申請情境鍵為 '||coalesce(k, 'NULL')||'，預期 standalone 鍵'); end if;
exception when others then
  insert into public.test_results values ('B07-14ab','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B07-14ac：改指封口——post_id／initiator_id／owner_id／created_by_role 改動皆 [F14_CTX_TAMPER]；匿名化置 NULL 允許；視圖 0 列 ----------
\c chasing_sec09 tester
do $$
declare k text; v_post uuid; v_init uuid; v_owner uuid; v_role text;
begin
  perform set_config('app.current_user', '20202020-2020-4202-8202-020202020202', false);
  insert into public.conversations (id, post_id, initiator_id, owner_id)
  values ('bbbbbbbb-1617-4000-8000-000000000017', 'aaaaaaaa-1614-4000-8000-000000000014',
          '20202020-2020-4202-8202-020202020202', '21212121-2121-4212-8212-121212121212');
  select context_key into k from public.conversations where id = 'bbbbbbbb-1617-4000-8000-000000000017';
  if k <> 'evt:test-ctx-15ac' then
    insert into public.test_results values ('B07-14ac','FAIL','情境鍵為 '||coalesce(k, 'NULL')||'，預期 evt:test-ctx-15ac');
    return;
  end if;
  -- (a) 改 post_id → 拒絕。
  begin
    update public.conversations set post_id = 'aaaaaaaa-1613-4000-8000-000000000013' where id = 'bbbbbbbb-1617-4000-8000-000000000017';
    insert into public.test_results values ('B07-14ac','FAIL','改 post_id 竟成功');
    return;
  exception when others then
    if sqlerrm not like '%[F14_CTX_TAMPER]%' then
      insert into public.test_results values ('B07-14ac','FAIL','改 post_id 被拒但不是偽造：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  -- (b) 改 initiator_id 為另一使用者 → 拒絕。
  begin
    update public.conversations set initiator_id = '23232323-2323-4232-8232-323232323232' where id = 'bbbbbbbb-1617-4000-8000-000000000017';
    insert into public.test_results values ('B07-14ac','FAIL','改 initiator_id 竟成功');
    return;
  exception when others then
    if sqlerrm not like '%[F14_CTX_TAMPER]%' then
      insert into public.test_results values ('B07-14ac','FAIL','改 initiator_id 被拒但不是偽造：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  -- (c) 改 owner_id 為另一使用者 → 拒絕。
  begin
    update public.conversations set owner_id = '23232323-2323-4232-8232-323232323232' where id = 'bbbbbbbb-1617-4000-8000-000000000017';
    insert into public.test_results values ('B07-14ac','FAIL','改 owner_id 竟成功');
    return;
  exception when others then
    if sqlerrm not like '%[F14_CTX_TAMPER]%' then
      insert into public.test_results values ('B07-14ac','FAIL','改 owner_id 被拒但不是偽造：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  -- (d) 改 created_by_role → 拒絕（任何角色皆不得改動）。
  begin
    update public.conversations set created_by_role = 'service_role' where id = 'bbbbbbbb-1617-4000-8000-000000000017';
    insert into public.test_results values ('B07-14ac','FAIL','改 created_by_role 竟成功');
    return;
  exception when others then
    if sqlerrm not like '%[F14_CTX_TAMPER]%' then
      insert into public.test_results values ('B07-14ac','FAIL','改 created_by_role 被拒但不是偽造：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  select post_id, initiator_id, owner_id, created_by_role into v_post, v_init, v_owner, v_role
  from public.conversations where id = 'bbbbbbbb-1617-4000-8000-000000000017';
  if v_post <> 'aaaaaaaa-1614-4000-8000-000000000014'
    or v_init <> '20202020-2020-4202-8202-020202020202'
    or v_owner <> '21212121-2121-4212-8212-121212121212'
    or v_role <> 'authenticated' then
    insert into public.test_results values ('B07-14ac','FAIL','拒絕後關聯欄位被改動：post='||v_post||'／init='||v_init||'／owner='||v_owner||'／role='||v_role);
    return;
  end if;
exception when others then
  insert into public.test_results values ('B07-14ac','FAIL','意外錯誤：'||sqlerrm);
end $$;
\c chasing_sec09 service_role
do $$
declare n int; v_owner uuid; v_anom int;
begin
  select count(*) into n from public.test_results where test_id = 'B07-14ac' and status = 'FAIL';
  if n > 0 then return; end if;
  -- (e) D-CORR-01 例外：service_role 把 owner_id 置 NULL（匿名化路徑）允許。
  update public.conversations set owner_id = null where id = 'bbbbbbbb-1617-4000-8000-000000000017';
  select owner_id into v_owner from public.conversations where id = 'bbbbbbbb-1617-4000-8000-000000000017';
  if v_owner is not null then
    insert into public.test_results values ('B07-14ac','FAIL','service_role 置 owner_id 為 NULL 後仍為 '||v_owner);
    return;
  end if;
  -- (f) 視圖一致性：異常列應為 0。
  select count(*) into v_anom from public.v_context_key_audit where anomaly is not null;
  if v_anom = 0 then
    insert into public.test_results values ('B07-14ac','PASS','改指封口：post_id／initiator_id／owner_id 改為非 NULL 新值與 created_by_role 改動皆被 [F14_CTX_TAMPER] 拒絕（值不變）；service_role 匿名化置 NULL 允許；v_context_key_audit 異常列 0 筆');
  else
    insert into public.test_results values ('B07-14ac','FAIL','v_context_key_audit 異常列 '||v_anom||' 筆，預期 0');
  end if;
exception when others then
  insert into public.test_results values ('B07-14ac','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B07-14ad：service_role 派生 canonical 化——別名帖的新對話鍵為 canonical evt:B ----------
\c chasing_sec09 tester
do $$
declare k text;
begin
  -- 設局：U22→U21 在 16 號帖（event test-ctx-15ad-old）建一條對話後關閉。
  perform set_config('app.current_user', '23232323-2323-4232-8232-323232323232', false);
  insert into public.conversations (id, post_id, initiator_id, owner_id)
  values ('bbbbbbbb-1618-4000-8000-000000000018', 'aaaaaaaa-1616-4000-8000-000000000016',
          '23232323-2323-4232-8232-323232323232', '21212121-2121-4212-8212-121212121212');
  select context_key into k from public.conversations where id = 'bbbbbbbb-1618-4000-8000-000000000018';
  if k <> 'evt:test-ctx-15ad-old' then
    insert into public.test_results values ('B07-14ad','FAIL','設局對話情境鍵為 '||coalesce(k, 'NULL')||'，預期 evt:test-ctx-15ad-old');
    return;
  end if;
  update public.conversations set status = 'closed' where id = 'bbbbbbbb-1618-4000-8000-000000000018';
exception when others then
  insert into public.test_results values ('B07-14ad','FAIL','意外錯誤：'||sqlerrm);
end $$;
\c chasing_sec09 service_role
do $$
declare n int; k text; v_role text; v_audit int;
begin
  select count(*) into n from public.test_results where test_id = 'B07-14ad' and status = 'FAIL';
  if n > 0 then return; end if;
  -- 設局 relink：16 號帖 old→new，寫入別名列 test-ctx-15ad-old → test-ctx-15ad-new。
  perform public.relink_post_event('aaaaaaaa-1616-4000-8000-000000000016', 'test-ctx-15ad-new', 'B07-14ad 測試：設局別名');
  -- service_role 在 15 號帖（event 仍為 test-ctx-15ad-old，別名）新建對話：
  -- 派生須 canonical 化為 evt:test-ctx-15ad-new，且寫豁免稽核列。
  insert into public.conversations (id, post_id, initiator_id, owner_id)
  values ('bbbbbbbb-1619-4000-8000-000000000019', 'aaaaaaaa-1615-4000-8000-000000000015',
          '20202020-2020-4202-8202-020202020202', '23232323-2323-4232-8232-323232323232');
  select context_key, created_by_role into k, v_role from public.conversations where id = 'bbbbbbbb-1619-4000-8000-000000000019';
  select count(*) into v_audit from public.audit_log
  where action = 'conversation.create.service_role' and target_id = 'bbbbbbbb-1619-4000-8000-000000000019';
  if k = 'evt:test-ctx-15ad-new' and v_role = 'service_role' and v_audit = 1 then
    insert into public.test_results values ('B07-14ad','PASS','service_role 派生 canonical 化：別名帖的新對話鍵為 canonical evt:test-ctx-15ad-new（非別名 evt:test-ctx-15ad-old），created_by_role=service_role，豁免稽核列 1 筆');
  else
    insert into public.test_results values ('B07-14ad','FAIL','情境鍵／角色／稽核列為 '||coalesce(k,'NULL')||'／'||coalesce(v_role,'NULL')||'／'||v_audit||'（預期 evt:test-ctx-15ad-new／service_role／1）');
  end if;
exception when others then
  insert into public.test_results values ('B07-14ad','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B07-14ae：二次 relink 別名鏈傳遞（D-REV-SEC09-01，審查探針原樣）——
--   P1 A→B 後，無對話的 P2 A→C 仍須補寫 (B→C)，跨帖同日第 2 條拒絕 ----------
--   探針原樣：P2 在 relink 時沒有對話（C2 與 C1 同對同情境同日，建 C2 時即被
--   未結束檢查拒絕），故 (A→C) 列是被 v_has_conv 門檻跳過、而非被 PK 衝突
--   丟棄；canonical 列須不以本帖有無對話為條件，否則探針仍重現拆分。
\c chasing_sec09 tester
do $$
declare k text;
begin
  perform set_config('app.current_user', '24242424-2424-4242-8242-242424242424', false);
  insert into public.conversations (id, post_id, initiator_id, owner_id)
  values ('bbbbbbbb-1620-4000-8000-000000000020', 'aaaaaaaa-1620-4000-8000-000000000020',
          '24242424-2424-4242-8242-242424242424', '25252525-2525-4252-8252-252525252525');
  select context_key into k from public.conversations where id = 'bbbbbbbb-1620-4000-8000-000000000020';
  if k <> 'evt:test-ctx-15ae-a' then
    insert into public.test_results values ('B07-14ae','FAIL','首條情境鍵為 '||coalesce(k, 'NULL')||'，預期 evt:test-ctx-15ae-a');
    return;
  end if;
  update public.conversations set status = 'closed' where id = 'bbbbbbbb-1620-4000-8000-000000000020';
exception when others then
  insert into public.test_results values ('B07-14ae','FAIL','意外錯誤：'||sqlerrm);
end $$;
\c chasing_sec09 service_role
do $$
declare n int; v_canon text; v_keys text[];
begin
  select count(*) into n from public.test_results where test_id = 'B07-14ae' and status = 'FAIL';
  if n > 0 then return; end if;
  perform public.relink_post_event('aaaaaaaa-1620-4000-8000-000000000020', 'test-ctx-15ae-b', 'B07-14ae 測試：P1 A→B');
  select count(*) into n from public.event_context_aliases
  where alias_event_id = 'test-ctx-15ae-a' and canonical_event_id = 'test-ctx-15ae-b';
  if n <> 1 then
    insert into public.test_results values ('B07-14ae','FAIL','別名列缺失（test-ctx-15ae-a → test-ctx-15ae-b）：'||n||' 筆');
    return;
  end if;
  -- P2 無對話：relink 至 C 時 (A→C) 列不會寫（v_has_conv 門檻），但須補寫 (B→C)。
  perform public.relink_post_event('aaaaaaaa-1621-4000-8000-000000000021', 'test-ctx-15ae-c', 'B07-14ae 測試：P2 A→C');
  select count(*) into n from public.event_context_aliases
  where alias_event_id = 'test-ctx-15ae-b' and canonical_event_id = 'test-ctx-15ae-c';
  if n <> 1 then
    insert into public.test_results values ('B07-14ae','FAIL','二次 relink 未補寫舊 canonical 列（test-ctx-15ae-b → test-ctx-15ae-c）：'||n||' 筆');
    return;
  end if;
  select count(*) into n from public.event_context_aliases
  where alias_event_id = 'test-ctx-15ae-a' and canonical_event_id = 'test-ctx-15ae-c';
  if n <> 0 then
    insert into public.test_results values ('B07-14ae','FAIL','不應直寫 (A→C) 列（無對話帖子不寫直接列）：'||n||' 筆');
    return;
  end if;
  select public.resolve_event_canonical('test-ctx-15ae-a') into v_canon;
  if v_canon <> 'test-ctx-15ae-c' then
    insert into public.test_results values ('B07-14ae','FAIL','resolve(A) 為 '||coalesce(v_canon, 'NULL')||'，預期 test-ctx-15ae-c');
    return;
  end if;
  select public.context_keys_for_canonical('test-ctx-15ae-c') into v_keys;
  if not ('evt:test-ctx-15ae-a' = any(v_keys) and 'evt:test-ctx-15ae-b' = any(v_keys) and 'evt:test-ctx-15ae-c' = any(v_keys)) then
    insert into public.test_results values ('B07-14ae','FAIL','等價鍵集合缺項：'||coalesce(array_to_string(v_keys, ','), 'NULL'));
    return;
  end if;
  update public.conversations set created_at = now() - interval '1 day'
  where id = 'bbbbbbbb-1620-4000-8000-000000000020';
exception when others then
  insert into public.test_results values ('B07-14ae','FAIL','意外錯誤：'||sqlerrm);
end $$;
\c chasing_sec09 tester
do $$
declare n int; k text;
begin
  select count(*) into n from public.test_results where test_id = 'B07-14ae' and status = 'FAIL';
  if n > 0 then return; end if;
  perform set_config('app.current_user', '24242424-2424-4242-8242-242424242424', false);
  -- P1（現為 B，canonical 為 C）同日重申請放行、鍵為 evt:C。
  insert into public.conversations (id, post_id, initiator_id, owner_id)
  values ('bbbbbbbb-1627-4000-8000-000000000027', 'aaaaaaaa-1620-4000-8000-000000000020',
          '24242424-2424-4242-8242-242424242424', '25252525-2525-4252-8252-252525252525');
  select context_key into k from public.conversations where id = 'bbbbbbbb-1627-4000-8000-000000000027';
  if k <> 'evt:test-ctx-15ae-c' then
    insert into public.test_results values ('B07-14ae','FAIL','P1 重申請情境鍵為 '||coalesce(k, 'NULL')||'，預期 evt:test-ctx-15ae-c');
    return;
  end if;
  update public.conversations set status = 'closed' where id = 'bbbbbbbb-1627-4000-8000-000000000027';
  -- P2（現為 C）同日再申請 → [F14_CTX_DAILY]（同一 canonical 家族當日已計 1 條）。
  begin
    insert into public.conversations (post_id, initiator_id, owner_id)
    values ('aaaaaaaa-1621-4000-8000-000000000021', '24242424-2424-4242-8242-242424242424', '25252525-2525-4252-8252-252525252525');
    insert into public.test_results values ('B07-14ae','FAIL','跨帖同日第 2 條竟寫入成功（應為情境日上限）');
    return;
  exception when others then
    if sqlerrm not like '%[F14_CTX_DAILY]%' then
      insert into public.test_results values ('B07-14ae','FAIL','跨帖同日第 2 條被拒但不是情境日上限：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  insert into public.test_results values ('B07-14ae','PASS','二次 relink 別名鏈傳遞：P1 A→B 後無對話的 P2 A→C 補寫 (B→C)，resolve(A)=C，等價鍵含 evt:A／B／C；P1 重申請放行鍵 evt:C，P2 同日再申請被 [F14_CTX_DAILY] 拒絕');
exception when others then
  insert into public.test_results values ('B07-14ae','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B07-14af：二次 relink 有對話版（D-REV-SEC09-01 另一分支）——
--   P2 有對話時 (A→C) 列因 PK 衝突被丟棄，仍須補寫 (B→C)；成環 C→A／C→B 皆拒 ----------
\c chasing_sec09 tester
do $$
declare k text;
begin
  -- P1 由 U23→U24、P2 由 U25→U24（不同對，同一情境鍵同日可各建 1 條）。
  perform set_config('app.current_user', '24242424-2424-4242-8242-242424242424', false);
  insert into public.conversations (id, post_id, initiator_id, owner_id)
  values ('bbbbbbbb-1622-4000-8000-000000000022', 'aaaaaaaa-1622-4000-8000-000000000022',
          '24242424-2424-4242-8242-242424242424', '25252525-2525-4252-8252-252525252525');
  select context_key into k from public.conversations where id = 'bbbbbbbb-1622-4000-8000-000000000022';
  if k <> 'evt:test-ctx-15af-a' then
    insert into public.test_results values ('B07-14af','FAIL','P1 首條情境鍵為 '||coalesce(k, 'NULL')||'，預期 evt:test-ctx-15af-a');
    return;
  end if;
  update public.conversations set status = 'closed' where id = 'bbbbbbbb-1622-4000-8000-000000000022';
  perform set_config('app.current_user', '26262626-2626-4262-8262-262626262626', false);
  insert into public.conversations (id, post_id, initiator_id, owner_id)
  values ('bbbbbbbb-1623-4000-8000-000000000023', 'aaaaaaaa-1623-4000-8000-000000000023',
          '26262626-2626-4262-8262-262626262626', '25252525-2525-4252-8252-252525252525');
  select context_key into k from public.conversations where id = 'bbbbbbbb-1623-4000-8000-000000000023';
  if k <> 'evt:test-ctx-15af-a' then
    insert into public.test_results values ('B07-14af','FAIL','P2 首條情境鍵為 '||coalesce(k, 'NULL')||'，預期 evt:test-ctx-15af-a');
    return;
  end if;
  update public.conversations set status = 'closed' where id = 'bbbbbbbb-1623-4000-8000-000000000023';
exception when others then
  insert into public.test_results values ('B07-14af','FAIL','意外錯誤：'||sqlerrm);
end $$;
\c chasing_sec09 service_role
do $$
declare n int; v_canon text; v_ev text;
begin
  select count(*) into n from public.test_results where test_id = 'B07-14af' and status = 'FAIL';
  if n > 0 then return; end if;
  perform public.relink_post_event('aaaaaaaa-1622-4000-8000-000000000022', 'test-ctx-15af-b', 'B07-14af 測試：P1 A→B');
  perform public.relink_post_event('aaaaaaaa-1623-4000-8000-000000000023', 'test-ctx-15af-c', 'B07-14af 測試：P2 A→C');
  select count(*) into n from public.event_context_aliases
  where alias_event_id = 'test-ctx-15af-b' and canonical_event_id = 'test-ctx-15af-c';
  if n <> 1 then
    insert into public.test_results values ('B07-14af','FAIL','有對話版二次 relink 未補寫舊 canonical 列（test-ctx-15af-b → test-ctx-15af-c）：'||n||' 筆');
    return;
  end if;
  select count(*) into n from public.event_context_aliases
  where alias_event_id = 'test-ctx-15af-a' and canonical_event_id = 'test-ctx-15af-c';
  if n <> 0 then
    insert into public.test_results values ('B07-14af','FAIL','(A→C) 列應被 PK 衝突丟棄，實為 '||n||' 筆');
    return;
  end if;
  select count(*) into n from public.event_context_aliases
  where alias_event_id in ('test-ctx-15af-a', 'test-ctx-15af-b');
  if n <> 2 then
    insert into public.test_results values ('B07-14af','FAIL','家族別名列應為 2 筆（A→B、B→C），實為 '||n||' 筆');
    return;
  end if;
  select public.resolve_event_canonical('test-ctx-15af-a') into v_canon;
  if v_canon <> 'test-ctx-15af-c' then
    insert into public.test_results values ('B07-14af','FAIL','resolve(A) 為 '||coalesce(v_canon, 'NULL')||'，預期 test-ctx-15af-c');
    return;
  end if;
  -- 成環 C→A：新值 A 沿鏈解析回指舊值 C，應拒。
  begin
    perform public.relink_post_event('aaaaaaaa-1623-4000-8000-000000000023', 'test-ctx-15af-a', 'B07-14af 測試：C→A 成環');
    insert into public.test_results values ('B07-14af','FAIL','成環重連 C→A 竟成功');
    return;
  exception when others then
    if sqlerrm not like '%成環%' then
      insert into public.test_results values ('B07-14af','FAIL','成環重連 C→A 被拒但訊息不符：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  -- 成環 C→B：新值 B 的 canonical 即為舊值 C，應拒。
  begin
    perform public.relink_post_event('aaaaaaaa-1623-4000-8000-000000000023', 'test-ctx-15af-b', 'B07-14af 測試：C→B 成環');
    insert into public.test_results values ('B07-14af','FAIL','成環重連 C→B 竟成功');
    return;
  exception when others then
    if sqlerrm not like '%成環%' then
      insert into public.test_results values ('B07-14af','FAIL','成環重連 C→B 被拒但訊息不符：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  select event_id into v_ev from public.posts where id = 'aaaaaaaa-1623-4000-8000-000000000023';
  select count(*) into n from public.event_context_aliases
  where alias_event_id in ('test-ctx-15af-a', 'test-ctx-15af-b');
  if v_ev = 'test-ctx-15af-c' and n = 2 then
    insert into public.test_results values ('B07-14af','PASS','二次 relink 有對話版：P2 A→C 時 (A→C) 被 PK 衝突丟棄但補寫 (B→C)，resolve(A)=C；成環 C→A／C→B 皆被拒，event_id 維持 C、別名列仍為 2 筆');
  else
    insert into public.test_results values ('B07-14af','FAIL','成環拒絕後 event_id／別名列為 '||coalesce(v_ev, 'NULL')||'／'||n||'（預期 test-ctx-15af-c／2）');
  end if;
exception when others then
  insert into public.test_results values ('B07-14af','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B07-14ag：舊 canonical 派生正確性（D-REV-SEC09-01）——
--   鏈 A→B→C 建成後，resolve(A)／resolve(B) 皆為 C，等價鍵恰 3 項，未動別名帖的新對話鍵為 evt:C ----------
\c chasing_sec09 tester
do $$
declare k text;
begin
  perform set_config('app.current_user', '24242424-2424-4242-8242-242424242424', false);
  insert into public.conversations (id, post_id, initiator_id, owner_id)
  values ('bbbbbbbb-1624-4000-8000-000000000024', 'aaaaaaaa-1624-4000-8000-000000000024',
          '24242424-2424-4242-8242-242424242424', '25252525-2525-4252-8252-252525252525');
  select context_key into k from public.conversations where id = 'bbbbbbbb-1624-4000-8000-000000000024';
  if k <> 'evt:test-ctx-15ag-a' then
    insert into public.test_results values ('B07-14ag','FAIL','P1 首條情境鍵為 '||coalesce(k, 'NULL')||'，預期 evt:test-ctx-15ag-a');
    return;
  end if;
  update public.conversations set status = 'closed' where id = 'bbbbbbbb-1624-4000-8000-000000000024';
  perform set_config('app.current_user', '26262626-2626-4262-8262-262626262626', false);
  insert into public.conversations (id, post_id, initiator_id, owner_id)
  values ('bbbbbbbb-1625-4000-8000-000000000025', 'aaaaaaaa-1625-4000-8000-000000000025',
          '26262626-2626-4262-8262-262626262626', '25252525-2525-4252-8252-252525252525');
  select context_key into k from public.conversations where id = 'bbbbbbbb-1625-4000-8000-000000000025';
  if k <> 'evt:test-ctx-15ag-a' then
    insert into public.test_results values ('B07-14ag','FAIL','P2 首條情境鍵為 '||coalesce(k, 'NULL')||'，預期 evt:test-ctx-15ag-a');
    return;
  end if;
  update public.conversations set status = 'closed' where id = 'bbbbbbbb-1625-4000-8000-000000000025';
exception when others then
  insert into public.test_results values ('B07-14ag','FAIL','意外錯誤：'||sqlerrm);
end $$;
\c chasing_sec09 service_role
do $$
declare n int; v_canon text; v_keys text[];
begin
  select count(*) into n from public.test_results where test_id = 'B07-14ag' and status = 'FAIL';
  if n > 0 then return; end if;
  perform public.relink_post_event('aaaaaaaa-1624-4000-8000-000000000024', 'test-ctx-15ag-b', 'B07-14ag 測試：P1 A→B');
  perform public.relink_post_event('aaaaaaaa-1625-4000-8000-000000000025', 'test-ctx-15ag-c', 'B07-14ag 測試：P2 A→C');
  select public.resolve_event_canonical('test-ctx-15ag-a') into v_canon;
  if v_canon <> 'test-ctx-15ag-c' then
    insert into public.test_results values ('B07-14ag','FAIL','resolve(A) 為 '||coalesce(v_canon, 'NULL')||'，預期 test-ctx-15ag-c');
    return;
  end if;
  select public.resolve_event_canonical('test-ctx-15ag-b') into v_canon;
  if v_canon <> 'test-ctx-15ag-c' then
    insert into public.test_results values ('B07-14ag','FAIL','resolve(B) 為 '||coalesce(v_canon, 'NULL')||'，預期 test-ctx-15ag-c');
    return;
  end if;
  select public.context_keys_for_canonical('test-ctx-15ag-c') into v_keys;
  if array_length(v_keys, 1) <> 3
     or not ('evt:test-ctx-15ag-a' = any(v_keys) and 'evt:test-ctx-15ag-b' = any(v_keys) and 'evt:test-ctx-15ag-c' = any(v_keys)) then
    insert into public.test_results values ('B07-14ag','FAIL','等價鍵集合為 '||coalesce(array_to_string(v_keys, ','), 'NULL')||'（預期恰 3 項 evt:A／B／C）');
    return;
  end if;
  update public.conversations set created_at = now() - interval '1 day'
  where id in ('bbbbbbbb-1624-4000-8000-000000000024', 'bbbbbbbb-1625-4000-8000-000000000025');
exception when others then
  insert into public.test_results values ('B07-14ag','FAIL','意外錯誤：'||sqlerrm);
end $$;
\c chasing_sec09 tester
do $$
declare n int; k text;
begin
  select count(*) into n from public.test_results where test_id = 'B07-14ag' and status = 'FAIL';
  if n > 0 then return; end if;
  -- 未動別名帖 P3（event 仍為 A）的新對話：派生須經舊 canonical 解析為 evt:C。
  perform set_config('app.current_user', '24242424-2424-4242-8242-242424242424', false);
  insert into public.conversations (id, post_id, initiator_id, owner_id)
  values ('bbbbbbbb-1626-4000-8000-000000000026', 'aaaaaaaa-1626-4000-8000-000000000026',
          '24242424-2424-4242-8242-242424242424', '25252525-2525-4252-8252-252525252525');
  select context_key into k from public.conversations where id = 'bbbbbbbb-1626-4000-8000-000000000026';
  if k = 'evt:test-ctx-15ag-c' then
    insert into public.test_results values ('B07-14ag','PASS','舊 canonical 派生正確：鏈 A→B→C 建成後 resolve(A)／resolve(B) 皆為 C，等價鍵恰 3 項；未動別名帖 P3 的新對話鍵為 canonical evt:test-ctx-15ag-c');
  else
    insert into public.test_results values ('B07-14ag','FAIL','未動別名帖新對話情境鍵為 '||coalesce(k, 'NULL')||'，預期 evt:test-ctx-15ag-c');
  end if;
exception when others then
  insert into public.test_results values ('B07-14ag','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- 統計 ----------
select 'B07-14u~14ag 統計' as suite,
  count(*) filter (where status = 'PASS') as pass,
  count(*) filter (where status = 'FAIL') as fail,
  count(*) as total
from public.test_results where test_id in ('B07-14u','B07-14v','B07-14w','B07-14x','B07-14y','B07-14z','B07-14aa','B07-14ab','B07-14ac','B07-14ad','B07-14ae','B07-14af','B07-14ag');

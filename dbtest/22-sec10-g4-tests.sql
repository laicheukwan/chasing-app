-- CHASING V0.2 階段 B — SEC-10 G-4 測試：22-sec10-g4-tests.sql
-- 執行於主庫 chasing_sec10（0001–0015）與對照庫（0001–0014），同一檔案、
-- 同一夾具，修復前後對照：主庫須全 PASS，對照庫 S10-G4-01／05／06 須 FAIL
-- （缺陷重現），其餘須 PASS（安全不變性未被破壞）。
-- S10-G4-01：declined 昨日 → 次日重申請成功（D22 主路徑）。
-- S10-G4-02：declined 當日 → 同日重申請仍被 [F14_CTX_DAILY] 擋下。
-- S10-G4-03：pending 昨日 → 次日重申請仍被擋（未結束檢查／索引）。
-- S10-G4-04：accepted 昨日 → 次日重申請仍被擋（未結束檢查／索引）。
-- S10-G4-05：uq_conversations_open 謂詞已收窄為 pending／accepted（靜態）。
-- S10-G4-06：次日重申請成功後，同日再次申請仍被 [F14_CTX_DAILY] 擋下。
-- 注意：本檔以 service_role／tester 切換執行；資料庫名寫死 chasing_sec10，
-- 對照庫複本由重建腳本以 sed 換名（原檔不動）。
-- 夾具使用者：G4-01 A/B、G4-02 A/B、G4-03 A/B、G4-04 A/B、G4-06 A/B
-- （61／62／63／64／66 號段，與既有夾具不重疊）。

\c chasing_sec10 service_role

insert into auth.users (id, email) values
  ('61616161-6101-4610-8610-610161016101', 'g4-01a@test.local'),
  ('61616161-6101-4610-8610-610161016102', 'g4-01b@test.local'),
  ('62626262-6202-4620-8620-620262026202', 'g4-02a@test.local'),
  ('62626262-6202-4620-8620-620262026203', 'g4-02b@test.local'),
  ('63636363-6303-4630-8630-630363036303', 'g4-03a@test.local'),
  ('63636363-6303-4630-8630-630363036304', 'g4-03b@test.local'),
  ('64646464-6404-4640-8640-640464046404', 'g4-04a@test.local'),
  ('64646464-6404-4640-8640-640464046405', 'g4-04b@test.local'),
  ('66666666-6606-4660-8660-660666066606', 'g4-06a@test.local'),
  ('66666666-6606-4660-8660-660666066607', 'g4-06b@test.local')
on conflict (id) do nothing;

insert into public.posts (id, author_id, kind, title, body, status, created_at, event_id) values
  ('aaaaaaaa-6101-4000-8000-000000000001', '61616161-6101-4610-8610-610161016101', 'free', 'G4-01 帖', '內文', 'published', now() - interval '1 day', 's10-g4-01'),
  ('aaaaaaaa-6102-4000-8000-000000000002', '62626262-6202-4620-8620-620262026202', 'free', 'G4-02 帖', '內文', 'published', now(), 's10-g4-02'),
  ('aaaaaaaa-6103-4000-8000-000000000003', '63636363-6303-4630-8630-630363036303', 'free', 'G4-03 帖', '內文', 'published', now() - interval '1 day', 's10-g4-03'),
  ('aaaaaaaa-6104-4000-8000-000000000004', '64646464-6404-4640-8640-640464046404', 'free', 'G4-04 帖', '內文', 'published', now() - interval '1 day', 's10-g4-04'),
  ('aaaaaaaa-6106-4000-8000-000000000006', '66666666-6606-4660-8660-660666066606', 'free', 'G4-06 帖', '內文', 'published', now() - interval '1 day', 's10-g4-06')
on conflict (id) do nothing;

-- 昨日對話回填（service_role，守衛豁免，可寫昨日 created_at）：
-- G4-01：pending 昨日，隨後由帖主拒絕（不關閉）；G4-03：pending 昨日；
-- G4-04：accepted 昨日；G4-06：pending 昨日，隨後由帖主拒絕（不關閉）。
insert into public.conversations (id, post_id, initiator_id, owner_id, status, created_at) values
  ('bbbbbbbb-6101-4000-8000-000000000001', 'aaaaaaaa-6101-4000-8000-000000000001', '61616161-6101-4610-8610-610161016102', '61616161-6101-4610-8610-610161016101', 'pending', now() - interval '1 day'),
  ('bbbbbbbb-6103-4000-8000-000000000003', 'aaaaaaaa-6103-4000-8000-000000000003', '63636363-6303-4630-8630-630363036304', '63636363-6303-4630-8630-630363036303', 'pending', now() - interval '1 day'),
  ('bbbbbbbb-6104-4000-8000-000000000004', 'aaaaaaaa-6104-4000-8000-000000000004', '64646464-6404-4640-8640-640464046405', '64646464-6404-4640-8640-640464046404', 'accepted', now() - interval '1 day'),
  ('bbbbbbbb-6106-4000-8000-000000000006', 'aaaaaaaa-6106-4000-8000-000000000006', '66666666-6606-4660-8660-660666066607', '66666666-6606-4660-8660-660666066606', 'pending', now() - interval '1 day')
on conflict (id) do nothing;

-- ---------- S10-G4-01：declined 昨日 → 次日重申請成功 ----------
\c chasing_sec10 tester
do $$
declare v_id uuid;
begin
  -- 帖主拒絕 G4-01（不關閉）
  perform set_config('app.current_user', '61616161-6101-4610-8610-610161016101', false);
  update public.conversations set status = 'declined' where id = 'bbbbbbbb-6101-4000-8000-000000000001';
  -- 申請人次日重申請
  perform set_config('app.current_user', '61616161-6101-4610-8610-610161016102', false);
  begin
    insert into public.conversations (post_id, initiator_id, owner_id)
    values ('aaaaaaaa-6101-4000-8000-000000000001',
            '61616161-6101-4610-8610-610161016102', '61616161-6101-4610-8610-610161016101')
    returning id into v_id;
    insert into public.test_results values ('S10-G4-01','PASS','declined 昨日→次日重申請成功（新對話 '||v_id||'；D22／M-1）');
  exception when others then
    insert into public.test_results values ('S10-G4-01','FAIL','declined 昨日→次日重申請仍被擋（'||sqlstate||'）：'||left(sqlerrm, 120));
  end;
exception when others then
  insert into public.test_results values ('S10-G4-01','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- S10-G4-02：declined 當日 → 同日重申請仍被 [F14_CTX_DAILY] 擋下 ----------
\c chasing_sec10 tester
do $$
begin
  perform set_config('app.current_user', '62626262-6202-4620-8620-620262026203', false);
  -- 當日申請
  insert into public.conversations (id, post_id, initiator_id, owner_id)
  values ('bbbbbbbb-6102-4000-8000-000000000002', 'aaaaaaaa-6102-4000-8000-000000000002',
          '62626262-6202-4620-8620-620262026203', '62626262-6202-4620-8620-620262026202');
  -- 帖主拒絕（不關閉）
  perform set_config('app.current_user', '62626262-6202-4620-8620-620262026202', false);
  update public.conversations set status = 'declined' where id = 'bbbbbbbb-6102-4000-8000-000000000002';
  -- 同日重申請，應被日計數擋下
  perform set_config('app.current_user', '62626262-6202-4620-8620-620262026203', false);
  begin
    insert into public.conversations (post_id, initiator_id, owner_id)
    values ('aaaaaaaa-6102-4000-8000-000000000002',
            '62626262-6202-4620-8620-620262026203', '62626262-6202-4620-8620-620262026202');
    insert into public.test_results values ('S10-G4-02','FAIL','declined 當日竟能同日重申請（日計數失效）');
  exception when others then
    if sqlerrm like '%[F14_CTX_DAILY]%' then
      insert into public.test_results values ('S10-G4-02','PASS','declined 當日同日重申請被 [F14_CTX_DAILY] 擋下（步驟 6 四態皆計）');
    else
      insert into public.test_results values ('S10-G4-02','FAIL','同日重申請被拒但不是日計數（'||sqlstate||'）：'||left(sqlerrm, 120));
    end if;
  end;
exception when others then
  insert into public.test_results values ('S10-G4-02','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- S10-G4-03：pending 昨日 → 次日重申請仍被擋 ----------
\c chasing_sec10 tester
do $$
begin
  perform set_config('app.current_user', '63636363-6303-4630-8630-630363036304', false);
  begin
    insert into public.conversations (post_id, initiator_id, owner_id)
    values ('aaaaaaaa-6103-4000-8000-000000000003',
            '63636363-6303-4630-8630-630363036304', '63636363-6303-4630-8630-630363036303');
    insert into public.test_results values ('S10-G4-03','FAIL','pending 昨日竟能次日重申請（未結束檢查失效）');
  exception when others then
    if sqlerrm like '%[F14_CTX_OPEN]%' or sqlstate = '23505' then
      insert into public.test_results values ('S10-G4-03','PASS','pending 昨日次日重申請被擋（'||sqlstate||'）：'||left(sqlerrm, 80));
    else
      insert into public.test_results values ('S10-G4-03','FAIL','次日重申請被拒但原因不明（'||sqlstate||'）：'||left(sqlerrm, 120));
    end if;
  end;
exception when others then
  insert into public.test_results values ('S10-G4-03','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- S10-G4-04：accepted 昨日 → 次日重申請仍被擋 ----------
\c chasing_sec10 tester
do $$
begin
  perform set_config('app.current_user', '64646464-6404-4640-8640-640464046405', false);
  begin
    insert into public.conversations (post_id, initiator_id, owner_id)
    values ('aaaaaaaa-6104-4000-8000-000000000004',
            '64646464-6404-4640-8640-640464046405', '64646464-6404-4640-8640-640464046404');
    insert into public.test_results values ('S10-G4-04','FAIL','accepted 昨日竟能次日重申請（未結束檢查失效）');
  exception when others then
    if sqlerrm like '%[F14_CTX_OPEN]%' or sqlstate = '23505' then
      insert into public.test_results values ('S10-G4-04','PASS','accepted 昨日次日重申請被擋（'||sqlstate||'）：'||left(sqlerrm, 80));
    else
      insert into public.test_results values ('S10-G4-04','FAIL','次日重申請被拒但原因不明（'||sqlstate||'）：'||left(sqlerrm, 120));
    end if;
  end;
exception when others then
  insert into public.test_results values ('S10-G4-04','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- S10-G4-05：uq_conversations_open 謂詞已收窄（靜態） ----------
\c chasing_sec10 service_role
do $$
declare v_def text;
begin
  select indexdef into v_def from pg_indexes where indexname = 'uq_conversations_open';
  if v_def is not null and v_def like '%pending%' and v_def like '%accepted%' and v_def not like '%<>%''closed''%' then
    insert into public.test_results values ('S10-G4-05','PASS','uq_conversations_open 謂詞已收窄為 pending／accepted：'||left(v_def, 160));
  else
    insert into public.test_results values ('S10-G4-05','FAIL','uq_conversations_open 謂詞未收窄：'||coalesce(left(v_def, 200), 'NULL'));
  end if;
exception when others then
  insert into public.test_results values ('S10-G4-05','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- S10-G4-06：次日重申請成功後，同日再次申請仍被 [F14_CTX_DAILY] 擋下 ----------
\c chasing_sec10 tester
do $$
declare v_first_ok boolean := false;
begin
  -- 帖主拒絕 G4-06（不關閉）
  perform set_config('app.current_user', '66666666-6606-4660-8660-660666066606', false);
  update public.conversations set status = 'declined' where id = 'bbbbbbbb-6106-4000-8000-000000000006';
  -- 申請人次日重申請（第一次）
  perform set_config('app.current_user', '66666666-6606-4660-8660-660666066607', false);
  begin
    insert into public.conversations (post_id, initiator_id, owner_id)
    values ('aaaaaaaa-6106-4000-8000-000000000006',
            '66666666-6606-4660-8660-660666066607', '66666666-6606-4660-8660-660666066606');
    v_first_ok := true;
  exception when others then
    insert into public.test_results values ('S10-G4-06','FAIL','次日首次重申請即被擋（'||sqlstate||'）：'||left(sqlerrm, 120));
    return;
  end;
  -- 同日再次申請，應被日計數擋下：先由帖主拒絕剛建立的新對話（否則步驟 5
  -- 的未結束檢查會先於步驟 6 觸發），再重申請即由步驟 6 擋下。
  if v_first_ok then
    perform set_config('app.current_user', '66666666-6606-4660-8660-660666066606', false);
    update public.conversations set status = 'declined'
    where post_id = 'aaaaaaaa-6106-4000-8000-000000000006' and status = 'pending';
    perform set_config('app.current_user', '66666666-6606-4660-8660-660666066607', false);
    begin
      insert into public.conversations (post_id, initiator_id, owner_id)
      values ('aaaaaaaa-6106-4000-8000-000000000006',
              '66666666-6606-4660-8660-660666066607', '66666666-6606-4660-8660-660666066606');
      insert into public.test_results values ('S10-G4-06','FAIL','次日重申請成功後同日竟能再次申請（日計數失效）');
    exception when others then
      if sqlerrm like '%[F14_CTX_DAILY]%' then
        insert into public.test_results values ('S10-G4-06','PASS','次日重申請成功後，同日再次申請被 [F14_CTX_DAILY] 擋下');
      else
        insert into public.test_results values ('S10-G4-06','FAIL','再次申請被拒但不是日計數（'||sqlstate||'）：'||left(sqlerrm, 120));
      end if;
    end;
  end if;
exception when others then
  insert into public.test_results values ('S10-G4-06','FAIL','意外錯誤：'||sqlerrm);
end $$;

select 'S10-G4 統計' as suite,
  count(*) filter (where status = 'PASS') as pass,
  count(*) filter (where status = 'FAIL') as fail,
  count(*) as total
from public.test_results where test_id like 'S10-G4-%';

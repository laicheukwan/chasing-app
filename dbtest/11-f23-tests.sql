-- CHASING V0.2 階段 B 測試：F-23 誤判防護＋B06（N-06）回歸
-- 執行方式：以 tester 身份執行本檔一次（須先在 chasing_test_f23 跑完
-- 00-setup → migrations 0001–0008 → 00b → 02a → 02b → 03b，
-- 再跑 03／03c／05／06／07／08／09／10 基線；檔案內以 \connect 切換
-- service_role／anon 做對照）。未重建就重跑會因固定 UUID 重複而失敗
-- （與 03／07／08／09／10 相同）。
-- 身份：E=55555555…（F-23 端到端）、F=66666666…、G=77777777…、
-- H=88888888…、K=99999999…（B06 各一）。
-- 每項測試一個 DO 區塊，結果寫入 public.test_results（PASS／FAIL＋說明）。
-- 測試編號：F23-01～F23-24（F-23）、F23-25～F23-36（D1 國碼修復，第三波）、
-- F23-LIM-01／F23-LIM-02（已知限制行為確認）、B06-01～B06-05（N-06）。
-- 判定標準：
--   誤判案例：redact_pii／寫入後的值須與原文完全相同（一個字元都不能被改寫）。
--   正向案例：原文聯絡方式須消失，且須出現「[已移除的聯絡方式]」標記。
--   B06：非 service_role 自帶 created_at 須被覆寫為 now() 前後容許誤差內
--   （10 分鐘前～1 分鐘後），且不得等於偽造值；service_role 對照組須原值存入。

-- ---------- 前置：建立測試帳號 E／F／G／H／K（service_role） ----------
\c chasing_test_f23 service_role
insert into auth.users (id, email) values
  ('55555555-5555-5555-5555-555555555555', 'e@test.local'),
  ('66666666-6666-6666-6666-666666666666', 'f@test.local'),
  ('77777777-7777-7777-7777-777777777777', 'g@test.local'),
  ('88888888-8888-8888-8888-888888888888', 'h@test.local'),
  ('99999999-9999-9999-9999-999999999999', 'k@test.local')
on conflict (id) do nothing;

-- B06 前置：刪掉 F／G／H／K 的 user_preferences 列（handle_new_user 自動建立），
-- 以便測試使用者 INSERT 路徑；E 的 preferences 列保留（不影響 F-23）。
delete from public.user_preferences where user_id in
  ('66666666-6666-6666-6666-666666666666',
   '77777777-7777-7777-7777-777777777777',
   '88888888-8888-8888-8888-888888888888',
   '99999999-9999-9999-9999-999999999999');

-- ============================================================
-- F-23 誤判案例：直接呼叫 redact_pii（service_role），原文須原樣回傳
-- ============================================================

-- ---------- F23-01：普通數字「96」 ----------
do $$
declare v text;
begin
  v := public.redact_pii('96');
  if v = '96' then
    insert into public.test_results values ('F23-01','PASS','普通數字「96」未被遮罩，原樣保留');
  else
    insert into public.test_results values ('F23-01','FAIL','普通數字「96」被改寫為：'||coalesce(v, 'NULL'));
  end if;
end $$;

-- ---------- F23-02：年份與計數 ----------
do $$
declare v text;
begin
  v := public.redact_pii('我是 96 號粉絲，2026 年入坑，收藏了 10000 張小卡');
  if v = '我是 96 號粉絲，2026 年入坑，收藏了 10000 張小卡' then
    insert into public.test_results values ('F23-02','PASS','年份 2026／計數 10000 未被遮罩，原樣保留');
  else
    insert into public.test_results values ('F23-02','FAIL','年份／計數被改寫為：'||coalesce(v, 'NULL'));
  end if;
end $$;

-- ---------- F23-03：生日 1996-09-01 ----------
do $$
declare v text;
begin
  v := public.redact_pii('生日 1996-09-01');
  if v = '生日 1996-09-01' then
    insert into public.test_results values ('F23-03','PASS','生日 1996-09-01 未被遮罩，原樣保留');
  else
    insert into public.test_results values ('F23-03','FAIL','生日 1996-09-01 被改寫為：'||coalesce(v, 'NULL'));
  end if;
end $$;

-- ---------- F23-04：生日 96.09.01 ----------
do $$
declare v text;
begin
  v := public.redact_pii('生日 96.09.01');
  if v = '生日 96.09.01' then
    insert into public.test_results values ('F23-04','PASS','生日 96.09.01 未被遮罩，原樣保留');
  else
    insert into public.test_results values ('F23-04','FAIL','生日 96.09.01 被改寫為：'||coalesce(v, 'NULL'));
  end if;
end $$;

-- ---------- F23-05：生日連寫 19960901／中文格式 ----------
do $$
declare v text;
begin
  v := public.redact_pii('生日 19960901，1996年9月1日');
  if v = '生日 19960901，1996年9月1日' then
    insert into public.test_results values ('F23-05','PASS','生日 19960901／1996年9月1日 未被遮罩，原樣保留');
  else
    insert into public.test_results values ('F23-05','FAIL','生日連寫／中文格式被改寫為：'||coalesce(v, 'NULL'));
  end if;
end $$;

-- ---------- F23-06：藝人名稱（中／韓／英文） ----------
do $$
declare v text;
begin
  v := public.redact_pii('IVE 安俞真 YUJIN LEESEO 가을 리즈 元英');
  if v = 'IVE 安俞真 YUJIN LEESEO 가을 리즈 元英' then
    insert into public.test_results values ('F23-06','PASS','藝人名稱 IVE／安俞真／YUJIN／LEESEO／가을／리즈／元英 未被遮罩，原樣保留');
  else
    insert into public.test_results values ('F23-06','FAIL','藝人名稱被改寫為：'||coalesce(v, 'NULL'));
  end if;
end $$;

-- ---------- F23-07：多語言暱稱 ----------
do $$
declare v text;
begin
  v := public.redact_pii('안유진');
  if v <> '안유진' then
    insert into public.test_results values ('F23-07','FAIL','韓文暱稱 안유진 被改寫為：'||coalesce(v, 'NULL'));
    return;
  end if;
  v := public.redact_pii('Yujin96');
  if v <> 'Yujin96' then
    insert into public.test_results values ('F23-07','FAIL','英文暱稱 Yujin96 被改寫為：'||coalesce(v, 'NULL'));
    return;
  end if;
  v := public.redact_pii('元英小分隊');
  if v <> '元英小分隊' then
    insert into public.test_results values ('F23-07','FAIL','中文暱稱 元英小分隊 被改寫為：'||coalesce(v, 'NULL'));
    return;
  end if;
  insert into public.test_results values ('F23-07','PASS','多語言暱稱 안유진／Yujin96／元英小分隊 未被遮罩，原樣保留');
end $$;

-- ---------- F23-08：粉絲用語 ----------
do $$
declare v text;
begin
  v := public.redact_pii('DIVE 應援 6週年 一起走花路');
  if v = 'DIVE 應援 6週年 一起走花路' then
    insert into public.test_results values ('F23-08','PASS','粉絲用語 DIVE／應援／6週年 未被遮罩，原樣保留');
  else
    insert into public.test_results values ('F23-08','FAIL','粉絲用語被改寫為：'||coalesce(v, 'NULL'));
  end if;
end $$;

-- ---------- F23-09：D+96 ----------
do $$
declare v text;
begin
  v := public.redact_pii('D+96');
  if v = 'D+96' then
    insert into public.test_results values ('F23-09','PASS','D+96 未被遮罩，原樣保留');
  else
    insert into public.test_results values ('F23-09','FAIL','D+96 被改寫為：'||coalesce(v, 'NULL'));
  end if;
end $$;

-- ---------- F23-10：日期時間字串 ----------
do $$
declare v text;
begin
  v := public.redact_pii('2026-12-02 19:04 見');
  if v = '2026-12-02 19:04 見' then
    insert into public.test_results values ('F23-10','PASS','日期時間 2026-12-02 19:04 未被遮罩，原樣保留');
  else
    insert into public.test_results values ('F23-10','FAIL','日期時間被改寫為：'||coalesce(v, 'NULL'));
  end if;
end $$;

-- ---------- F23-11：預設暱稱 No.1 ----------
do $$
declare v text;
begin
  v := public.redact_pii('No.1');
  if v = 'No.1' then
    insert into public.test_results values ('F23-11','PASS','預設暱稱 No.1 未被遮罩，原樣保留');
  else
    insert into public.test_results values ('F23-11','FAIL','No.1 被改寫為：'||coalesce(v, 'NULL'));
  end if;
end $$;

-- ---------- F23-12：8 位日期 20260901（港式 8 碼邊界：首位非 5／6／9） ----------
do $$
declare v text;
begin
  v := public.redact_pii('20260901 開站日');
  if v = '20260901 開站日' then
    insert into public.test_results values ('F23-12','PASS','8 位日期 20260901 未被遮罩，原樣保留');
  else
    insert into public.test_results values ('F23-12','FAIL','8 位日期 20260901 被改寫為：'||coalesce(v, 'NULL'));
  end if;
end $$;

-- ---------- F23-13：10 位數字 1381234567（大陸手機 11 碼邊界：少一位） ----------
do $$
declare v text;
begin
  v := public.redact_pii('編號 1381234567');
  if v = '編號 1381234567' then
    insert into public.test_results values ('F23-13','PASS','10 位數字 1381234567 未被遮罩（不足 11 碼手機長度），原樣保留');
  else
    insert into public.test_results values ('F23-13','FAIL','10 位數字被改寫為：'||coalesce(v, 'NULL'));
  end if;
end $$;

-- ---------- F23-14：9 位數字 091234567（台灣手機 10 碼邊界：少一位） ----------
do $$
declare v text;
begin
  v := public.redact_pii('編號 091234567');
  if v = '編號 091234567' then
    insert into public.test_results values ('F23-14','PASS','9 位數字 091234567 未被遮罩（不足 10 碼手機長度），原樣保留');
  else
    insert into public.test_results values ('F23-14','FAIL','9 位數字被改寫為：'||coalesce(v, 'NULL'));
  end if;
end $$;

-- ============================================================
-- F-23 正向案例：直接呼叫 redact_pii（service_role），聯絡方式須被遮罩
-- ============================================================

-- ---------- F23-15：大陸手機 13812345678 ----------
do $$
declare v text;
begin
  v := public.redact_pii('電話 13812345678');
  if v like '%13812345678%' then
    insert into public.test_results values ('F23-15','FAIL','大陸手機未遮罩：'||coalesce(v, 'NULL'));
  elsif v like '%[已移除的聯絡方式]%' then
    insert into public.test_results values ('F23-15','PASS','大陸手機 13812345678 已遮罩');
  else
    insert into public.test_results values ('F23-15','FAIL','大陸手機遮罩標記缺失：'||coalesce(v, 'NULL'));
  end if;
end $$;

-- ---------- F23-16：台灣手機 0912345678 ----------
do $$
declare v text;
begin
  v := public.redact_pii('電話 0912345678');
  if v like '%0912345678%' then
    insert into public.test_results values ('F23-16','FAIL','台灣手機未遮罩：'||coalesce(v, 'NULL'));
  elsif v like '%[已移除的聯絡方式]%' then
    insert into public.test_results values ('F23-16','PASS','台灣手機 0912345678 已遮罩');
  else
    insert into public.test_results values ('F23-16','FAIL','台灣手機遮罩標記缺失：'||coalesce(v, 'NULL'));
  end if;
end $$;

-- ---------- F23-17：香港手機 91234567／+852 91234567 ----------
do $$
declare v text;
begin
  v := public.redact_pii('電話 91234567，+852 91234567');
  if v like '%91234567%' then
    insert into public.test_results values ('F23-17','FAIL','香港手機未遮罩：'||coalesce(v, 'NULL'));
  elsif v like '%[已移除的聯絡方式]%' then
    insert into public.test_results values ('F23-17','PASS','香港手機 91234567／+852 91234567 已遮罩');
  else
    insert into public.test_results values ('F23-17','FAIL','香港手機遮罩標記缺失：'||coalesce(v, 'NULL'));
  end if;
end $$;

-- ---------- F23-18：郵箱 ----------
do $$
declare v text;
begin
  v := public.redact_pii('郵箱 test@example.com');
  if v like '%test@example.com%' then
    insert into public.test_results values ('F23-18','FAIL','郵箱未遮罩：'||coalesce(v, 'NULL'));
  elsif v like '%[已移除的聯絡方式]%' then
    insert into public.test_results values ('F23-18','PASS','郵箱 test@example.com 已遮罩');
  else
    insert into public.test_results values ('F23-18','FAIL','郵箱遮罩標記缺失：'||coalesce(v, 'NULL'));
  end if;
end $$;

-- ---------- F23-19：手機＋郵箱混合 ----------
do $$
declare v text;
begin
  v := public.redact_pii('電話 13812345678，郵箱 a@example.com');
  if v like '%13812345678%' or v like '%a@example.com%' then
    insert into public.test_results values ('F23-19','FAIL','混合聯絡方式未完全遮罩：'||coalesce(v, 'NULL'));
  elsif v like '%[已移除的聯絡方式]%' then
    insert into public.test_results values ('F23-19','PASS','手機＋郵箱混合內容已遮罩');
  else
    insert into public.test_results values ('F23-19','FAIL','混合內容遮罩標記缺失：'||coalesce(v, 'NULL'));
  end if;
end $$;

-- ============================================================
-- D1 國碼修復（第三波）：直接呼叫 redact_pii（service_role）
-- 審查員探針 REV-L01～L04／L12 重現：無空格國碼手機須被遮罩；
-- REV-F04／F05 邊界重現：更長數字串不得被截斷遮罩。
-- ============================================================

-- ---------- F23-25：大陸手機 +8613812345678（REV-L01，無空格） ----------
do $$
declare v text;
begin
  v := public.redact_pii('加我 +8613812345678');
  if v like '%8613812345678%' then
    insert into public.test_results values ('F23-25','FAIL','+86 大陸手機未遮罩（D1 未修復）：'||coalesce(v, 'NULL'));
  elsif v like '%[已移除的聯絡方式]%' then
    insert into public.test_results values ('F23-25','PASS','大陸手機 +8613812345678（無空格）已遮罩');
  else
    insert into public.test_results values ('F23-25','FAIL','+86 大陸手機遮罩標記缺失：'||coalesce(v, 'NULL'));
  end if;
end $$;

-- ---------- F23-26：台灣手機 +886912345678（REV-L02，無空格、國際寫法去 0） ----------
do $$
declare v text;
begin
  v := public.redact_pii('加我 +886912345678');
  if v like '%886912345678%' then
    insert into public.test_results values ('F23-26','FAIL','+886 台灣手機未遮罩（D1 未修復）：'||coalesce(v, 'NULL'));
  elsif v like '%[已移除的聯絡方式]%' then
    insert into public.test_results values ('F23-26','PASS','台灣手機 +886912345678（無空格、去 0）已遮罩');
  else
    insert into public.test_results values ('F23-26','FAIL','+886 台灣手機遮罩標記缺失：'||coalesce(v, 'NULL'));
  end if;
end $$;

-- ---------- F23-27：大陸手機 008613812345678（REV-L03） ----------
do $$
declare v text;
begin
  v := public.redact_pii('加我 008613812345678');
  if v like '%008613812345678%' then
    insert into public.test_results values ('F23-27','FAIL','0086 大陸手機未遮罩（D1 未修復）：'||coalesce(v, 'NULL'));
  elsif v like '%[已移除的聯絡方式]%' then
    insert into public.test_results values ('F23-27','PASS','大陸手機 008613812345678 已遮罩');
  else
    insert into public.test_results values ('F23-27','FAIL','0086 大陸手機遮罩標記缺失：'||coalesce(v, 'NULL'));
  end if;
end $$;

-- ---------- F23-28：台灣手機 00886912345678（REV-L04，00886、去 0） ----------
do $$
declare v text;
begin
  v := public.redact_pii('加我 00886912345678');
  if v like '%00886912345678%' then
    insert into public.test_results values ('F23-28','FAIL','00886 台灣手機未遮罩（D1 未修復）：'||coalesce(v, 'NULL'));
  elsif v like '%[已移除的聯絡方式]%' then
    insert into public.test_results values ('F23-28','PASS','台灣手機 00886912345678（去 0）已遮罩');
  else
    insert into public.test_results values ('F23-28','FAIL','00886 台灣手機遮罩標記缺失：'||coalesce(v, 'NULL'));
  end if;
end $$;

-- ---------- F23-29：混合字串 +8613812345678 或 13987654321（REV-L12） ----------
do $$
declare v text;
begin
  v := public.redact_pii('+8613812345678 或 13987654321');
  if v like '%8613812345678%' or v like '%13987654321%' then
    insert into public.test_results values ('F23-29','FAIL','混合字串有手機未遮罩：'||coalesce(v, 'NULL'));
  elsif v like '%[已移除的聯絡方式]%' then
    insert into public.test_results values ('F23-29','PASS','混合字串 +86 手機與 plain 手機皆已遮罩');
  else
    insert into public.test_results values ('F23-29','FAIL','混合字串遮罩標記缺失：'||coalesce(v, 'NULL'));
  end if;
end $$;

-- ---------- F23-30：台灣國際寫法保留 0（+8860912345678／008860912345678） ----------
-- 兩支號碼分開斷言：單一「，」分隔、兩支緊鄰的數字會觸發既有限制
-- F23-LIM-02（前一支遮罩時吃掉分隔字元，後一支失去左邊界），與國碼無關，
-- 故不在同一字串內併測。
do $$
declare v text;
begin
  v := public.redact_pii('電話 +8860912345678');
  if v like '%8860912345678%' then
    insert into public.test_results values ('F23-30','FAIL','+886 保留 0 手機未遮罩：'||coalesce(v, 'NULL'));
    return;
  end if;
  v := public.redact_pii('電話 008860912345678');
  if v like '%008860912345678%' then
    insert into public.test_results values ('F23-30','FAIL','00886 保留 0 手機未遮罩：'||coalesce(v, 'NULL'));
    return;
  end if;
  insert into public.test_results values ('F23-30','PASS','台灣手機 +8860912345678／008860912345678（保留 0）已遮罩');
end $$;

-- ---------- F23-31：國碼加分隔符（+86-13812345678／+886 912345678） ----------
do $$
declare v text;
begin
  v := public.redact_pii('電話 +86-13812345678，+886 912345678');
  if v like '%13812345678%' or v like '%912345678%' then
    insert into public.test_results values ('F23-31','FAIL','國碼加分隔符手機未遮罩：'||coalesce(v, 'NULL'));
  elsif v like '%[已移除的聯絡方式]%' then
    insert into public.test_results values ('F23-31','PASS','國碼手機 +86-13812345678／+886 912345678（分隔符）已遮罩');
  else
    insert into public.test_results values ('F23-31','FAIL','國碼分隔符寫法遮罩標記缺失：'||coalesce(v, 'NULL'));
  end if;
end $$;

-- ---------- F23-32：邊界——更長數字串不得截斷（REV-F05／+86 後 12 碼） ----------
do $$
declare v text;
begin
  v := public.redact_pii('編號 09123456789');
  if v <> '編號 09123456789' then
    insert into public.test_results values ('F23-32','FAIL','11 位 09 開頭數字被截斷遮罩：'||coalesce(v, 'NULL'));
    return;
  end if;
  v := public.redact_pii('電話 +86138123456789');
  if v <> '電話 +86138123456789' then
    insert into public.test_results values ('F23-32','FAIL','+86 後 12 碼數字被截斷遮罩：'||coalesce(v, 'NULL'));
    return;
  end if;
  insert into public.test_results values ('F23-32','PASS','更長數字串（09123456789／+86138123456789）未被截斷遮罩，原樣保留');
end $$;

-- ---------- F23-33：邊界——裸 9 位數字／裸國碼不誤判 ----------
-- 去 0 形式只在有國碼前綴時成立：裸 912345678（9 位）須保留；不含「+」的
-- 裸國碼 8613812345678 亦須保留（與香港模式只認 +852 一致）；12 位數字
-- 138123456789（REV-F04）不得截斷。
do $$
declare v text;
begin
  v := public.redact_pii('編號 912345678');
  if v <> '編號 912345678' then
    insert into public.test_results values ('F23-33','FAIL','裸 9 位數字 912345678 被誤判遮罩：'||coalesce(v, 'NULL'));
    return;
  end if;
  v := public.redact_pii('編號 8613812345678');
  if v <> '編號 8613812345678' then
    insert into public.test_results values ('F23-33','FAIL','裸國碼 8613812345678 被誤判遮罩：'||coalesce(v, 'NULL'));
    return;
  end if;
  v := public.redact_pii('編號 138123456789');
  if v <> '編號 138123456789' then
    insert into public.test_results values ('F23-33','FAIL','12 位數字 138123456789 被截斷遮罩：'||coalesce(v, 'NULL'));
    return;
  end if;
  insert into public.test_results values ('F23-33','PASS','裸 9 位數字／裸國碼／12 位數字皆未被誤判，原樣保留');
end $$;

-- ---------- F23-LIM-01：已知限制（F-20）——帶空格手機不在遮罩範圍 ----------
-- 行為確認（非缺陷斷言）：「138 1234 5678」目前原文存入，屬已記載的
-- best-effort 限制（見 0008 註解／TEST_PLAN.md T-REV-19(d)）；本案例只記錄
-- 現行行為，若未來擴充遮罩模式，本案例須改為要求遮罩。
do $$
declare v text;
begin
  v := public.redact_pii('電話 138 1234 5678');
  if v = '電話 138 1234 5678' then
    insert into public.test_results values ('F23-LIM-01','PASS','已知限制行為確認：帶空格手機 138 1234 5678 目前原文保留（F-20 best-effort 範圍外，未宣稱消除）');
  else
    insert into public.test_results values ('F23-LIM-01','FAIL','帶空格手機行為與記載不一致，現值：'||coalesce(v, 'NULL'));
  end if;
end $$;

-- ---------- F23-LIM-02：已知限制——單一分隔字元緊鄰的兩支手機，第二支漏判 ----------
-- 行為確認（非缺陷斷言）：「13812345678，13987654321」中前一支遮罩時，
-- 其右邊界 ([^0-9]|$) 會吃掉分隔字元「，」，後一支失去左邊界而原文保留。
-- 以舊模式（修復前 0008）重現相同行為，屬既有結構限制（PostgreSQL POSIX
-- regex 無 lookahead），非 D1 修復引入；本案例只記錄現行行為，若未來
-- 重構邊界處理，本案例須改為要求兩支皆遮罩。
do $$
declare v text;
begin
  v := public.redact_pii('電話 13812345678，13987654321');
  if v = '電話 [已移除的聯絡方式]，13987654321' then
    insert into public.test_results values ('F23-LIM-02','PASS','已知限制行為確認：單一「，」分隔的兩支手機，第二支目前原文保留（既有邊界結構限制，舊模式亦然）');
  else
    insert into public.test_results values ('F23-LIM-02','FAIL','分隔緊鄰雙手機行為與記載不一致，現值：'||coalesce(v, 'NULL'));
  end if;
end $$;

-- ============================================================
-- F-23 端到端：profiles 寫入觸發器（tester 以 E 身份；INSERT 分支以 service_role）
-- ============================================================

-- ---------- F23-20：INSERT 分支——service_role 新增 profiles 列含手機 bio → 遮罩 ----------
-- profiles 無使用者 INSERT 政策，INSERT 分支只走 service_role／註冊流程；
-- 此處驗證觸發器 INSERT 分支本身（先刪 E 的自動建立列再重建）。
\c chasing_test_f23 service_role
do $$
declare v_bio text;
begin
  delete from public.profiles where user_id = '55555555-5555-5555-5555-555555555555';
  insert into public.profiles (user_id, nickname, bio)
  values ('55555555-5555-5555-5555-555555555555', 'E', '電話 13812345678');
  select bio into v_bio from public.profiles where user_id = '55555555-5555-5555-5555-555555555555';
  if v_bio like '%13812345678%' then
    insert into public.test_results values ('F23-20','FAIL','INSERT 分支 bio 手機未遮罩：'||coalesce(v_bio, 'NULL'));
  elsif v_bio like '%[已移除的聯絡方式]%' then
    insert into public.test_results values ('F23-20','PASS','INSERT 分支：service_role 新增 profiles 列含手機 bio 已遮罩');
  else
    insert into public.test_results values ('F23-20','FAIL','INSERT 分支 bio 遮罩標記缺失：'||coalesce(v_bio, 'NULL'));
  end if;
end $$;

-- ---------- F23-21：UPDATE 分支——E 的 bio 含手機＋郵箱 → 遮罩 ----------
\c chasing_test_f23 tester
do $$
declare v_bio text;
begin
  perform set_config('app.current_user', '55555555-5555-5555-5555-555555555555', false);
  update public.profiles set bio = '電話 13812345678，郵箱 a@example.com' where user_id = '55555555-5555-5555-5555-555555555555';
  select bio into v_bio from public.profiles where user_id = '55555555-5555-5555-5555-555555555555';
  if v_bio like '%13812345678%' or v_bio like '%a@example.com%' then
    insert into public.test_results values ('F23-21','FAIL','UPDATE 分支 bio 聯絡方式未遮罩：'||coalesce(v_bio, 'NULL'));
  elsif v_bio like '%[已移除的聯絡方式]%' then
    insert into public.test_results values ('F23-21','PASS','UPDATE 分支：E 的 bio 含手機＋郵箱已遮罩');
  else
    insert into public.test_results values ('F23-21','FAIL','UPDATE 分支 bio 遮罩標記缺失：'||coalesce(v_bio, 'NULL'));
  end if;
end $$;

-- ---------- F23-22：UPDATE 分支——E 的 nickname 含郵箱 → 遮罩 ----------
do $$
declare v_nick text;
begin
  perform set_config('app.current_user', '55555555-5555-5555-5555-555555555555', false);
  update public.profiles set nickname = '聯絡 test@example.com' where user_id = '55555555-5555-5555-5555-555555555555';
  select nickname into v_nick from public.profiles where user_id = '55555555-5555-5555-5555-555555555555';
  if v_nick like '%test@example.com%' then
    insert into public.test_results values ('F23-22','FAIL','UPDATE 分支 nickname 郵箱未遮罩：'||coalesce(v_nick, 'NULL'));
  elsif v_nick like '%[已移除的聯絡方式]%' then
    insert into public.test_results values ('F23-22','PASS','UPDATE 分支：E 的 nickname 含郵箱已遮罩');
  else
    insert into public.test_results values ('F23-22','FAIL','UPDATE 分支 nickname 遮罩標記缺失：'||coalesce(v_nick, 'NULL'));
  end if;
end $$;

-- ---------- F23-23：UPDATE 分支——E 的正常 bio 原樣存入（誤判端到端對照） ----------
do $$
declare v_bio text;
begin
  perform set_config('app.current_user', '55555555-5555-5555-5555-555555555555', false);
  update public.profiles set bio = 'IVE 安俞真 DIVE 生日 1996-09-01，D+96', nickname = '안유진' where user_id = '55555555-5555-5555-5555-555555555555';
  select bio into v_bio from public.profiles where user_id = '55555555-5555-5555-5555-555555555555';
  if v_bio = 'IVE 安俞真 DIVE 生日 1996-09-01，D+96' then
    insert into public.test_results values ('F23-23','PASS','端到端：含藝人名稱／生日／D+96 的正常 bio 原樣存入，未被誤判遮罩');
  else
    insert into public.test_results values ('F23-23','FAIL','端到端：正常 bio 被改寫為：'||coalesce(v_bio, 'NULL'));
  end if;
end $$;

-- ---------- F23-24：匿名讀取——只能看到遮罩後的值 ----------
-- 先由 E 寫入含手機的 bio，再以 anon 角色讀取（授權＋RLS 雙層）。
do $$
declare v_bio text;
begin
  perform set_config('app.current_user', '55555555-5555-5555-5555-555555555555', false);
  update public.profiles set bio = '電話 13812345678' where user_id = '55555555-5555-5555-5555-555555555555';
end $$;
\c chasing_test_f23 anon
do $$
declare v_bio text;
begin
  select bio into v_bio from public.profiles where user_id = '55555555-5555-5555-5555-555555555555';
  if v_bio like '%13812345678%' then
    insert into public.test_results values ('F23-24','FAIL','匿名仍讀到 bio 原文手機號：'||coalesce(v_bio, 'NULL'));
  elsif v_bio like '%[已移除的聯絡方式]%' then
    insert into public.test_results values ('F23-24','PASS','匿名讀取 E 的 bio 只看到遮罩後的值，原文手機號不可得');
  else
    insert into public.test_results values ('F23-24','FAIL','匿名讀取 bio 既無原文亦無遮罩標記：'||coalesce(v_bio, 'NULL'));
  end if;
end $$;
\c chasing_test_f23 tester
-- 還原 E 的 bio／nickname（避免影響後續套件）
do $$
begin
  perform set_config('app.current_user', '55555555-5555-5555-5555-555555555555', false);
  update public.profiles set bio = null, nickname = 'No.1' where user_id = '55555555-5555-5555-5555-555555555555';
end $$;

-- ============================================================
-- D1 國碼修復（第三波）端到端：國碼手機經 profiles 寫入觸發器
-- 審查員探針 REV-E01／E02／E03 重現：INSERT／UPDATE／匿名讀取。
-- ============================================================

-- ---------- F23-34：INSERT 分支——service_role 新增 profiles 列含 +86 bio → 遮罩（REV-E01） ----------
\c chasing_test_f23 service_role
do $$
declare v_bio text;
begin
  delete from public.profiles where user_id = '55555555-5555-5555-5555-555555555555';
  insert into public.profiles (user_id, nickname, bio)
  values ('55555555-5555-5555-5555-555555555555', 'E', '加我 +8613812345678');
  select bio into v_bio from public.profiles where user_id = '55555555-5555-5555-5555-555555555555';
  if v_bio like '%8613812345678%' then
    insert into public.test_results values ('F23-34','FAIL','INSERT 分支 bio 內 +86 手機未遮罩（D1 未修復）：'||coalesce(v_bio, 'NULL'));
  elsif v_bio like '%[已移除的聯絡方式]%' then
    insert into public.test_results values ('F23-34','PASS','INSERT 分支：service_role 新增 profiles 列含 +86 手機 bio 已遮罩');
  else
    insert into public.test_results values ('F23-34','FAIL','INSERT 分支 +86 bio 遮罩標記缺失：'||coalesce(v_bio, 'NULL'));
  end if;
end $$;

-- ---------- F23-35：UPDATE 分支——E 的 bio 含 +886 手機 → 遮罩（REV-E02） ----------
\c chasing_test_f23 tester
do $$
declare v_bio text;
begin
  perform set_config('app.current_user', '55555555-5555-5555-5555-555555555555', false);
  update public.profiles set bio = '加我 +886912345678' where user_id = '55555555-5555-5555-5555-555555555555';
  select bio into v_bio from public.profiles where user_id = '55555555-5555-5555-5555-555555555555';
  if v_bio like '%886912345678%' then
    insert into public.test_results values ('F23-35','FAIL','UPDATE 分支 bio 內 +886 手機未遮罩（D1 未修復）：'||coalesce(v_bio, 'NULL'));
  elsif v_bio like '%[已移除的聯絡方式]%' then
    insert into public.test_results values ('F23-35','PASS','UPDATE 分支：E 的 bio 含 +886 手機已遮罩');
  else
    insert into public.test_results values ('F23-35','FAIL','UPDATE 分支 +886 bio 遮罩標記缺失：'||coalesce(v_bio, 'NULL'));
  end if;
end $$;

-- ---------- F23-36：匿名讀取——含 +886 手機的 bio 只看到遮罩後的值（REV-E03） ----------
\c chasing_test_f23 anon
do $$
declare v_bio text;
begin
  select bio into v_bio from public.profiles where user_id = '55555555-5555-5555-5555-555555555555';
  if v_bio like '%886912345678%' then
    insert into public.test_results values ('F23-36','FAIL','匿名仍讀到 bio 原文 +886 手機號（D1 外洩未修復）：'||coalesce(v_bio, 'NULL'));
  elsif v_bio like '%[已移除的聯絡方式]%' then
    insert into public.test_results values ('F23-36','PASS','匿名讀取 E 的 bio 只看到遮罩後的值，原文 +886 手機號不可得');
  else
    insert into public.test_results values ('F23-36','FAIL','匿名讀取 bio 既無原文亦無遮罩標記：'||coalesce(v_bio, 'NULL'));
  end if;
end $$;
\c chasing_test_f23 tester
-- 還原 E 的 bio／nickname（避免影響後續套件）
do $$
begin
  perform set_config('app.current_user', '55555555-5555-5555-5555-555555555555', false);
  update public.profiles set bio = null, nickname = 'No.1' where user_id = '55555555-5555-5555-5555-555555555555';
end $$;

-- ============================================================
-- B06（N-06）：user_preferences INSERT 自帶 created_at 強制覆寫
-- ============================================================

-- ---------- B06-01：使用者 INSERT 自帶過去日期 2020-01-01 → 被覆寫為 now() ----------
do $$
declare v_ts timestamptz; t0 timestamptz := now();
begin
  perform set_config('app.current_user', '66666666-6666-6666-6666-666666666666', false);
  insert into public.user_preferences (user_id, created_at)
  values ('66666666-6666-6666-6666-666666666666', '2020-01-01 00:00:00+00');
  select created_at into v_ts from public.user_preferences where user_id = '66666666-6666-6666-6666-666666666666';
  if v_ts = '2020-01-01 00:00:00+00' then
    insert into public.test_results values ('B06-01','FAIL','user_preferences 自帶 2020-01-01 存入未被覆寫（N-06 未修復）');
  elsif v_ts > t0 - interval '10 minutes' and v_ts < t0 + interval '1 minute' then
    insert into public.test_results values ('B06-01','PASS','user_preferences INSERT 自帶 2020-01-01 已被覆寫為 now()（存入 '||v_ts::text||'）');
  else
    insert into public.test_results values ('B06-01','FAIL','user_preferences 存入值不在 now() 容許範圍內：'||coalesce(v_ts::text, 'NULL'));
  end if;
exception when others then
  insert into public.test_results values ('B06-01','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B06-02：使用者 INSERT 自帶未來日期 2030-06-01 → 被覆寫為 now() ----------
do $$
declare v_ts timestamptz; t0 timestamptz := now();
begin
  perform set_config('app.current_user', '77777777-7777-7777-7777-777777777777', false);
  insert into public.user_preferences (user_id, created_at)
  values ('77777777-7777-7777-7777-777777777777', '2030-06-01 00:00:00+00');
  select created_at into v_ts from public.user_preferences where user_id = '77777777-7777-7777-7777-777777777777';
  if v_ts = '2030-06-01 00:00:00+00' then
    insert into public.test_results values ('B06-02','FAIL','user_preferences 自帶未來日期 2030-06-01 存入未被覆寫（N-06 未修復）');
  elsif v_ts > t0 - interval '10 minutes' and v_ts < t0 + interval '1 minute' then
    insert into public.test_results values ('B06-02','PASS','user_preferences INSERT 自帶未來日期 2030-06-01 已被覆寫為 now()（存入 '||v_ts::text||'）');
  else
    insert into public.test_results values ('B06-02','FAIL','user_preferences 存入值不在 now() 容許範圍內：'||coalesce(v_ts::text, 'NULL'));
  end if;
exception when others then
  insert into public.test_results values ('B06-02','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B06-03：service_role INSERT 自帶 created_at → 原值存入（豁免） ----------
\c chasing_test_f23 service_role
do $$
declare v_ts timestamptz;
begin
  insert into public.user_preferences (user_id, created_at)
  values ('88888888-8888-8888-8888-888888888888', '2020-01-01 00:00:00+00');
  select created_at into v_ts from public.user_preferences where user_id = '88888888-8888-8888-8888-888888888888';
  if v_ts = '2020-01-01 00:00:00+00' then
    insert into public.test_results values ('B06-03','PASS','service_role INSERT 自帶 2020-01-01 原值存入（豁免正確）');
  else
    insert into public.test_results values ('B06-03','FAIL','service_role 豁免失效，存入值被改寫為：'||coalesce(v_ts::text, 'NULL'));
  end if;
exception when others then
  insert into public.test_results values ('B06-03','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B06-04：物件檢查——覆寫觸發器確實掛在 user_preferences 上 ----------
do $$
declare n int;
begin
  select count(*) into n from pg_trigger
  where tgname = 'trg_user_preferences_force_created_at'
    and tgrelid = 'public.user_preferences'::regclass
    and tgenabled = 'O';
  if n = 1 then
    insert into public.test_results values ('B06-04','PASS','trg_user_preferences_force_created_at 已掛在 user_preferences 上且啟用中');
  else
    insert into public.test_results values ('B06-04','FAIL','覆寫觸發器未找到或未啟用，筆數='||n::text);
  end if;
end $$;

-- ---------- B06-05：正常 INSERT（不帶 created_at）不受影響 ----------
\c chasing_test_f23 tester
do $$
declare v_ts timestamptz; t0 timestamptz := now();
begin
  perform set_config('app.current_user', '99999999-9999-9999-9999-999999999999', false);
  insert into public.user_preferences (user_id, theme_mode)
  values ('99999999-9999-9999-9999-999999999999', 'dark');
  select created_at into v_ts from public.user_preferences where user_id = '99999999-9999-9999-9999-999999999999';
  if v_ts > t0 - interval '10 minutes' and v_ts < t0 + interval '1 minute' then
    insert into public.test_results values ('B06-05','PASS','正常 INSERT（不帶 created_at）仍以 now() 寫入，不受觸發器影響');
  else
    insert into public.test_results values ('B06-05','FAIL','正常 INSERT 的 created_at 不在 now() 容許範圍內：'||coalesce(v_ts::text, 'NULL'));
  end if;
exception when others then
  insert into public.test_results values ('B06-05','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ============================================================
-- CHASING V0.2 — migration 0015（SEC-10 最小安全修復）
-- 批准：HQ-PM-D22（G-4 跨日重申請）、HQ-PM-D23（canonical 並行
--   relink 幽靈稽核）、HQ-PM-D24（R-35 測試隔離，見測試檔，
--   本 migration 不含測試改動）；工程基線 cc21c079，分支 HEAD dade8436。
-- 範圍：僅以下兩項 schema 修復；禁止改寫 0001–0014；D11 及其他未批准
--   參數（K=2、U-01～U-04 等）一律凍結；不動採集器、活動資料、Actions。
-- 回滾：forward-fix 原則——回滾＝新 migration，不得寫可執行 down migration。
--   本檔以單一交易套用（Supabase 慣例）；損壞版單交易滾回演練見 MC-25／26。
-- ============================================================

-- ------------------------------------------------------------
-- 1. G-4（HQ-PM-D22，D20-I-04 主選 M-1）：收窄 uq_conversations_open 謂詞
-- 0003 L216–218 原謂詞 status <> 'closed' 把 declined 亦視為「未關閉」，
-- declined 後次日重申請被 23505 擋下（D20 §2.4 驗證屬實）。
-- 新謂詞 status IN ('pending','accepted')，與情境守衛步驟 5 的未結束定義
-- （0013／0014：status in ('pending','accepted')）一致。
-- 安全不變性：同日重申請仍由守衛步驟 6（四態皆計，closed 仍計）擋下，
-- 每對每情境每日 1 條不變；pending／accepted 跨日仍被本索引擋下（B07-14s）。
-- ------------------------------------------------------------
drop index if exists public.uq_conversations_open;
create unique index uq_conversations_open
  on public.conversations (post_id, initiator_id)
  where status in ('pending', 'accepted');

comment on index public.uq_conversations_open is
  'SEC-10（D22／M-1）：未結束對話每組（帖子、申請人）唯一；未結束 = pending／accepted，與情境守衛步驟 5 一致。declined／closed 不再佔位，次日重申請放行；同日重申請仍由守衛步驟 6 日計數擋下。';

-- ------------------------------------------------------------
-- 2. Canonical 並行 relink 幽靈稽核（HQ-PM-D23，D20-I-03）
-- 0014 的 guard_event_context_aliases() 同時掛為 BEFORE INSERT 觸發器：
-- ON CONFLICT DO NOTHING 的落敗者仍會觸發 BEFORE 觸發器寫入
-- event.alias.created 稽核列，隨後主 INSERT 被丟棄——稽核斷言了一個
-- 不存在的映射（D20-I-02 附帶；MC-24 別名列／稽核列筆數不一致）。
-- 最小修復：別名 INSERT 的稽核寫入改 AFTER INSERT 觸發器——衝突未寫入
-- 的列不觸發 AFTER 觸發器，循序與並行兩路幽靈列皆根除；UPDATE／DELETE
-- 拒絕保留 BEFORE 觸發器。函數本體不動（與觸發時機無關：INSERT 分支寫
-- 稽核、UPDATE／DELETE 分支拋錯，兩種時機皆適用），故不新增函數。
-- 0014 L~640 註解所稱「並行落敗者仍可能留 1 筆幽靈列」自本檔起失效。
-- ------------------------------------------------------------
drop trigger if exists trg_event_context_aliases_guard on public.event_context_aliases;

create trigger trg_event_context_aliases_guard
  before update or delete on public.event_context_aliases
  for each row execute function public.guard_event_context_aliases();

create trigger trg_event_context_aliases_audit
  after insert on public.event_context_aliases
  for each row execute function public.guard_event_context_aliases();

comment on trigger trg_event_context_aliases_audit on public.event_context_aliases is
  'SEC-10（D23／D20-I-03）：別名 INSERT 稽核改 AFTER 觸發器，僅實際寫入的列才產生 event.alias.created 稽核列，ON CONFLICT 落敗者不再留幽靈列；UPDATE／DELETE 拒絕仍由 BEFORE 觸發器 trg_event_context_aliases_guard 負責。';

# SEC08-03 夾具重設範圍 — V02-SEC-08 第二階段（0013 實作前置）

> 任務：V02-SEC-08 第二階段，migration 0013 實作員（SEC08-01＋SEC08-02＋SEC08-03）。
> 性質：**實作前範圍文件**。依協調員定案 D-6，先寫範圍再動手改夾具與測試。
> 基準：分支 `v0.2-accounts-sync` HEAD `00515f782d4360e6e3db6f66be66718ef4311fc3`
> （2026-12-03 以 `git ls-remote` 核對；main `c9a49c72`）。
> 依據：`sec08/01-context-model.md` §6、`sec08/02-f09-revoke-plan.md` §7／§10、
> 協調員定案 D-1～D-7（任務書）。
> 凍結：migration 0001–0012 不動。實作前 blob SHA（`git hash-object`，2026-12-03 記錄）：
>
> | 檔 | SHA |
> |---|---|
> | 0001 | 9d8d3937473e990558916892ce2ee294de8f7007 |
> | 0002 | aaa03983d3927917d627610c468e79a89b172925 |
> | 0003 | 784fb423bb1f98daae7a88ca9ba25fced581be4f |
> | 0004 | 962eb1b820d31bdc71eb12b6d1bc19357d529a86 |
> | 0005 | 1f06d50ac36dd992e0c75ffe955fdde7d3ee3ee3 |
> | 0006 | 7953a7083478841fbdb886e8af9db8c1715f9c1f |
> | 0007 | 9d1923f6e3777204ccb49341ade8a4232fbffd94 |
> | 0008 | c69f85618d145aabfba521f951dc79b35a0b7e33 |
> | 0009 | 28bdfa6d6b13cd287ff4bac6494b18dece6e09c4 |
> | 0010 | 99a003caa8d331b6dff61a27ffb3a65ce88df47e |
> | 0011 | 58ee58b5b7f601dbc0d40b1ede58ec9d216c5b05 |
> | 0012 | 51c15884792c0540dff7fe0664f9e126906cf7cb |
>
> 實作後須再核對 12/12 一致，違者停下回報。

## §1 總原則

- 情境化計數上線後，**同一對、同一情境、同一 UTC 日只能成功建立 1 條對話**，
  且 pending／accepted 視為未結束（跨日亦擋）、declined／closed 只解除未結束檢查、
  不退回當日額度。凡既有測試在同一日、同一對、同一情境重複建立對話者，
  皆須重設，否則實作即破壞回歸。
- 重設方式優先順序：(1) 為既有帖子指定互不相同的情境鍵，保留既有覆蓋；
  (2) 換用另一對／另一帖子（不影響斷言本意時）；(3) 以 service_role 回填昨日
  日期建立夾具（僅限無法以 (1)(2) 解決者，且須避開 R-35 的 audit_log 精確計數）。
- 新夾具的對、情境鍵、UUID 須全庫 grep 確認無重用（見 §7）。
- 本文件只列範圍；實際改動以各測試檔的註解為準，每處改動註明原因與覆蓋移交。

## §2 `dbtest/02b-fixtures.sql`（夾具正本，兩庫共用）

| 改動 | 內容 | 理由 |
|---|---|---|
| P1–P5 指定情境鍵 | **不在 02b 寫**；改由新增 `02c-pair-context.sql` 在 B07 庫單獨寫入 `event_id`：`test-ctx-p1`～`test-ctx-p5`（`update … set event_id = case id … end`，02b 之後、基線回歸之前，rebuild-b07.sh 的 build_db 第 6 參數） | D-6／01 §6：五帖各取不同情境鍵，C1–C5（B→A 同日 5 條）全部合法、無須重設。`test-ctx-*` 為合成鍵，全庫無重用。**修正（實作時發現）**：對照庫（0001–0012）沒有 `posts.event_id` 欄位，寫入 02b 會使對照庫建庫失敗（`column "event_id" does not exist`），故拆檔只跑 B07 庫 |
| P6／P7 不動 | `event_id` 保持 NULL | 兩帖皆 pending、夾具無對話；NULL 即 fallback 獨立鍵（D-3），不影響既有測試 |
| C1–C5 不動 | B→A、對 P1–P5、狀態流轉不變 | 情境鍵不同後全部合法 |
| 其餘不動 | 領取碼、通知、稽核、訊息、集合、舉報皆不動 | 與情境無關 |

## §3 `dbtest/03-rls-tests.sql`（C6／C8 為情境化後的直接衝突點）

| 改動 | 內容 | 理由 |
|---|---|---|
| C6（R-15／16／18／19）換帖＋換發起人 | 帖子 P4→P3、發起人 B→C、非參與者 C→B；斷言本意不變（申請人自接被拒、帖主接受成功、非參與者讀／改皆 0 列） | B→A 在 P4 同日已被 C4（closed）佔用當日額度，tester 建立即被 `[F14_CTX_DAILY]` 擋下。C→A 在 P3 無既有同對同情境對話；R-64（C→A 在 P1）、R-74（C→A 在 P2）、R-84（C→A 在 P4／P5）皆不受影響；G-05 的 A 對話總數仍為 7 |
| C8（R-47）改為 service_role 回填昨日 | 在 R-47 段落前加 service_role 段，以 `created_at = now() - interval '1 day'` 建立 C8（B→A、P5、pending），再切回 tester 由 A 拒絕；重申請改為正確的 B→A（原寫 initiator=A／owner=B，owner 非作者、本就被 F-02 擋下，測試通過原因與 S6 無關）；註解更新：重申請現由情境日計數（C5 當日 closed 仍計）擋下，唯一索引退為縱深防禦，S6 跨日覆蓋另見新增 B07-14s | tester 同日建立 C8 即被 `[F14_CTX_DAILY]` 擋下（C5 當日 closed 仍計），段落無法起手。回填昨日使 C8 不佔今日額度；service_role 建立寫入 1 列 audit_log（actor_id NULL），位置在 R-35（audit_log 精確計數 1 筆）之後，不影響 R-35 |
| R-20（M1）換帖＋換發起人 | 帖子 P4→P1、發起人 A→C、owner B→A；斷言不變（直接寫入 accepted＋揭露時間被拒） | 同 C6：B→A 在 P4 同日已被 C4 佔用，情境守衛會先於狀態守衛擋下，狀態守衛覆蓋即消失。C→A 在 P1 無既有同對對話，情境守衛放行、狀態守衛拒絕，保留 M1 覆蓋 |
| R-50／R-53 改為暫停期否定測試 | 寫入被拒（訊息須含 `permission denied`）、`count(*)=0`；註解註明原預期「合法評價可寫入」移交 V0.4 驗收（02 §7.6） | 02 §7.1；00b 鏡像收回 tester 的 reviews INSERT |
| R-51 改寫分流 | tester 段改為「第一筆即被拒（42501）、`count(*)=0`」；唯一約束覆蓋移交新增 R-51-SR（10 號檔） | 02 §7.2；R-50 改寫後已無第一筆，「重複」前提不成立 |
| R-52／R-54 保留否定方向 | 仍 PASS（拒絕）；加訊息斷言須含 `permission denied`；註解更新為「暫停期間由權限層拒絕；`was_accepted` 邏輯本身由 B07-09c／09d 與 V0.4 驗收承接」 | 02 §7.3 |
| 其餘不動 | R-71／72／73／74、C6 以外的對話段落不動（已逐項核對：情境守衛放行、原守衛拒絕理由不變） | R-71（B→C 在 P1）、R-72（三帖皆無既有同對對話）、R-73（無主帖）、R-74（C→A 在 P2 為首次）皆無同對同情境既有列 |

## §4 `dbtest/07-s2-tests.sql`

| 改動 | 內容 | 理由 |
|---|---|---|
| R-62／R-63 換帖＋換發起人 | 帖子 P4→P1（R-62）／P2（R-63）、發起人 B→D、owner 保持 A；斷言與訊息結構檢查不變 | 同 R-20：B→A 在 P4 同日已被 C4 佔用，情境守衛會先於狀態守衛擋下。D→A 在 P1／P2 無既有同對對話（D 與 A 尚無對話，06 結束時已清理），情境守衛放行、狀態守衛拒絕，保留 S2 覆蓋。（註：原 P6 案經探針證實亦為正確拒絕——同一守衛內狀態檢查先於 F-02；改用已發布帖子僅為求穩健） |
| R-64 不動 | C→A 在 P1（0022） | 首次同對同情境對話，放行 |

## §5 `dbtest/08-round6-tests.sql`

| 改動 | 內容 | 理由 |
|---|---|---|
| R-82／R-83 對話段落不動 | 0040（B→A 在 0034 帖）、0033（C→A 在 0034 帖）維持原樣 | 同帖不同對，各自計數；0034 帖 `event_id` 為 NULL（fallback 獨立鍵），不影響 |
| R-82／R-83 reviews 段改寫分流 | tester 段改為「寫入被拒（42501），且以 service_role 查核該 `(conversation, reviewer)` 無列」；遮罩／正常寫入覆蓋移交新增 R-82-SR／R-83-SR（同檔 service_role 段，重用 0040／0033 對話，寫入後以 service_role 刪除該列清理） | 02 §7.2 |
| R-85 更新 | SECURITY DEFINER 清單 16→17（新增 `guard_conversation_context_daily_limit`，字母序在 `guard_conversation_daily_limit` 之前）；註解更新為 0001–0013；「守衛函數不得為 DEFINER」檢查清單加 `guard_post_event_link`（普通函數），排除說明加情境守衛（DEFINER 屬設計，與三個每日上限守衛同理） | 01 §5.3／02 §4.3；0013 新增 2 函數、僅情境守衛為 DEFINER |

## §6 `dbtest/10-round6c-tests.sql`

| 改動 | 內容 | 理由 |
|---|---|---|
| R-96（0091）換帖＋換發起人 | 對話帖 0034→P1（`aaaaaaaa-0001-…`），發起人 C→D；註解更新為「D 與 A 尚無對話」 | C→A 在 0034 帖同日已被 0033（closed）佔用當日額度。P6 不可用（pending，未發布，F-02 先擋下——第一輪重建實測）。D→A 在 P1 無既有同對對話，情境守衛放行 |
| R-99（0096）換帖＋換發起人 | 對話帖 0034→P2，發起人 B→D（接受→關閉流程不變）；評價改為 A 評 D；reviews 段改為否定測試（寫入被拒 42501、無列寫入），註解登記 `force_created_at_now` 覆寫覆蓋移交 V0.4 驗收；B07-09b 同步改為 D 評 A | B→A 在 0034 帖同日已被 0040（closed）佔用。P6 不可用（pending）。D→A 在 P2 無既有同對對話 |
| R-101 對話換帖 | 對話帖 P3→P5（`aaaaaaaa-0005-…`）；其餘八表不動 | C6 已佔用 P3（C→A、accepted 未關閉），舊 per-post 未結束唯一索引會擋下同帖同對第二條未結束對話；第一輪重建 R-101 因此 FAIL 且整個 DO 區塊回滾，連帶 R-102／R-51-SR。P5 的 0032 已關閉，無衝突 |
| R-51-SR 新增 | 置於 R-101 之後（service_role 段）：對同一 `(conversation_id, reviewer_id)`（0032，A）再寫一筆，須報唯一約束違反（23505），列數仍為 1 | 02 §7.2；重用 R-101 已寫入的列，不須新夾具 |
| R-102 拆分改寫 | reviews 段移出九表清單，改為獨立 BEGIN／EXCEPTION 子塊內的否定測試（寫入被拒 42501）；其餘八表保留原預期；對話 0094 改用 R-101 的已發布帖 0093（`aaaaaaaa-0093-…`）而非 P5；最終 `bad` 累計移除 reviews 項，訊息更新為八表＋reviews 已拒 | 02 §7.1／§9.5。C→A 在 P5 同日已被 0032（closed）佔用；0093 帖已發布、作者 A、無既有（C,A）對話。42501 不得中斷整個 DO 區塊 |

## §7 `dbtest/05-grant-check.sql`（F-09 授權層探針，首選位置，02 §6.0）

| 改動 | 內容 | 理由 |
|---|---|---|
| Setup（檔首 service_role 段） | 以 service_role 在 C4 寫入 2 列探針評價（A 評 B 5 星「準時面交」、B 評 A 5 星），即 R-50／R-53 原應寫入的列；檔尾 service_role 段清理刪除此 2 列 | G-17 故意重用（C4，A）對：已收權限時報 42501，未收權限時報唯一約束 23505，兩種錯誤可區分；G-20 須讀到 ≥2 列。清理使後續檔案（06／08／10／16）看不到殘留列 |
| F09-PAUSE-02 新增 | tester 段，置於 G-17 之前：斷言 `has_table_privilege('tester','public.reviews','INSERT') = false`，以 tester 對 C4 嘗試 INSERT（A 評 B，同款）須報 `permission denied`（42501），列數仍為 1 | 02 §6.5；鏡像生效證明，失效時後續 tester 段否定測試皆不可信 |
| G-17 新增 | authenticated 段（身份 A）：斷言 `has_table_privilege('authenticated','public.reviews','INSERT') = false`，合法評價（C4，A 評 B）須報 `permission denied`（42501），列數仍為 1 | 02 §6.1；暫停本身的唯一生產驗證。對照庫（無 0013）預期 FAIL（報 23505），屬預期差異 |
| G-18 新增 | anon 段：斷言 `has_table_privilege('anon','public.reviews','INSERT') = false`，寫入須報 `permission denied`（42501），列數仍為 1 | 02 §6.2；回歸對照 |
| G-19 新增 | service_role 段（自包含探針）：新建探針帖＋探針對話（接受→關閉，`was_accepted=true`），INSERT 評價成功、內文原樣、`created_at` 自帶值原值存入；清理依序刪除評價列→對話→帖子，三表筆數恢復探針前狀態 | 02 §6.3；管理／匯入路徑仍通的早期對照 |
| G-20 新增 | authenticated 主段＋anon 附段（仿 G-15 雙段 upsert 寫法）：斷言 SELECT 權限為 true，SELECT reviews 至少看到 setup 的 2 列，且 A 評 B 的 `stars = 5` | 02 §6.4；公開讀不變的誤傷檢查 |

## §8 `dbtest/16-b07-tests.sql`（情境化 B07-14f～14t＋F-09 改寫）

| 改動 | 內容 | 理由 |
|---|---|---|
| U2 的 16 篇帖子指定情境鍵 | service_role INSERT 時各寫入不同 `event_id`：`test-ctx-u2-01`～`test-ctx-u2-16` | D-6／01 §6：B07-14d（U1→U2 同日 15 條、16 篇帖子）須 16 個互不相同的情境鍵，否則第 2 條起即被情境守衛拒絕 |
| B07-09a／09g 保留否定方向 | 仍 PASS（拒絕）；加訊息斷言須含 `permission denied`；註解更新為權限層拒絕 | 02 §7.3 |
| B07-09b 改為暫停期否定測試 | 寫入被拒（42501，訊息須含 `permission denied`）、`count(*)=0`；註解註明原預期移交 V0.4 驗收 | 02 §7.1／§8 R-07。註：原 D-FINALQA-01 選項 A 註記「反序探針仍預期 FAIL（外鍵缺對話）」已失效——實測反序探針 B07-09b 為 PASS（42501 權限檢查先於外鍵檢查，0096 不存在仍報 permission denied）；baseline-last 預期改為 5 項 FAIL，見 §14 |
| B07-09e 拆分改寫 | 前半（接受後 `was_accepted=true`）保留原預期；後半 reviews INSERT 改為否定測試（42501、`count(*)=0`） | 02 §7.1 |
| B07-09c／09d／09f 不動 | 皆非 reviews INSERT | 02 §7.4 |
| B07-14f～14t 新增／重寫（15 項） | 見 §9 新夾具與測試設計；SEC-07 按全域方案設計的 14f～14j 重寫為情境化方案，14k～14t 為新增 | 任務書；01 §6 |
| U6～U13 新測試帳號 | 見 §9；全庫 grep 確認無重用 | 新對與新情境須與既有夾具隔離 |

## §9 新夾具：帳號、帖子、情境鍵（16 號檔內，service_role 建立）

測試帳號（`auth.users`，service_role 寫入；全庫 grep 確認無重用）：

| 帳號 | UUID | 用途 |
|---|---|---|
| U6 | `60606060-6060-6060-6060-606060606060` | 14f～14s 的發起人 |
| U7 | `70707070-7070-7070-7070-707070707070` | 14f～14s 的帖主（14h 反向發起人） |
| U8 | `80808080-8080-8080-8080-808080808080` | 14t 發起人、PAR-04 舉報人 |
| U9 | `90909090-9090-9090-9090-909090909090` | 14t 帖主 |
| U10 | `a0a0a0a0-a0a0-a0a0-a0a0-a0a0a0a0a0a0` | PAR-02／PAR-03 發起人 |
| U11 | `b0b0b0b0-b0b0-b0b0-b0b0-b0b0b0b0b0b0` | PAR-02／PAR-03 帖主（PAR-03 反向發起人） |
| U12 | `c0c0c0c0-c0c0-c0c0-c0c0-c0c0c0c0c0c0` | PAR-05 發起人 |
| U13 | `d0d0d0d0-d0d0-d0d0-d0d0-d0d0d0d0d0d0` | PAR-05 帖主 |

帖子（service_role 寫入，狀態 published；UUID 前綴 `aaaaaaaa-14xx-…`／
對話 UUID 前綴 `bbbbbbbb-14xx-…`，全庫 grep 確認無重用）：

| 測試 | 帖子（作者→情境鍵） |
|---|---|
| 14f | U7 帖 ×2，同 `test-ctx-f` |
| 14g | U7 帖 ×2，`test-ctx-g1`／`test-ctx-g2` |
| 14h | U7 帖 ×1＋U6 帖 ×1，同 `test-ctx-h`（反向須 U6 作者的帖子） |
| 14i | U7 帖 ×1，`test-ctx-i` |
| 14j | U7 帖 ×1，`test-ctx-j` |
| 14k | U7 帖 ×1，`test-ctx-k` |
| 14l | U7 帖 ×2，`event_id` 皆 NULL（fallback 獨立鍵） |
| 14m | U7 帖 ×1，`test-ctx-m`（僅作被拒絕的申請目標） |
| 14n | 無（tester 自建帖子，驗證寫入／修改 `event_id` 被拒） |
| 14o | U7 帖 ×1，`test-ctx-o1`→service_role 改為 `test-ctx-o2` |
| 14p | U7 帖 ×1，`test-ctx-p` |
| 14q | U7 帖 ×2，同 `test-ctx-q`（已下架帖重申請：觸發器字母序使情境守衛先於狀態守衛，同日同情境為 `[F14_CTX_DAILY]` 而非 F-02；F-02 另以不同對在已下架帖申請證明） |
| 14r | U7 帖 ×2，同 `test-ctx-r` |
| 14s | U7 帖 ×2，同 `test-ctx-s`（修正：以 service_role＋昨日 pending 未關閉列隔離唯一索引；tester 路徑無法隔離——pending／accepted 會先觸發守衛的 `[F14_CTX_OPEN]`，declined 又不在部分唯一索引範圍內） |
| 14t | U9 帖 ×16，`test-ctx-t01`～`test-ctx-t16` |
| PAR-02 | U11 帖 ×1，`test-ctx-par02`（競態腳本內建立） |
| PAR-03 | U11 帖 ×1＋U10 帖 ×1，同 `test-ctx-par03`（競態腳本內建立） |
| PAR-05 | U11 帖 ×16，`test-ctx-par05-01`～`test-ctx-par05-16`（競態腳本內建立；發起人 U13） |

每日上限餘裕核對（U6 為發起人的今日成功建立數）：14f 1、14g 2、14h 1、
14i 1、14j 0、14k 1、14l 2、14m 0、14n 0、14o 2、14p 1、14q 1、14r 2
（service_role 當日建立亦計入 15 條總數）、14s 0，合計 14 ＜ 15。
14t／PAR-02／03／05 改用新對，避免與 U6 的額度互相干擾。

> 註：U6～U9 的 UUID 與 SEC-07 審查員探針（`dbtest/stage-b/rev-b07/probes.sql`，
> P4=60606060…／P5=70707070…／P6=80808080…／P7=90909090…）重名；兩套件各建
> 各的隔離庫（審查庫 `chasing_test_rev_b07`、B07 庫 `chasing_test_b07`），
> 重建皆 drop／create，無執行期衝突；日後若在同一庫先後跑兩套件，計數會互相污染。

## §10 `dbtest/00b-grants.sql`（測試鏡像，02 §5.3）

在 blanket grant **之後**追加（順序即語義，寫在 00-setup 會被 00b 蓋掉）：

```sql
revoke insert on public.reviews from tester;
```

只收 INSERT；SELECT／UPDATE／DELETE 不動。附繁體中文註解說明鏡像用途與位置約束。
F09-PAUSE-02 為鏡像生效證明。

## §11 `dbtest/rebuild-b07.sh`（02 §8.4／§10.3 陷阱修復）

| 改動 | 內容 | 理由 |
|---|---|---|
| migration 迴圈參數化 | `build_db()` 增加遷移清單參數：B07 庫 `000001–000013`、對照庫 `000001–000012` | 現行迴圈寫死 000001–000012，0013 會被靜默跳過；`build_db()` 兩庫共用，不得無差別加 000013，否則對照失去意義 |
| pristine 來源 | 若 `$TMPD/pristine/` 不存在，以現行 0001／0003／0004 複製產生，並更新註解：0001–0012 已凍結、無待定修改，對照庫與 B07 庫的差異僅為 0013（舊 pristine 的「改動前正本」語義已過時） | 本機 `/tmp` 為暫存，VM 更換後 pristine 遺失，腳本第 4 步 `cp` 會失敗 |
| 註解更新 | 流程註解的 0001–0012 改為 B07 庫 0001–0013／對照庫 0001–0012；對照庫預期 FAIL 由「僅 R-85」改為「R-85＋G-17」（對照庫無 0013，授權探針正確失敗） | 與實作一致 |

其他重建腳本核查結果（02 §10.3）：`rebuild.sh`、`rebuild-pg17.sh`、
`stage-b/finalqa/finalqa-rebuild.sh`、`stage-b/final-rebuild.sh` 皆以 glob
（`supabase/migrations/*.sql`）套用，會自動含 0013，**不須改**；
`rebuild-b01.sh` 寫死 000001–000009，屬 B01 隔離庫的既定範圍（0001–0009），
0013 不在其測試範圍內，**不須改**。

## §12 不動的檔案（本輪不改，避免衝突）

- `DECISIONS.md`／`TEST_PLAN.md`／`TODO_LIST.md`／`HANDOFF.md`／`CHANGELOG.md`／
  `REMOTE_APPLY.md`／`ROLLBACK.md`：由後續文件 Agent 統一改（任務書禁令）。
- `supabase/functions/delete-account/`（Edge Function，CORS 屬另一 Agent）。
- 其餘測試檔 06／07（除 R-62／63 外）／09／11／12／13／14／15、
  `04-concurrency.sh`（S1 訊息競態）：已逐項核對，無同對同情境同日重複建立，
  或寫入路徑為 service_role（豁免）／預期拒絕（拒絕層改為情境守衛但斷言仍成立，
  訊息不含 D014 禁止的結構資訊者除外——R-62／63／R-20 見 §3／§4）。

## §13 對照庫預期差異（rebuild-b07.sh 兩庫比對用）

對照庫（0001–0012，不套 0013）與 B07 庫的預期差異：

| 測試 | 對照庫預期 | 原因 |
|---|---|---|
| R-85 | FAIL | 對照庫 SECURITY DEFINER 仍為 16 個（無情境守衛） |
| G-17 | FAIL | 對照庫 authenticated 仍有 reviews INSERT（報 23505 而非 42501） |
| 其餘 | 與 B07 庫一致 | 00b 鏡像兩庫皆套用；tester 段否定測試兩庫皆 PASS；情境守衛相關測試（14f～14t／PAR-02～05）僅 B07 庫執行 |

## §14 測試總數重算（舊 317 目標作廢）

- 基線 307（Final QA）＋新增 27 ＝ 334（預期），**實測為 333**：
  G-17～G-20（4）＋F09-PAUSE-02（1）＋R-51-SR／R-82-SR／R-83-SR（3）
  ＋B07-14f～14t（15，含 SEC-07 原計畫 14f～14j 的重寫）
  ＋B07-PAR-02～PAR-05（4）。差 1 的原因已查明：基線 307 含 B02-08
  （僅由 b02-race.sh 寫入，rebuild-b07.sh 標準流程不跑該腳本）；以統計
  口徑計的基線為 306，306＋27＝333，與實測一致（檔案內 332 個
  `values ('…')` 字面量＋R-55 的 `select 'R-55'` 寫法＝333 個 id，
  庫內 333 列全數對上，無遺漏）。baseline-last 探針總數為 334
  （多 B02-08 一列，見 sec08 探針日誌）。
- 實測結果（2026-12-03，PG 17.12，兩輪重建皆同）：B07 庫 **333／333
  全綠**；對照庫 286 列，僅 3 項預期差異（R-85、G-17、G-19）。
  baseline-last 探針：329 PASS／5 FAIL／334（R-27、R-35、R-48、G-01、
  R-88；B07-09b 已轉 PASS——否定測試的 42501 先於外鍵觸發，見 §15）。
- 物件計數實測（重建後 B07 庫，與預期一致）：函數 42、觸發器 distinct
  62（event 列 89）、索引 51（遷移層；重建庫量得 53，多出的 2 個為
  測試 scaffolding：`test_results_pkey`、`test_b02_jobs_pkey`）、
  SECURITY DEFINER 17、表 18（遷移層；重建庫量得 22，多出的 4 張為
  測試表 `test_results`／`test_r84_sr`／`test_b02_jobs`／`test_s0_result`）、
  政策 30 public（＋4 storage）、外鍵 29。

## §15 第一輪重建的 8 項 FAIL 與修正（2026-12-03，皆已修正並重跑全綠）

| FAIL | 原因 | 修正 |
|---|---|---|
| B07-09g | 09f 的 service_role 對話已佔用帖 2 的（U3,U2）當日情境額度 | 09g 改用帖 3 |
| B07-14o | 舊 per-post 未結束唯一索引 `uq_conversations_open`（0003）擋下同帖同對第二條未結束對話，與情境鍵無關 | 第 3 段先關閉第 1 條再建第 2 條 |
| B07-14r | 14o 第 2 條未建，U6 今日計數 13（預期 14） | 14o 修正後連帶恢復 |
| R-101 | C6 已佔用 P3（C→A、accepted 未關閉），舊 per-post 索引擋下；失敗使整個 DO 區塊回滾，連帶 R-102（帖 0093 不存在）與 R-51-SR（R-101 評價列不存在） | R-101 對話改用 P5（0032 已關閉） |
| R-96／R-99 | P6 為 pending（未發布），F-02 先擋下；原先誤認 P6 已發布 | 改為 D→A 在 P1（R-96）／P2（R-99）；D 與 A 尚無對話，06 結束時已清理 |
| R-62／R-63（07） | 第一輪實為正確通過（探針證實：C→A 在 P6、accepted／自帶揭露時間，分別被狀態守衛的「須先經過審核」／「不允許自行設定聯絡方式揭露時間」拒絕；同一守衛內狀態檢查先於 F-02，P6 pending 不影響拒絕理由）。為求穩健（已發布帖子、情境守衛明確放行）仍改為 D→A 在 P1／P2 | 改為 D→A 在 P1／P2，保留狀態／揭露時間守衛覆蓋 |
| G-01／G-05（對照庫） | G-19 在對照庫因無稽核列而 FAIL 後直接 `return`，探針帖／對話殘留，連帶拖垮 G-01（已發布帖 7≠6）與 G-05（A 對話 8≠7） | G-19 改為 `fail_msg`＋清理一律執行（含 exception handler 內 best-effort 清理） |
| B07-09b（16） | R-99 的 0096 對話改為（D,A）後，原 B 評 A 為非參與者評價 | 改為 D 評 A（參與者），否定斷言不變 |

另：02b 的情境鍵寫入拆為 02c（僅 B07 庫），因對照庫無 `posts.event_id`
欄位，寫入 02b 會使對照庫建庫失敗（第一輪重建即因此中斷，已修正）。

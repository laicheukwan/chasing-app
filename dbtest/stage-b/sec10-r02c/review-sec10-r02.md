# CHASING SEC-10-R02 — 獨立審查報告（Worker D）

- 審查者：Worker D（獨立於實作工人 Worker A／B／C／C2；唯讀審查，未修改任何原始檔案）
- 授權：HQ-PM-D69／D70；三層 QA 之第二層
- 審查時間：2026-12-04 14:46–14:57 UTC
- 基準：Repo laicheukwan/chasing-app，Branch v0.2-accounts-sync，原工程基線 cc21c079
  （HEAD 9ff8b9ee 無法於本機核實——本機無 git 倉庫，見 §7 限制 L-01）
- **判定：CONDITIONAL PASS**（無 P0／P1、無新增未解釋 FAIL；僅 P3 文件／殘留項，見 §6）

## 1. 審查方法（親手重跑，非引用實作者日誌）

- 隔離重跑：複製 `dbtest/rebuild-sec10.sh` 至 `/tmp/sec10-r02d/review-rebuild.sh`，
  僅改庫名（主庫 `chasing_r02d`、對照庫 `chasing_r02d_ctrl`、場景 B／規模檔／三演練庫
  同前綴）、日誌目錄（`dbtest/stage-b/sec10-r02d/`）、TMPD（`/tmp/sec10-r02d`），
  另修一處見 D-REV-03。副本 SHA-256 `dafb13af…`（`bash -n` 通過）。
  原始日誌與原始庫（`chasing_sec10*`）全程未動（查核：`stage-b/sec10/` 與
  `stage-b/sec10-r02c/` 於 14:46 後無任何檔案異動）。
- 四輪皆親手乾淨重跑：standard（14:51，約 158 秒，exit 0）、reverse（約 79 秒，exit 0）、
  baseline-last（約 79 秒，exit 0）、repeat（約 78 秒，exit 0）。
  每輪 DB 直查於下一輪開始前完成（standard 輪曾與 reverse 輪競跑一次，
  後以 repeat 輪終態＋standard 輪日誌 stats 交叉補齊，見 §3 註）。
- Deno 獨立重跑（非腳本內）：`deno check` exit 0（日誌空）、`deno test` 52 passed／0 failed，
  deno 2.9.8（`/tmp/sec10-r02d/deno-check-review.log`、`/tmp/sec10-r02d/deno-test-review.log`）。
- 失敗探針兩項皆親手執行（見 §4）。
- 審查日誌目錄：`dbtest/stage-b/sec10-r02d/`（每輪 `sec10-<round>.log`、
  `sec10-<round>-control.log`、`sec10-<round>-dualcompare.log`、`sec10-<round>-mc27.log`，
  standard 輪另含 scenb／scale／drill22／25／26／deno 各檔；`mc28-*.txt` 為 repeat 輪終態）。

## 2. 逐項核查結果

### 2.1 測試語義更新（Worker A）——PASS

| 項目 | 位置 | 核查 |
|---|---|---|
| R-47 | `03-rls-tests.sql` L610–652 | 新斷言僅放行 D22 行為：C8（B→A 在 P5）以昨日日期建立、A 拒絕（不關閉）、B 次日重申請應成功；方向已修正為正確的 B→A（舊寫法 owner 非作者、本就被 F-02 擋下）。舊 FAIL 證據於舊日誌 `stage-b/sec10/sec10-driver.log:1844` 核實（「被拒後竟能立即重新申請」）。同日限制不在本斷言內，由 S10-G4-02 覆蓋（見 2.2）。 |
| G-05 | `05-grant-check.sql` L213–223 | 預期由 7 改為 8，僅因 R-47 跨日重申請新增 1 筆對話（C1–C6＋C8＋新對話）；計數邏輯本身未動。舊 FAIL 證據於舊日誌 L1841 核實（「讀到對話 8 筆，預期 7」）。 |
| MC-04 | `21-sec09-mc-tests.sql` L133–138＋本體 | 僅註解更新；聚合斷言本體不變——FAIL 須全屬已知接受 5 項（R-27／R-35／R-48／G-01／R-88），無新增豁免。 |
| SR-LOCAL-13 | `18-sec09-sr-tests.sql` L601–605＋本體 | 僅註解更新；聚合斷言本體不變（排除清單仍為同一 5 項），無新增豁免。 |
| 允許清單 | `rebuild-sec10.sh` L563 | `allowed` 含 `R-47 G-05`，附 D22／D69 說明註解；其餘允許項與 SEC-10 原清單一致。 |

親手重跑結果（隔離庫）：主庫 R-47 PASS（新對話建表成功）、G-05 PASS（8 筆）；
對照庫 R-47 FAIL（23505 `uq_conversations_open`）、G-05 FAIL（7 筆，預期 8）——
缺陷重現與修復前後對照皆符合預期。S10-G4-01～06 主庫全 PASS（見 2.2）。

### 2.2 R-35 隔離（Worker B）——PASS

- S10-R35-01～04：四輪主庫皆 PASS（standard／repeat／reverse／baseline-last 日誌及 DB 直查；
  標準輪 `S10-R35 統計 4／0`）。
- R-35 原始斷言未動：`03-rls-tests.sql` L354–359 仍為絕對計數（管理員讀 audit_log 須恰 1 筆），
  四輪主庫皆為已知接受 FAIL（standard／repeat 6 筆、reverse 61 筆、baseline-last 85 筆；
  計數隨執行順序累積而變，屬已知接受 R-35 本身，非新缺陷）。

### 2.3 tee 修正（Worker B）——PASS（殘留缺口 R-TEE-03 已確認屬實，見 §6）

逐項核查 `rebuild-sec10.sh`（現 736 行，SHA-256 `7f8e9bde…`，與 Worker C2 記錄一致）：

| 修正 | 位置 | 核查 |
|---|---|---|
| `set -o pipefail` | L39 | 在位。 |
| `static_gate` 暫存檔 | L158–L160、L175–L177 | 檢查群組先寫 `mktemp` 暫存檔再 `tee`，`fail` 變數留在當前 shell；失敗分支 `exit 1`（L~207）。 |
| `run_stage` 以 `PIPESTATUS[0]` 取碼 | L690–701 | `local rc=${PIPESTATUS[0]}` 緊貼管線下一行；非 0 即 `exit 1` 停輪。 |
| 10 階段全改走 `run_stage` | L715–717、L720–725、L727 | standard 輪恰 10 處：主庫輪次、對照庫、雙庫比對、場景 B、規模檔、演練 MC-22／25／26、Deno、MC-27。reverse／baseline-last 僅前 4 處（場景 B 等與順序無關，僅 standard 輪跑，SEC-09 前例）。 |
| `run_deno` 回傳 | L623–630 | 失敗分支設 `fail=1`，函數末 `return "$fail"`。 |

失敗探針（親手）：
- 探針一（run_stage 逐字抄錄）：正常階段 exit 0；失敗階段印出
  「階段『失敗階段』失敗（退出碼 1），全輪停止」且腳本 exit 1，後續行未執行。
  舊模式對照（無 pipefail、無 PIPESTATUS 檢查）：同一失敗階段 exit 0——
  證實舊版假 PASS 缺陷真實存在且本修正將其堵住（`/tmp/sec10-r02d/tee-probe.sh`、
  `probe-ok.log`、`probe-fail.log`、`probe-old.log`）。
- 探針二（凍結閘門／損壞版 0015）：0015 損壞複本 blob `69f94567` ≠ `c3d0d5cc`，
  腳本於 `check_freeze` 印出「凍結違規：000015」後 exit 1，全輪停止，未建新庫。
- 另：standard 輪 MC-25／MC-26 皆 PASS（損壞版 0015 單交易滾回「全無」後重跑真正 0015 成功），
  為損壞版路徑的實況證據。
- R-TEE-03 屬實：`dual_compare`、`mc27_check` 全文無 `exit`／`return` 非 0；
  `run_drill25`／`run_drill26` 的「演練無效」分支為 bare `return`（即回傳 0）。
  此三處 FAIL 僅寫入 `test_results` 測試列，須由日誌掃描＋stats 核對發現，
  `run_stage` 攔不住。已揭露的已知殘留缺口，非新發現（見 §6）。

### 2.4 完整回歸（Worker C／C2）——PASS（四輪皆親手重跑，逐項核對）

主庫 DB 直查（隔離庫 `chasing_r02d`）與 Worker C／C2 報告完全一致：

| 輪次 | 主庫 | 對照庫 | 腳本 exit |
|---|---|---|---|
| standard | 428 PASS／1 FAIL（R-35）／2 SKIP／2 NOT RUN，共 433 | 413 PASS／13 FAIL／2 SKIP／2 NOT RUN，共 430 | 0 |
| repeat | 428 PASS／1 FAIL（R-35）／2 SKIP／2 NOT RUN，共 433 | 413 PASS／13 FAIL／2 SKIP／2 NOT RUN，共 430 | 0 |
| reverse | 403 PASS／23 FAIL／2 SKIP／2 NOT RUN，共 430 | 391 PASS／32 FAIL／2 SKIP／2 NOT RUN，共 427 | 0 |
| baseline-last | 425 PASS／4 FAIL／2 SKIP／2 NOT RUN，共 433 | 411 PASS／15 FAIL／2 SKIP／2 NOT RUN，共 430 | 0 |

分套件統計亦逐項一致（以 standard 為例：基線 365／1／1、 B07-14u~14ad 10／0、
PAR＋TZ-05＋MC-21 6／0、SR-LOCAL 13／0、S09SNAP 18／0／2、TZ 7／0、MC 17／0／1；
reverse 基線 342／21／1 共 364、baseline-last 基線 362／4／1 共 367）。
對照庫 S10 FAIL 四輪皆恰為預期 8 項（S10-AL-01／02、S10-G4-01／05／06、S10-MIG-01／02／03）。

reverse 23 項 FAIL 逐項核對（主庫 DB 直查）：
- 已知接受 5 項：G-01（8 篇）、R-27（5 筆）、R-35（61 筆）、R-48（9 篇）、R-88。
- 基線順序假象 16 項：G-05、G-07、G-14、G-16、R-101、R-102、R-12、R-15、R-26、R-32、
  R-41、R-45、R-51-SR、R-84、R-96、R-99——主庫／對照庫逐項相同。
  集合比對證實：**主庫獨有 FAIL 為 0**；對照庫獨有僅 R-47＋8 項 S10（皆預期）。
- 衍生元測試 2 項：MC-04、SR-LOCAL-13（皆列出同一 16 項）。
- 新增未解釋 FAIL：0。

R-16／R-18／R-19 缺列機制已親手查實：`03-rls-tests.sql` C6 段落（L142–182）
起手 INSERT 在外層 `do $$ … exception` 區塊內，失敗時只寫入 R-15 FAIL 即中止，
R-16／18／19 永不寫入。反序時先跑的 `08-round6-tests.sql` L274 已將 P3
（`aaaaaaaa-0003`）改為 `closed`，守衛以「只能向已發布帖子的作者提出聯絡申請」擋下；
我方 reverse 輪終態：P3 status＝closed、R-15 FAIL detail 與報告字串一致、
R-16／18／19 缺失。對照庫同一機制、同一 detail、同一 3 列缺失——純順序假象。
baseline-last 輪 R-16／18／19 正常寫入且皆 PASS，總列數 433 與 standard 一致。

baseline-last 4 項 FAIL 逐項核對（主庫 DB 直查）：G-01（274 篇）、R-27（22 筆）、
R-35（85 筆）、R-48（273 篇）——全為已知接受；G-01／R-27／R-48 計數與對照庫完全相同，
污染抵消，`mc28-baseline-diff` 未出現此三項，baseline-last 允許擴充未被觸發（僅作安全網）。
**主庫獨有 FAIL 為 0**；對照庫獨有僅 G-05、R-47、8×S10、SR-LOCAL-13（皆預期）。
雙庫基線差異四輪皆恰為允許清單 10 項（R-47、G-05、8×S10），MC-16／28 四輪皆 PASS；
TZ 差異檔四輪皆為空（TZ-03 皆 PASS／PASS，無法區分，見 D-REV-02）。
SKIP／NOT RUN 四輪皆相同：SKIP＝MC-12、S10-MIG-04；NOT RUN＝S09SNAP-18（D-PEND-13 未批准）、
S09SNAP-20（待 A03）。逐項說明與 Worker C 報告一致。

### 2.5 Deno 與凍結——PASS

- Deno：獨立重跑 `deno check` exit 0（日誌空）、`deno test` 52 passed／0 failed（deno 2.9.8）；
  standard 輪內 `run_deno` 亦 PASS（52 passed）。
- 凍結：`git hash-object` 親量 0001–0014 blob 前綴 14/14 與腳本常量一致
  （9d8d3937、aaa03983、784fb423、962eb1b8、1f06d50a、7953a708、9d1923f6、c69f8561、
  28bdfa6d、99a003ca、58ee58b5、51c15884、2c4398f9、8d4ca54d）；
  0015 `c3d0d5cc`，SHA-256 `2f7910e50dc28c97bda795c948af8c2e8bb6754cc2f1c4009bf528b332c4ffdc`，52 行——
  與任務給定值一致；四輪跑前 `check_freeze` 皆通過。
- 測試檔 SHA 與 Worker C／C2 記錄一致：`03-rls-tests.sql` `de821904…`、
  `05-grant-check.sql` `dd863b41…`、`21-sec09-mc-tests.sql` `312469ac…`、
  `18-sec09-sr-tests.sql` `3d426ef9…`；腳本 SHA-256 `7f8e9bde…`（736 行）。
- 物件計數四輪皆同：主庫 表=20 政策=35 觸發器distinct=64 觸發器event列=92 函數=50
  索引=56 外鍵=29 DEFINER=20 視圖=1；對照庫除 distinct=63 外相同。
- MC-23 靜態閘門四輪皆 PASS（9 項）；MC-27 四輪皆 PASS（TEST_PLAN.md 含 SEC-10 補充與
  S10-G4，ROLLBACK.md 含 §5.1b 與 distinct 64，已親閱原文）。
- 場景 B／規模檔（僅 standard 輪）：S10-MIG-01～05 兩庫皆 PASS；MC-19 PASS
  （10,000 列，首跑 filled=10,000，耗時約 63 秒）；0015 套用耗時 76 ms（Worker C 記 73 ms，
  屬計時浮動）。演練 MC-22／25／26 皆 PASS。

### 2.6 範圍——PASS

- 本輪異動檔案僅 5 個（14:00 後 mtime）：四檔測試檔（14:26）＋`rebuild-sec10.sh`（14:40）。
  0001–0015 migration 本輪未動（0015 mtime 12-04 11:07，屬 SEC-10 實作）；無其他測試檔、
  無 Berriz 採集檔、無分支文件異動。0015 內容親閱：僅兩項修復（uq 索引謂詞收窄、
  別名稽核改 AFTER 觸發器），無新功能、無 D11／K=2 等未批准參數。
- 無 main 合併、無遠端操作之跡象（本機無 git 倉庫可供核實遠端狀態，見 L-01；
  本輪全部工作皆為隔離庫本地執行）。

## 3. 註：standard 輪 DB 終態的取證方式

standard 輪 DB 直查總數（428／1／2／2）與 FAIL 清單（唯一 R-35，6 筆）係於該輪結束、
reverse 輪開始前即時取得；其後 reverse 輪 `recreate_db` 覆寫隔離主庫，致 standard 輪
DB 明細行無法事後再查。standard 輪明細（MC-04／SR-LOCAL-13／S10 各項 PASS、
分套件統計、未解釋 FAIL 為空）以該輪日誌 `sec10-standard.log`（L1800–1817）為證，
並由 repeat 輪終態（同為標準順序：關鍵列 R-47／G-05／MC-04／SR-LOCAL-13／MC-16／
MC-28／MC-27／S10-G4-01／06／S10-AL-02／S10-R35-02 皆 PASS）交叉佐證。

## 4. 審查方法註：隔離副本與原版的一處差異

`run_drill22` 在原版腳本中直接讀取 `$D/26-sec10-mc22.sql`（該檔寫死
`\c chasing_sec10_drill22`），不經 `prep_copies` 換名。原版執行時 DRILL22
恰為該庫名，故無影響；但在本審查的更名副本中，若不處理會誤連原始演練庫。
副本改為先 sed 換名再執行（僅換庫名，語義不變），MC-22 於隔離演練庫 PASS。
見 D-REV-03。

## 5. 與 Worker C／C2 報告的交叉核對

- Worker C 報告（standard／repeat）與 C2 報告（reverse／baseline-last）的
  四輪統計、FAIL 清單、MC-16／28 結論，皆與我方親手重跑逐項一致；
  另抽查其原始日誌（`sec10-r02c/standard/sec10-standard.log`、
  `reverse/sec10-reverse.log`、`baseline-last/sec10-baseline-last.log`、
  雙庫比對檔）與其殘留庫 `chasing_sec10`／`chasing_sec10_ctrl`
  （baseline-last 終態：425／4／2／2 與 411／15／2／2），皆一致。
- 唯一文字出入：見 D-REV-01（C2 報告 §4 關於對照庫 R-35 計數的敘述）。

## 6. 缺陷清單

無 P0／P1。以下皆為 P3，不阻擋接受；D-REV-01 建議隨報告文字修正，D-REV-02／03 可留待後續輪次。

| 編號 | 等級 | 位置 | 內容與影響 |
|---|---|---|---|
| D-REV-01 | P3（報告文字） | `WORKER-C2-REPORT.md` §4 | 稱 baseline-last 對照庫「G-01、R-27、R-35、R-48（與主庫相同，含計數）」，但實測對照庫 R-35＝87 筆、主庫＝85 筆。我方隔離重跑與 C2 自身殘留庫直查皆為 87／85。原因：對照庫含幽靈稽核缺陷，新套件先行時多寫 2 筆稽核列，R-35 量測時計入——該 2 筆差值本身正是幽靈列缺陷的預期徵象。影響：零（R-35 兩庫皆為已知接受 FAIL，分類不變）；僅報告文字須更正為「對照庫 R-35＝87（主庫 85，差 2 筆為幽靈稽核列）」。 |
| D-REV-02 | P3（文件措辭） | `rebuild-sec10.sh` `dual_compare` TZ-03 段 | 無法區分時的 canned 訊息一律寫「15:00–24:00 UTC 時段」，且註解稱「僅 00:00–15:00 UTC 能區分」。實測：我方 standard 輪於 14:51 UTC 亦為兩庫皆 PASS、無法區分（Worker C 14:31 UTC 同樣），時段邊界與實測不符。影響：零（tz03_ok 接受設計、MC-16／28 PASS 不變；修復本身由主庫 PASS 驗證）。建議後續輪次修正措辭或以實際 UTC 時間取代寫死時段。 |
| D-REV-03 | P3（潛在脆弱） | `rebuild-sec10.sh` `run_drill22` | `26-sec10-mc22.sql` 由 `$D` 直接讀取、未經 `prep_copies` 換名（見 §4）。原版無影響；但任何未來更名／改庫名都會使 MC-22 靜默跑在錯誤的庫上。建議後續將其納入 `prep_copies` 的 sed 複本。 |
| R-TEE-03 | P3（已知殘留缺口，已揭露） | `rebuild-sec10.sh` `dual_compare`／`mc27_check`／`run_drill25`／`run_drill26` | `dual_compare`／`mc27_check` 的 FAIL 只寫入 `test_results`，函數回傳 0，`run_stage` 攔不住；drill「演練無效」分支 bare `return` 亦為 0。本審查已逐字確認屬實（見 §2.3）。影響：低——MC-16／28／27 FAIL 仍須靠日誌掃描＋stats 核對發現；本輪四輪皆 PASS，未觸發。維持已知殘留缺口登記，不須本輪修復。 |

另有兩項觀察（非缺陷）：
- S10-G4-03／04 接受 `[F14_CTX_OPEN]` 或 `23505` 任一為「被擋」：兩者皆為阻擋訊號，
  安全屬性（pending／accepted 跨日仍被擋）成立；斷言稍寬但可接受。
- 對照庫的稽核／別名計數具並行競態浮動（如對照庫 S10-MIG-03：standard 16／18、
  baseline-last 15／17；對照庫 R-35：standard 6、baseline-last 87）——
  PASS／FAIL 穩定，精確計數跨輪比對時不應視為不一致。

## 7. 限制

- L-01：本機無 git 倉庫，HEAD 9ff8b9ee 與「無 main 合併／無遠端操作」無法於本機核實；
  範圍結論以檔案層證據為準（blob SHA 凍結 14/14＋0015、本輪異動僅 5 檔、0015 內容親閱）。
- L-02：遠端 Supabase 行為（23 項 NOT RUN 測試缺口，見 D20）不在本輪審查範圍，
  本審查僅覆蓋隔離庫本地回歸。

## 8. 審查證據路徑

- 本報告：`dbtest/stage-b/sec10-r02c/review-sec10-r02.md`
- 我方隔離重跑日誌：`dbtest/stage-b/sec10-r02d/`（standard／repeat／reverse／baseline-last 各 4 檔，
  standard 輪另含 scenb／scale／drill22／25／26／deno）
- 我方隔離庫（PostgreSQL 17.12，port 5433）：`chasing_r02d`（repeat 終態）、
  `chasing_r02d_ctrl`（repeat 終態）、`chasing_r02d_scenb`、`chasing_r02d_scale`、
  `chasing_r02d_drill22`／`drill25`／`drill26`（standard 終態）
- 探針與 Deno 獨立重跑：`/tmp/sec10-r02d/`（`tee-probe.sh`、`review-rebuild.sh`、
  `review-rebuild-brokenmig.sh`、`deno-check-review.log`、`deno-test-review.log`、
  `driver-*.log`）
- 對照來源（唯讀）：`dbtest/stage-b/sec10-r02c/WORKER-C-REPORT.md`、
  `dbtest/stage-b/sec10-r02c/WORKER-C2-REPORT.md` 及其四輪日誌；
  殘留庫 `chasing_sec10`／`chasing_sec10_ctrl`（C2 baseline-last 終態）

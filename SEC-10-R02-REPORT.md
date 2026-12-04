# SEC-10-R02 完成報告：解除阻塞及正式交付

> 日期：2026-12-04（CST）。基準 HEAD：`0452d5afb99048639552e9c303eec7c2d84690cd`。
> 授權：HQ-PM-D69／D70（用戶已選 A：接受 R-47／G-05 FAIL 為 D22 預期後果，授權更新這兩項測試）。
> 狀態：**全部完成並已推送開發分支，等待 PM 獨立驗收**（禁止自行宣布 PM 驗收通過）。

## 結論

- R-47、G-05 及 MC-04／16／28、SR-LOCAL-13 連帶斷言已依 D22 更新語義；同日限制、pending／accepted 限制及全部安全斷言完整保留，無新增豁免。
- R-35 差量隔離驗證完成，歷史 FAIL 保留；tee 管道假 PASS 缺陷已修復並以探針證實。
- 四輪完整回歸全部通過，未解釋 FAIL 為 0；Deno check PASS、deno test 52/52。
- 獨立審查判定 **CONDITIONAL PASS**（無 P0／P1，僅 4 項 P3 文件／殘留項）。
- 單一批次推送完成：commit `0e1e5ed6`，74 檔，74/74 blob SHA 一致。

## 1. 基準核對（VERIFIED）

- 任務書基準 HEAD `9ff8b9ee`；分支 HEAD 在本輪執行期間推進至 `0452d5a`（`docs: record HQ PM D77-D83 data engineering handoff`，父提交即 9ff8b9e；`9ff8b9ee..0452d5a` 僅 DECISIONS.md 一檔＋13 行；D77–D83 明言「Muse SEC-10 不受影響」）。
- 推送基底為新 HEAD `0452d5a`（推送前後兩次 `git ls-remote` 核對一致）；main `21fc59a2` 為 chasing-bot 例行採集，未動。
- D69–D70 已在遠端 DECISIONS.md 核實（L649–652）：D69 依 D22 更新 R-47、G-05 及四項連帶測試語義，保留同日限制、安全斷言及歷史失敗證據，重新完整回歸，不以新增豁免掩蓋失敗；D70 批准 SEC-10 原範圍修復、回歸、獨立審查、證據清單及開發分支交付，PM 獨立驗收仍必要。
- 0001–0014 凍結 13/13…14/14（見 §5）；0015 SHA-256 `2f7910e50dc28c97bda795c948af8c2e8bb6754cc2f1c4009bf528b332c4ffdc`（52 行，blob `c3d0d5cc…`）。

## 2. 測試語義更新（Worker A，VERIFIED）

- **R-47**（`dbtest/03-rls-tests.sql` L610–652）：舊斷言與 D22 直接矛盾——02b 夾具把 C1..C5 的 `created_at` 全移為昨日，步驟 6 日計數從未擋住它；0014 庫上唯一擋住它的是 `uq_conversations_open` 索引，而 M-1（0015）正是收窄該索引謂詞以放行此行為。新斷言：declined 昨日→次日重申請成功即 PASS。
- **G-05**（`dbtest/05-grant-check.sql` L213–223）：預期筆數由 7 改為 8（多出 1 筆正是 R-47 跨日重申請的新對話）。
- **MC-04／SR-LOCAL-13**：聚合斷言本體不變，隨兩者轉 PASS 而通過，僅加註解說明連帶關係。
- **MC-16／MC-28**：斷言只存在於 `rebuild-sec10.sh` L536 的 `allowed` 清單——加入 `R-47 G-05`，並同步更新差異聲明文字（D22／D69：主庫放行、對照庫 23505 擋下為預期修復差異）。
- 隔離驗證：主庫 75 PASS／1 FAIL（僅 R-35 已知接受）；對照庫 68 PASS／8 FAIL（缺陷重現，符合預期）；S10-G4-01～06 全 PASS，同日／pending／accepted 限制仍被擋。
- 舊 FAIL 日誌保留於 `dbtest/stage-b/sec10/sec10-driver.log`（行 1841–1846）及 `sec10-driver-2.log`、`sec10-standard-dualcompare.log`，未刪改。

## 3. R-35 差量隔離驗證＋tee 審計（Worker B，VERIFIED）

- S10-R35-01～04 兩庫全 PASS；權限重驗證通過（普通帳號 audit_log 讀數 0、寫入被拒；管理員差量恰 1 且可按 target_id 指認）。R-35 原始斷言未動，仍為已知接受 FAIL。
- **tee 假 PASS 缺陷（已證實並修復）**：舊版 `rebuild-sec10.sh` 的 `static_gate` 中 `fail` 變數在管線 subshell 內賦值後遺失，日誌印 FAIL、腳本卻印「通過」且退出碼 0（探針 A 證實）。修正共 5 處（`set -o pipefail`、`static_gate` 改暫存檔、`run_stage` 以 `PIPESTATUS[0]` 取真實退出碼、10 個階段全改走 `run_stage`、`run_deno` 失敗回傳非 0），探針 B1／B2／C1／C2／C3 全部驗證通過。SEC-09 四份腳本缺陷相同，只記錄、未修改。
- 殘留缺口 **R-TEE-03**：`dual_compare`／`mc27_check`／drill 演練無效分支的 FAIL 是寫入 `test_results` 的測試列、不經退出碼，仍須人工日誌掃描＋stats 核對。

## 4. 完整回歸（Worker C／C2，VERIFIED）

| 輪次 | 主庫 PASS／FAIL／SKIP／NOT RUN | 未解釋 FAIL |
|---|---|---|
| standard | 428／1（R-35）／2／2（共 433） | 0 |
| repeat | 428／1（R-35）／2／2（共 433） | 0 |
| reverse | 403／23／2／2（共 430） | 0 |
| baseline-last | 425／4／2／2（共 433） | 0 |

- reverse 23 FAIL 全數分類：已知接受 5 項（G-01、R-27、R-35、R-48、R-88）＋基線順序假象 16 項（主庫獨有 FAIL 為 0）＋衍生元測試 2 項（MC-04、SR-LOCAL-13）；R-16／R-18／R-19 缺列機制已查實（`03-rls-tests.sql` C6 段落起手時夾具帖 P3 已被先跑檔案改為 `closed`，守衛擋下 INSERT，對照庫同一機制、同一缺失）。
- baseline-last 4 FAIL 全為已知接受（G-01 274 篇、R-27 22 筆、R-48 273 篇為新套件先行污染，對照庫同一計數完全抵消；R-35 85 筆，計數隨順序膨脹）。**更正**：Worker C2 報告稱 baseline-last 對照庫 R-35「與主庫相同」，實測對照庫為 87 筆、主庫 85 筆（獨立審查重跑與殘留庫直查皆同）；差 2 筆正是幽靈稽核列的預期徵象，分類不變，僅文字更正（D-REV-01）。
- SKIP：MC-12、S10-MIG-04（皆預期）。NOT RUN：S09SNAP-18（須 D-PEND-13 批准，未獲批准）、S09SNAP-20（待 A03 Edge Function，本輪不建）。
- Deno 2.9.8：`deno check` PASS、`deno test` **52/52**。
- 並行 relink（S10-AL-01～04）、跨 UTC 日（S10-G4-01～06）全 PASS；migration／回滾（MC-22／25／26）、MC-23／MC-27 全 PASS；0015 在 10k 既有庫套用耗時 73 ms。
- 腳本擴充：`rebuild-sec10.sh` 參照 SEC-09 前例擴充 reverse／baseline-last 分派（僅 5 處，只改輪次分派與順序邏輯），終版 SHA-256 `7f8e9bde…`（736 行）。

## 5. 凍結核查（VERIFIED）

- 0001–0014 blob SHA 14/14 一致（`9d8d3937 aaa03983 784fb423 962eb1b8 1f06d50a 7953a708 9d1923f6 c69f8561 28bdfa6d 99a003ca 58ee58b5 51c15884 2c4398f9 8d4ca54d`）；0015 blob `c3d0d5cc…`。
- 物件計數：主庫 表 20／政策 35／觸發器 distinct 64／event 列 92／函數 50／索引 56／外鍵 29／DEFINER 20／視圖 1；對照庫除 distinct 63 外其餘相同（符合預期）。

## 6. 獨立審查（Worker D，CONDITIONAL PASS）

- 四輪皆在隔離庫（`chasing_r02d*`）親手乾淨重跑，與 Worker C／C2 報告逐項一致；Deno 52/52 獨立重跑通過。
- 判定：**CONDITIONAL PASS**——無 P0／P1、無新增未解釋 FAIL；僅 4 項 P3（皆文件／殘留項，不阻擋接受）：
  - **D-REV-01**（報告文字）：見 §4 更正（baseline-last 對照庫 R-35 87 筆、主庫 85 筆）。
  - **D-REV-02**（文件措辭）：TZ-03 canned 訊息一律寫「15:00–24:00 UTC 時段」，但 14:51 UTC 的 standard 輪亦無法區分，註解的時段邊界與實測不符；不影響結論。
  - **D-REV-03**（潛在脆弱）：`run_drill22` 直接讀取 `$D/26-sec10-mc22.sql`、未經 `prep_copies` 換名；原版無影響，未來更名會使 MC-22 靜默跑錯庫。
  - **R-TEE-03**（已知殘留缺口，已揭露）：見 §3。
- 審查報告：`dbtest/stage-b/sec10-r02c/review-sec10-r02.md`。

## 7. 推送（Worker E，VERIFIED）

- 推送前基底 HEAD `0452d5a`（推送前後兩次 `git ls-remote` 核對一致）；批次 commit **`0e1e5ed6eb503cd259872397b584c999a2468f9b`**（父提交即 `0452d5a`；訊息 `SEC-10-R02: migration 0015 + D22/D69 test updates + 4-round regression evidence`）。
- Diff：74 files changed，45,840 insertions，17 deletions；逐檔 blob 核對 **74/74 一致**（遠端 `ls-tree` vs 本地 `git hash-object`，0 不符）。
- 授權卡片已批准通過，未逾時、未重試。分支 HEAD 現為 `0e1e5ed6`（協調員親自以 `git ls-remote` 及 clone 核對）；main `21fc59a2` 未動。
- 快照：`push-src-sec10r02/`；manifest：`push-manifest-sec10r02-batch1`（NUL-delimited，74 檔）；本地 blob 清單：`push-verify-sec10r02-batch1-localblobs.txt`。
- DECISIONS.md 未推入本批次：本地 `branch/DECISIONS.md` 是過期副本（缺 D32–D83），遠端 HEAD 已是 D01–D83 完整版，直接採用遠端版。
- TEST_PLAN.md 推送版已修正 L392 舊分析（「R-47 仍須 PASS（同日重申請被擋靠日計數，與索引無關）」已證偽，改為正確敘述＋R-02 四輪回歸 bullet）；本地 `branch/TEST_PLAN.md` 已同步為推送版。ROLLBACK.md 與遠端 diff 僅 SEC-10 新增。
- 未推送：`dbtest/stage-b/sec10/` 內 SEC-10 原輪舊日誌（本地保存，報告內以路徑引用）。

## 8. 殘留風險

- O-D20-A-1（並行 relink 等價關係靜默丟失，V0.3 範圍）。
- R-TEE-03（回歸腳本部分 FAIL 只經測試列，須人工日誌掃描核對）。
- D-REV-02／D-REV-03（文件措辭／潛在脆弱，見 §6）。
- **D-REV-04**（新增，協調員核對發現，P3 文件）：TEST_PLAN.md 測試總表 L54 的 R-47 列仍寫舊語義（「被拒未關閉擋重申請，S6 已知行為」），與 L392 已更正的敘述不一致；待後續文件輪次修正，不影響測試執行。
- 既有殘留不變：R-35 已知接受 FAIL、S09SNAP-18／20 NOT RUN、MC-12 SKIP；23 項遠端測試缺口皆 NOT RUN（SR-API-01 最高優先）。
- ChatGPT 驗收證據頁（SEC-10 輪次提供）無法以文字抓取讀取，UNVERIFIED。

## 9. 待決策／下一步

- **PM 獨立驗收仍必要**（D70）：本報告不自行宣布 PM 驗收通過。
- 部署前待批准參數不變：D-PEND-02～18（D-PEND-01 已由 D32 批准 K=2）、D-7／M-02、HQ-PM-D11 正式契約（V0.2 採 A 過渡已確認，V0.3 以 C 為方向，具體結構／遷移／Registry 實作仍未批准）。
- Mac 預檢新基準：HEAD `0e1e5ed6`、migration 0001–0015；正式遠端套用仍須另行批准。
- GitHub 上的 `SEC-09-D20-REVIEW.md` 摘要 50/50 錯誤（正數 190/190）仍待另行批准提交修正。

## 10. 證據路徑

- 批次 commit：`0e1e5ed6eb503cd259872397b584c999a2468f9b`；manifest：`~/workspace/dev/chasing/v0.2/push-manifest-sec10r02-batch1`。
- 四輪日誌：`~/workspace/dev/chasing/v0.2/dbtest/stage-b/sec10-r02c/`（standard／repeat／reverse／baseline-last，各 17 檔；另 WORKER-C-REPORT.md、WORKER-C2-REPORT.md、review-sec10-r02.md）。
- R-47／G-05 專項驗證：`~/workspace/dev/chasing/v0.2/dbtest/stage-b/sec10/sec10r02-r47-g05-verify.log`。
- 獨立審查重跑日誌：`~/workspace/dev/chasing/v0.2/dbtest/stage-b/sec10-r02d/`。

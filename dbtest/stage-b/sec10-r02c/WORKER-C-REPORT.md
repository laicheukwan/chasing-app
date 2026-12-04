# CHASING SEC-10-R02 — Worker C 完整回歸報告

- 執行者：Worker C（回歸工人，只跑回歸與驗證）
- 授權：HQ-PM-D69／D70
- 時間：2026-12-04 14:30–14:37 UTC（第 1 輪 14:31:00–14:33:35，第 2 輪 14:34:28–14:37:10）
- 腳本：`dbtest/rebuild-sec10.sh`，改動後 SHA-256 `fe494ede5b31ba81554a0ff2995ece2db507a071e09c407d0234df1fda104f84`（48,817 bytes）

## 1. 任務一：MC-16／MC-28 允許清單（唯一腳本改動）

改動前核對（皆已落地）：
- `03-rls-tests.sql` SHA-256 `de821904…`（mtime 14:26:11）：R-47 已更新為 D22／D69 語義（declined 跨日重申請放行）
- `05-grant-check.sql` SHA-256 `dd863b41…`（14:26:11）：G-05 預期改為 8 筆
- `21-sec09-mc-tests.sql` SHA-256 `312469ac…`（14:26:11）：MC-04 註解已更新（聚合斷言本身不變）
- `18-sec09-sr-tests.sql` SHA-256 `3d426ef9…`（14:26:11）：SR-LOCAL-13 註解已更新（聚合斷言本身不變）
- `rebuild-sec10.sh`（改動前 SHA-256 `b7e67381…`，mtime 14:24:38）：`set -o pipefail`（L29）、`run_stage`（PIPESTATUS 取階段真實退出碼）、`run_deno`（失敗回傳非 0）皆已在位

改動內容（僅 §12 MC-16／MC-28 節）：
- L536 `allowed` 清單末尾加入 `R-47 G-05`
- §12 節首註解＋R-47／G-05 說明註解：D22／D69 預期修復差異（主庫放行 PASS、對照庫 23505 擋下 FAIL）
- MC-16／MC-28 PASS 訊息同步加入 R-47／G-05 差異聲明（D22／D69）
- 改動後 `bash -n` 語法通過；其餘檔案未動（四檔測試檔 SHA／mtime 與改動前一致，見上）

## 2. 四輪結果總表

| 輪次 | 方式 | 腳本退出碼 | 主庫（DB 直查） | 結論 |
|---|---|---|---|---|
| standard（第 1 輪） | `bash rebuild-sec10.sh standard`，最終檔案乾淨重跑 | 0 | 428 PASS／1 FAIL／2 SKIP／2 NOT RUN，共 433 | 通過（唯一 FAIL 為已知接受 R-35） |
| repeat（第 2 輪） | 同上，再跑一次 standard（repeat 依 SEC-09 定義即全新重建第 2 輪） | 0 | 428 PASS／1 FAIL／2 SKIP／2 NOT RUN，共 433 | 通過，與第 1 輪逐項一致 |
| reverse | — | — | — | **未跑：阻塞（見 §3）** |
| baseline-last | — | — | — | **未跑：阻塞（見 §3）** |

### 逐輪統計（主庫，腳本 stats() 分套件印出；兩輪完全一致）

| 套件 | PASS | FAIL | SKIP | NOT RUN | 共 |
|---|---|---|---|---|---|
| 基線（不含新套件） | 365 | 1（R-35） | 1 | 0 | 367 |
| B07-14u~14ad | 10 | 0 | 0 | 0 | 10 |
| PAR-06~09＋TZ-05＋MC-21 | 6 | 0 | 0 | 0 | 6 |
| SR-LOCAL-01~13 | 13 | 0 | 0 | 0 | 13 |
| S09SNAP-01~20 | 18 | 0 | 0 | 2 | 20 |
| TZ-01~07 | 7 | 0 | 0 | 0 | 7 |
| MC-01~28（本庫） | 17 | 0 | 1 | 0 | 18 |

註：分套件合計 441 ≠ DB 總列數 433，因套件區間重疊（如 TZ-05 同時計入 PAR 區與 TZ 區、MC-21 同時計入 PAR 區與 MC 區）。DB 直查總數為準：428 PASS／1 FAIL／2 SKIP／2 NOT RUN／433 列。

### 主庫非 PASS 逐項（兩輪相同，DB 直查）

- FAIL：R-35（管理員看到 audit_log 6 筆，預期 1）——已知接受 FAIL
- SKIP：MC-12（0014 未新增須 N2 分步回填的欄位）；S10-MIG-04（無 mc15_pre_hash，非場景 B／規模檔庫）
- NOT RUN：S09SNAP-18（correct_legacy_snapshot_times 須協調員批准 D-PEND-13，未獲批准）；S09SNAP-20（待 A03 Edge Function 完成後再驗，本輪不建 A03）
- 未解釋 FAIL：0（stats()「未解釋 FAIL」輸出為空；MC-04 PASS、SR-LOCAL-13 PASS）

### 對照庫（兩輪相同）

- 基線 355 PASS／11 FAIL／1 SKIP；SR-LOCAL 12 PASS／1 FAIL；MC 16 PASS／1 FAIL／1 SKIP
- S10 FAIL 恰為預期 8 項：S10-AL-01、S10-AL-02、S10-G4-01、S10-G4-05、S10-G4-06、S10-MIG-01、S10-MIG-02、S10-MIG-03（缺陷重現符合預期）
- 其餘對照庫 FAIL 皆為預期連帶：R-47（23505）、G-05（7 筆，預期 8）、MC-04、SR-LOCAL-13；R-35 為已知接受
- MC-16／MC-28 皆 PASS；雙庫基線差異恰為允許清單 10 項：R-47、G-05、S10-AL-01／02、S10-G4-01／05／06、S10-MIG-01／02／03
- TZ-03 兩輪皆「主庫 PASS／對照庫 PASS、無法區分」（mc28-tz-diff 為空）；腳本接受此情形為 tz03_ok，MC-16／28 仍 PASS。修復本身由主庫 PASS 驗證

## 3. 阻塞：reverse／baseline-last 無法以現行 rebuild-sec10.sh 執行

實測：`bash rebuild-sec10.sh reverse` 與 `bash rebuild-sec10.sh baseline-last` 皆印出
`用法：bash dbtest/rebuild-sec10.sh [standard|deno|mc27]` 並以退出碼 1 結束。
腳本表頭亦明言「本輪不設 repeat／reverse／baseline-last；如需反序驗證，另立輪次」，
且 `round_main()` 寫死 `run_baseline … "standard"`、`run_control()` 寫死標準順序，
`dual_compare()` 無 baseline-last 允許擴充（SEC-09 版有 `G-01 R-27 R-48` 擴充）。

Worker C 未擅自擴充腳本（任務一為唯一授權的腳本改動；§3 禁止改其他檔案）。
要跑 reverse／baseline-last，須另行授權擴充 `rebuild-sec10.sh`（參照 `rebuild-sec09-fix.sh`：
分派 `repeat|reverse|baseline-last`、主庫／對照庫按 border 取反序或新套件先行、
`dual_compare` 的 baseline-last 允許擴充），再由 Worker C 乾淨重跑該兩輪。

## 4. Deno（兩輪相同）

- deno 2.9.8；`deno check` PASS（`deno-check-sec10.log` 為空，即無錯誤輸出）
- `deno test` PASS：52 passed／0 failed

## 5. 並行 relink／跨 UTC 日（兩輪相同，主庫）

- S10-AL-01／02／03／04 全 PASS（並行 relink 落敗者無幽靈稽核列，別名 1＝稽核 1）
- S10-G4-01～06 全 PASS（跨 UTC 日：declined 昨日→次日重申請放行；同日重申請由 [F14_CTX_DAILY] 擋下；pending／accepted 次日仍由 [F14_CTX_OPEN] 擋下；uq 謂詞已收窄為 pending／accepted）
- S10-R35-01～04 全 PASS；R-47 PASS（declined 跨日重申請成功，同日重申請仍由 S10-G4-02 的 [F14_CTX_DAILY] 擋下）；G-05 PASS（8 筆）

## 6. Migration／回滾（兩輪相同）

- 場景 B 庫：S10-MIG-01～05 全 PASS（15 條版本記錄、觸發器已拆分、既有資料雜湊一致）
- 規模檔庫：S10-MIG-01～05 全 PASS；MC-19 PASS（10,000 列，首跑 filled=10,000，耗時約 61–66 秒）；0015 套用耗時 73 ms（10k 規模檔既有庫）
- MC-22 PASS（前向修復演練；註：演練日誌中 21b 舊預期 14 條的統計行 `0 PASS／1 FAIL` 為重評前的中間態，26-sec10-mc22.sql 以 0015 預期值重評後 MC-22 為 PASS，屬預期值過期、非回歸）
- MC-25 PASS（損壞版 0015 中途報錯、整檔滾回「全無」，重跑真正 0015 成功）
- MC-26 PASS（授權段損壞版同上滾回；F-09 暫停狀態未被半套授權改變）
- 物件計數：主庫 表=20 政策=35 觸發器distinct=64 觸發器event列=92 函數=50 索引=56 外鍵=29 DEFINER=20 視圖=1（符合預期 distinct 64）；對照庫除 distinct=63 外其餘相同（符合預期）

## 7. MC-23／MC-27（兩輪相同）

- MC-23：第 0 輪靜態閘門 PASS（9 項全 PASS：無活動註冊表、無 event_id FK、無結構化情境欄位、前綴僅 evt:／standalone:、無廣義 GRANT、posts.event_id 改寫僅在 relink_post_event 內、無 Artist 異動、DROP 僅兩處批准項且已同檔重建、無 A03／正式採集內容）
- MC-27：PASS（TEST_PLAN.md 與 ROLLBACK.md 已按 SEC-10 實測更新）

## 8. 凍結核查

- 0001–0014 blob SHA（8 位前綴）與腳本常量 14/14 一致：9d8d3937、aaa03983、784fb423、962eb1b8、1f06d50a、7953a708、9d1923f6、c69f8561、28bdfa6d、99a003ca、58ee58b5、51c15884、2c4398f9、8d4ca54d；0015 `c3d0d5cc`
- 0015 SHA-256 `2f7910e50dc28c97bda795c948af8c2e8bb6754cc2f1c4009bf528b332c4ffdc`，52 行——與任務給定值一致，兩輪跑前腳本內建 `check_freeze` 亦皆通過
- 測試檔／migration 除任務一授權的腳本改動外皆未動

## 9. 日誌路徑（每輪 17 檔，Worker B 混用舊檔的那輪已被覆蓋，不作證據）

- 第 1 輪 standard：`dbtest/stage-b/sec10-r02c/standard/`（driver-stdout.log、sec10-standard*.log、sec10-standard-control.log、sec10-standard-dualcompare.log、sec10-standard-scenb/scale/drill22/drill25/drill26/deno/mc27.log、mc23-static-check-sec10.log、mc28-baseline-diff-sec10.txt、mc28-tz-diff-sec10.txt、deno-check-sec10.log、deno-test-sec10.log、mc25/mc26-broken-apply-sec10.log）
- 第 2 輪 repeat：`dbtest/stage-b/sec10-r02c/repeat/`（同名 17 檔）
- 兩輪基線差異檔、TZ 差異檔、主庫統計逐行 diff 皆一致

## 10. 需 PM／協調員定奪

1. 授權擴充 `rebuild-sec10.sh` 以支援 reverse／baseline-last（見 §3），再由 Worker C 乾淨重跑該兩輪；或改以兩輪 standard／repeat 作為本輪完整回歸證據。
2. TZ-03 兩輪皆無法區分（主／對照皆 PASS）；如需「區分成立」的 TZ-03 證據，須在可區分時段重跑（腳本註解稱 00:00–15:00 UTC 可區分，但本輪 14:31–14:37 UTC 實測已為皆 PASS，時段邊界以腳本判定為準）。

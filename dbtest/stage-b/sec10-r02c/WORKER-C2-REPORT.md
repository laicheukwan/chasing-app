# CHASING SEC-10-R02 — Worker C2 反序／基線末輪回歸報告

- 執行者：Worker C2（反序／基線末輪回歸工人，只擴充回歸腳本的輪次分派、不改測試語義、不改 migration）
- 授權：HQ-PM-D69／D70（「重新完整回歸」；協調員下達：擴充 `rebuild-sec10.sh` 以支援 reverse／baseline-last 是執行完整回歸所需的腳本能力補齊，非範圍擴張；SEC-09 前例 `rebuild-sec09-fix.sh` 已有相同模式）
- 時間：2026-12-04 14:40:23–14:41:41 UTC（reverse），14:43:24–14:44:43 UTC（baseline-last）
- 腳本：`dbtest/rebuild-sec10.sh`，改動後 SHA-256 `7f8e9bded2f764c084556b87cc76afc23196334c6715473248b3555624b616a8`（736 行，原 686 行）

## 1. 腳本擴充內容（diff 摘要，僅 5 處）

改動前核對（皆已落地，與 Worker C 報告一致）：
- `rebuild-sec10.sh` 改動前 SHA-256 `fe494ede…`；`set -o pipefail`、`run_stage`（PIPESTATUS 取階段真實退出碼）、`run_deno`（失敗回傳非 0）皆已在位
- `allowed` 清單 L536 含 `R-47 G-05`（Worker C 改動）；四檔測試檔 SHA 與 Worker C 記錄一致（見 §6）

改動內容（只改輪次分派與順序邏輯）：
1. **表頭輪次註解**：刪除「本輪不設 repeat／reverse／baseline-last；如需反序驗證，另立輪次」句；新增 `repeat`（與 standard 相同，第 2 輪）、`reverse`（基線檔反序 15→03，新套件維持標準順序）、`baseline-last`（新套件先行，基線後行）說明，及 SEC-10-R02 擴充註解。
2. **`run_control()`**：依 `$round` 分派——`reverse` 時對照庫基線亦取反序（否則雙庫比對失真，SEC-09 2026-12-04 前例：對照庫誤用標準順序致 MC-16／28 誤報 19 項差異）；`baseline-last` 時對照庫亦新套件（17→19→20→18→21 並行＋SEC-10 22→26）先行、基線後行，與 `round_main` 同序；其餘標準順序。
3. **`dual_compare()`**：`baseline-last` 時 `allowed` 擴充 `G-01 R-27 R-48`（SEC-09 前例；本輪對照庫亦新套件先行，污染應抵消，本擴充僅作安全網，該三項差異仍見於 `mc28-baseline-diff-sec10.txt` 供人工分類）。
4. **`round_main()`**：依 `$border` 分派——`baseline-last` 新套件先行、基線後行；`reverse` 基線反序；其餘標準順序。
5. **主分派**：`standard)` → `standard|repeat|reverse|baseline-last)`；場景 B／規模檔／演練／Deno 皆與執行順序無關，僅 `standard` 輪跑（SEC-09 前例）；用法行更新為 `[standard|repeat|reverse|baseline-last|deno|mc27]`。

未動：
- 測試語義：四檔測試檔 SHA 與 Worker C 記錄完全一致（§6）
- migration：凍結核查 0001–0014 14/14＋0015 `c3d0d5cc`，兩輪 `check_freeze` 皆通過
- `allowed` 清單內容：`R-47 G-05` 保留（現 L563）
- tee 修正：`set -o pipefail`（L39）、`run_stage`（PIPESTATUS）、`run_deno`（失敗回傳非 0）皆保留
- 改動後 `bash -n` 語法檢查通過

## 2. 兩輪結果總表

| 輪次 | 方式 | 腳本退出碼 | 主庫（DB 直查） | 對照庫（DB 直查） | 結論 |
|---|---|---|---|---|---|
| reverse | `bash rebuild-sec10.sh reverse`，乾淨重跑 | 0 | 403 PASS／23 FAIL／2 SKIP／2 NOT RUN，共 430 | 391 PASS／32 FAIL／2 SKIP／2 NOT RUN，共 427 | 通過：23 FAIL 全數分類（§3），新增未解釋 FAIL 為 0；MC-16／28 PASS |
| baseline-last | `bash rebuild-sec10.sh baseline-last`，乾淨重跑 | 0 | 425 PASS／4 FAIL／2 SKIP／2 NOT RUN，共 433 | 411 PASS／15 FAIL／2 SKIP／2 NOT RUN，共 430 | 通過：4 FAIL 全數分類（§4），新增未解釋 FAIL 為 0；MC-16／28 PASS |

註：主庫／對照庫總列數差 3＝MC-16／MC-28／MC-27 只寫入主庫。reverse 主庫 430（vs standard 433）少 3 列＝R-16／R-18／R-19 未寫入（見 §3 機制說明）；baseline-last 對照庫 430（vs reverse 對照庫 427）多 3 列＝該輪 R-16／R-18／R-19 正常寫入。

### 逐輪統計（主庫，腳本 stats() 分套件印出）

| 套件 | reverse | baseline-last | standard／repeat（Worker C） |
|---|---|---|---|
| 基線（不含新套件） | 342 PASS／21 FAIL／1 SKIP／0 NOT RUN（364） | 362 PASS／4 FAIL／1 SKIP／0 NOT RUN（367） | 365 PASS／1 FAIL／1 SKIP／0 NOT RUN（367） |
| B07-14u~14ad | 10／0／0／0（10） | 10／0／0／0（10） | 10／0／0／0（10） |
| PAR-06~09＋TZ-05＋MC-21 | 6／0／0／0（6） | 6／0／0／0（6） | 6／0／0／0（6） |
| SR-LOCAL-01~13 | 12／1／0／0（13） | 13／0／0／0（13） | 13／0／0／0（13） |
| S09SNAP-01~20 | 18／0／0／2（20） | 18／0／0／2（20） | 18／0／0／2（20） |
| TZ-01~07 | 7／0／0／0（7） | 7／0／0／0（7） | 7／0／0／0（7） |
| MC-01~28（本庫） | 16／1／1／0（18） | 17／0／1／0（18） | 17／0／1／0（18） |

### 逐輪統計（對照庫，腳本 stats() 分套件印出）

| 套件 | reverse | baseline-last | standard／repeat（Worker C） |
|---|---|---|---|
| 基線（不含新套件） | 333 PASS／30 FAIL／1 SKIP／0 NOT RUN（364） | 352 PASS／14 FAIL／1 SKIP／0 NOT RUN（367） | 355 PASS／11 FAIL／1 SKIP／0 NOT RUN（367） |
| B07-14u~14ad | 10／0／0／0（10） | 10／0／0／0（10） | 10／0／0／0（10） |
| PAR-06~09＋TZ-05＋MC-21 | 6／0／0／0（6） | 6／0／0／0（6） | 6／0／0／0（6） |
| SR-LOCAL-01~13 | 12／1／0／0（13） | 12／1／0／0（13） | 12／1／0／0（13） |
| S09SNAP-01~20 | 18／0／0／2（20） | 18／0／0／2（20） | 18／0／0／2（20） |
| TZ-01~07 | 7／0／0／0（7） | 7／0／0／0（7） | 7／0／0／0（7） |
| MC-01~28（本庫） | 16／1／1／0（18） | 17／0／1／0（18） | 16／1／1／0（18） |

註：分套件合計 ≠ DB 總列數，因套件區間重疊（同 Worker C 報告註記）；DB 直查總數為準。兩輪 SKIP／NOT RUN 皆與 standard 相同：SKIP＝MC-12、S10-MIG-04；NOT RUN＝S09SNAP-18、S09SNAP-20。

## 3. reverse 輪 FAIL 逐項分類（主庫 23 FAIL）

### (a) 已知接受（5 項）
- G-01（匿名讀到已發布帖子 8 篇，預期 6）、R-27（管理員看到舉報 5 筆，預期 1）、R-35（管理員看到 audit_log 61 筆，預期 1）、R-48（匿名看到已發布帖子 9 篇，預期 5）、R-88（遮罩後寫入＋users_pkey 重複鍵）——皆屬 stats() 5 項排除清單；R-35 計數由 standard 的 6 筆升為 61 筆，係反序下稽核列累積方式改變，仍為已知接受 R-35 本身。

### (b) 基線順序假象（16 項，對照庫反序同一批 FAIL 為證）
- G-05（9 筆，預期 8）、G-07、G-14、G-16（V0.2 已知限制：直接 API 標已讀已封閉）、R-101、R-102、R-12、R-15、R-26、R-32、R-41、R-45、R-51-SR、R-84、R-96、R-99——主庫／對照庫逐項相同（含 detail 字串一致），集合比對證實：**主庫獨有 FAIL 為 0**；對照庫獨有 FAIL 僅 R-47＋8 項 S10 預期項（見下）。
- 另有 3 列缺失（非 FAIL，屬同一假象）：R-16／R-18／R-19 未寫入。機制已查實：`03-rls-tests.sql` C6 段落起手 INSERT 對話 bbbbbbbb-0006（C→A 於 P3）時，夾具帖 P3（aaaaaaaa-0003）在反序下已被先跑的檔案改為 `closed`，守衛以「只能向已發布帖子的作者提出聯絡申請」擋下；外層 exception 只寫入 `R-15 FAIL '意外錯誤：只能向已發布帖子的作者提出聯絡申請'`，區塊中止，R-16／18／19 永不寫入。對照庫同一機制、同一 R-15 detail、同一 3 列缺失——純順序假象，非 0015 回歸。

### (c) 衍生元測試（2 項）
- MC-04（列出 16 項未解釋 FAIL：G-05,G-07,G-14,G-16,R-101,R-102,R-12,R-15,R-26,R-32,R-41,R-45,R-51-SR,R-84,R-96,R-99）、SR-LOCAL-13（同列 16 項）——皆為聚合 (b) 的元測試，非獨立失敗。

### (d) 新增未解釋 FAIL：0

### 對照庫（32 FAIL）對照
- 上述 23 項全數相同＋R-47（23505，D22 預期對照 FAIL）＋S10 預期 8 項（S10-AL-01／02、S10-G4-01／05／06、S10-MIG-01／02／03，缺陷重現符合預期，腳本核對通過）。
- MC-16／MC-28 皆 PASS；雙庫基線差異恰為允許清單 10 項（R-47、G-05、S10-AL-01／02、S10-G4-01／05／06、S10-MIG-01／02／03），與 standard／repeat 完全相同；TZ 差異檔為空。

## 4. baseline-last 輪 FAIL 逐項分類（主庫 4 FAIL）

### (a) 已知接受（4 項，主庫全部 FAIL 皆屬此類）
- G-01（匿名讀到已發布帖子 274 篇，預期 6）、R-27（管理員看到舉報 22 筆，預期 1）、R-35（管理員看到 audit_log 85 筆，預期 1）、R-48（匿名看到已發布帖子 273 篇，預期 5）。
- G-01／R-27／R-48 為 SEC-09 預言的新套件先行污染：新套件先跑產生 ~250 帖／~20 舉報，基線計數被污染；對照庫同一三項、同一計數（274／22／273）亦 FAIL，污染完全抵消——`mc28-baseline-diff-sec10.txt` 未出現此三項，`dual_compare` 的 baseline-last 允許擴充（G-01 R-27 R-48）本輪**未被觸發**，僅作安全網。
- R-35 計數 85 筆（standard 6 筆、reverse 61 筆），係新套件先行產生更多稽核列，仍為已知接受 R-35 本身。

### (b) 基線順序假象：即 (a) 的 G-01／R-27／R-48（見上）；R-16／R-18／R-19 本輪正常寫入（03 執行時 P3 仍為 published），總列數 433 與 standard 一致。

### (c) 衍生元測試：無——MC-04 PASS、SR-LOCAL-13 PASS（主庫 13／0）；stats()「未解釋 FAIL」輸出為空。

### (d) 新增未解釋 FAIL：0

### 對照庫（15 FAIL）對照
- G-01、R-27、R-35、R-48（與主庫相同，含計數）＋G-05（7 筆，預期 8，D22 預期對照 FAIL）＋R-47（23505）＋S10 預期 8 項＋SR-LOCAL-13（列出 10 項：G-05,R-47,8×S10，係對照庫側元測試對預期 FAIL 的聚合；standard／reverse 對照庫亦同樣 FAIL，屬預期）。
- 集合比對證實：**主庫獨有 FAIL 為 0**；對照庫獨有 FAIL 僅 G-05、R-47、8×S10、SR-LOCAL-13（皆預期）。
- MC-16／MC-28 皆 PASS；雙庫基線差異恰為允許清單 10 項（G-05、R-47、S10-AL-01／02、S10-G4-01／05／06、S10-MIG-01／02／03），與 standard／repeat／reverse 完全相同；TZ 差異檔為空。

## 5. MC-16／MC-28、MC-23／MC-27、TZ-03、物件計數（兩輪相同）

- MC-16／MC-28：皆 PASS（兩輪）。雙庫基線差異皆恰為允許清單 10 項，與 standard／repeat 一致；無未聲明差異。
- MC-23：第 0 輪靜態閘門 PASS（兩輪，9 項全 PASS）。
- MC-27：PASS（兩輪）。
- TZ-03：兩輪皆「主庫 PASS／對照庫 PASS、無法區分」（mc28-tz-diff 為空）；按任務指示記為 tz03_ok，**不須**另候可區分時段重跑。註：執行時段為 14:40–14:44 UTC，腳本對 PASS／PASS 情形的 canned 訊息稱「15:00–24:00 UTC 時段」，與 Worker C 第 1／2 輪（14:31–14:37 UTC 亦皆 PASS）情形相同，時段邊界以腳本判定為準；修復本身由主庫 PASS 驗證。
- 物件計數：主庫 表=20 政策=35 觸發器distinct=64 觸發器event列=92 函數=50 索引=56 外鍵=29 DEFINER=20 視圖=1；對照庫除 distinct=63 外其餘相同（兩輪皆符合預期）。
- 對照庫 S10 預期 FAIL 核對：兩輪皆恰為 8 項，符合預期。
- S10 主庫：S10-AL-01／02、S10-G4-01～06、S10-MIG-01～03 兩輪皆 PASS（reverse／baseline-last 日誌及 DB 直查；場景 B／規模檔／演練僅 standard 輪跑，本輪未重跑，見 §1 第 5 點）。

## 6. 凍結核查與未動檔案

- 兩輪 `check_freeze` 皆通過：0001–0014 blob SHA 14/14（9d8d3937、aaa03983、784fb423、962eb1b8、1f06d50a、7953a708、9d1923f6、c69f8561、28bdfa6d、99a003ca、58ee58b5、51c15884、2c4398f9、8d4ca54d）；0015 `c3d0d5cc`，SHA-256 `2f7910e5…`、52 行（與 Worker C 記錄一致）。
- 除 `rebuild-sec10.sh` 外無檔案改動；測試檔 SHA 與 Worker C 記錄一致：
  - `03-rls-tests.sql` `de821904…`、`05-grant-check.sql` `dd863b41…`、`21-sec09-mc-tests.sql` `312469ac…`、`18-sec09-sr-tests.sql` `3d426ef9…`
- 腳本改動後 SHA-256 `7f8e9bded2f764c084556b87cc76afc23196334c6715473248b3555624b616a8`（736 行）。

## 7. 日誌路徑（每輪 8 檔）

- reverse：`dbtest/stage-b/sec10-r02c/reverse/`（driver-stdout.log、sec10-reverse.log、sec10-reverse-control.log、sec10-reverse-dualcompare.log、sec10-reverse-mc27.log、mc23-static-check-sec10.log、mc28-baseline-diff-sec10.txt、mc28-tz-diff-sec10.txt）
- baseline-last：`dbtest/stage-b/sec10-r02c/baseline-last/`（同名 8 檔）
- 本報告：`dbtest/stage-b/sec10-r02c/WORKER-C2-REPORT.md`
- Worker C 原報告：`dbtest/stage-b/sec10-r02c/WORKER-C-REPORT.md`

## 8. 結論

- reverse 與 baseline-last 兩輪皆乾淨重跑、腳本退出碼皆為 0；日誌掃描＋DB 直查核對一致。
- 兩輪主庫 FAIL 全數分類完畢：已知接受（reverse 5 項、baseline-last 4 項）／基線順序假象（reverse 16 項＋R-16／18／19 缺失，機制已查實；baseline-last 污染三項與對照庫完全抵消）／衍生元測試（reverse MC-04／SR-LOCAL-13；baseline-last 無）；**新增未解釋 FAIL 為 0**。
- 雙庫比對訊號與 standard／repeat 完全一致：三輪差異皆恰為允許清單 10 項，MC-16／28 皆 PASS——反序與新套件先行未引入任何新的主庫／對照庫行為差異。
- 四輪完整回歸至此齊備：standard、repeat（Worker C）、reverse、baseline-last（本報告）。

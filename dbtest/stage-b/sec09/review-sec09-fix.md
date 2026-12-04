# CHASING SEC-09 修復複審報告（複審工人，親手重跑）

> 複審工人（與修復工人 C 不同 Agent）｜分支 `v0.2-accounts-sync`｜基線 HEAD `0a3b82c9`，工程基線 `0b92fa7a`
> 複審日期：2026-12-04｜PostgreSQL 17.12｜Deno 2.9.8
> 複審對象：migration 0014（修復後 SHA `8d4ca54d6e730d961137961201c120e84f502ead`，1417 行；修復前 `cd060910…`、1367 行）、新增測試 B07-14ae／14af／14ag（17 號檔）、修復工人 C 的標準輪重跑宣稱
> 方法：親手重跑完整回歸標準輪一輪（全新隔離庫）＋親手跑 `deno check`／`deno test`＋親手逐字重跑原審查探針（`/tmp/review-alias-probe.sql`）＋自寫探針 2 支（14af 有對話分支、同 canonical 跳過、幽靈列機制、O-1 ACL）。**未引用修復工人的日誌或結論作為證據**；以下數字皆為複審員親測。修復工人的第一輪日誌已被第二輪覆寫（見 §6 備註），本複審不依賴該日誌。

## 結論：PASS

- 完整回歸標準輪親手重跑結果與修復工人宣稱**完全一致**：412 項＝408 PASS／1 FAIL（R-35，已知接受）／1 SKIP（MC-12）／2 NOT RUN（S09SNAP-18／20），未解釋 FAIL 為零。
- D-REV-SEC09-01 已修復：逐字探針重現缺陷場景，別名鏈正確傳遞、跨帖同日第 2 條被拒；14ae／14af／14ag 皆為真斷言（見 §2）。
- 修復工人的**機制更正屬實**：原審查報告 §6「(A→C) 列因 PK 衝突被丟棄」的描述確不準確——探針的 C2 在建立時即被 `[F14_CTX_OPEN]` 拒絕，P2 在 relink 時根本沒有對話，(A→C) 列是被 `v_has_conv` 門檻跳過；但「缺失 (B→C) 列、跨帖限額拆分重現」的結論屬實，修復正確（見 §2.3）。
- 幽靈稽核列已修復（MC-24 12／12，親測），O-1 已修復（anon／authenticated 對視圖零權限，service_role 保留 SELECT，親測 ACL）。
- 凍結、範圍（D11）、物件計數、文件更新皆核對通過（見 §3～§5）。
- **缺陷：無。** 僅 3 項 P3 觀察項（§6），皆不須重跑、不阻斷交付。

## 1. 親手重跑結果（標準輪一輪）

### 1.1 執行方式

- 工具：`dbtest/rebuild-sec09-fix.sh` 的複本 `dbtest/rebuild-sec09-review2.sh`——僅改 LOGD 為 `dbtest/stage-b/sec09/sec09-review2/`、日誌前綴為 `sec09-review2-`，測試邏輯一字未動（diff 僅 LOGD 與前綴行）。日誌與修復工人的 `sec09-fix/` 完全分離，未覆寫任何既有日誌。
- 環境：同一叢集（`/var/lib/postgresql/testdata`，port 5433，socket `/tmp`），全新重建 `chasing_sec09`（0001–0014）＋對照庫 `chasing_sec09_ctrl`（0001–0013）＋場景 B／規模檔／演練庫。執行期間獨佔，無其他回歸並行（執行前 `ps` 確認無殘留 rebuild／psql 行程）。
- 凍結檢查與靜態閘門於輪首通過（見 §4）：`凍結核對通過：0001–0013 blob SHA 12/12＋0013 一致`；`0014 SHA 8d4ca54d6e730d961137961201c120e84f502ead 行數 1417`。

### 1.2 標準輪（與修復工人宣稱逐項一致）

| 套件 | 複審員實測 | 修復工人宣稱 | 一致 |
| --- | --- | --- | --- |
| 基線（不含新套件，346 項） | 345 PASS／1 FAIL（R-35，已知接受） | 345／1（R-35） | ✓ |
| B07-14u～14ag | 13／0 | 13／0 | ✓ |
| PAR-06～09＋TZ-05＋MC-21 | 6／0 | 6／0 | ✓ |
| SR-LOCAL-01～13 | 13／0 | 13／0 | ✓ |
| S09SNAP-01～20 | 18／0／2 NOT RUN（18／20） | 18／0／2 NOT RUN | ✓ |
| TZ-01～07 | 7／0 | 7／0 | ✓ |
| MC-01～28（本庫） | 17／0／1 SKIP（MC-12） | 17／0／1 SKIP | ✓ |
| test_results 去重總列數 | **412 列（408 PASS／1 FAIL／1 SKIP／2 NOT RUN）** | 408／1／1／2 | ✓ |

- 唯一 FAIL 為 R-35（管理員看到 audit_log 6 筆，預期 1）：已知接受項，雙庫比對證實對照庫 R-35 PASS、主庫 FAIL，屬 0014 增加稽核列的設計預期。
- 總數對帳 409 → 412（＋3）：基線組 343 → 346、B07-14u～14ag 10 → 13，其餘各組與 run3 逐項相同；無移除、無更名、無其他新增，僅新增 14ae／14af／14ag 三項。
- 對照庫（0001–0013）與修復工人日誌逐項相同：基線 323／10／333、PAR 組 1／5／6、TZ 6／1／7、MC 本庫 0／1／1；未解釋 FAIL 皆為缺 0014 物件所致（B05-07／08／10／12-v2 等），屬預期差異。
- MC-16／MC-28 雙庫比對 PASS；MC-07／08／11（場景 B）3／0；MC-19（規模檔 10,000 列）PASS（首跑 filled=10,000／filled_exact=10,000／errors=1，耗時 71,995 ms；重跑 filled=0）；MC-22／25／26（演練）3／0；MC-27 文件檢查 PASS。

### 1.3 Deno（親手跑）

- `deno check supabase/functions/*/index.ts`：PASS（Deno 2.9.8，`review2/deno-check.log` 無錯誤）。
- `deno test`（`dbtest/stage-b/edge-func`）：**52 passed／0 failed**，與修復工人一致。

### 1.4 物件計數（親手量測，與審查報告 §1.5 一致）

| 項目 | 主庫（0001–0014） | 對照庫（0001–0013） |
| --- | --- | --- |
| 表 | 20 | 18 |
| 政策 | 35 | 34 |
| 觸發器 distinct／event 列 | 63／92 | 62／89 |
| 函數 | 50 | 42 |
| 索引（遷移層） | 56 | 51 |
| 外鍵 | 29 | 29 |
| SECURITY DEFINER | 20 | 17 |
| 視圖 | 1（`v_context_key_audit`） | 0 |

## 2. D-REV-SEC09-01 修復驗證（親手探針）

### 2.1 逐字重跑原審查探針（新 0014，全新探針庫）

探針庫 `chasing_review2_probe`：全新建立，依序套用 0001–0014（零錯誤），僅建 U6／U7 兩個使用者；探針檔為 `/tmp/review-alias-probe.sql` 的逐字複本，僅將 `\c` 的資料庫名換為探針庫（diff 僅 6 行 `\c` 行）。實測結果：

| 步驟 | 實測 | 預期 |
| --- | --- | --- |
| C1 在 P1 建立 | 鍵 `evt:probe-ev-A` | ✓ |
| C2 在 P2 建立（C1 未結束時） | **ERROR `[F14_CTX_OPEN] 同一情境已有未結束的對話`**，未建立 | 見 §2.3 |
| relink P1 A→B | 別名列僅 `probe-ev-A → probe-ev-B` | ✓ |
| relink P2 A→C | 別名列為 `probe-ev-A → probe-ev-B`、`probe-ev-B → probe-ev-C`，**無 `(A→C)` 列** | ✓（補寫 B→C） |
| `resolve_event_canonical('probe-ev-A')` | `probe-ev-C` | ✓ |
| `context_keys_for_canonical('probe-ev-C')` | `evt:probe-ev-C,evt:probe-ev-B,evt:probe-ev-A` | ✓（3 項齊全） |
| `context_keys_for_canonical('probe-ev-B')` | `evt:probe-ev-B,evt:probe-ev-A` | ✓ |
| 關閉舊對話並移為昨日 | 僅關閉 **1** 條（C1；C2 從未存在） | 見 §2.3 |
| C3 在 P1 重申請 | 放行，鍵 `evt:probe-ev-C` | ✓ |
| C4 在 P2 同日再申請 | **被拒**（`[F14_CTX_OPEN]`，見 §2.4 說明）；當日該對在 P1＋P2 合計僅 1 條 | ✓（拆分未重現） |
| 別名稽核列 | 別名列 2 筆＝`event.alias.created` 稽核列 2 筆，無幽靈列 | ✓ |

### 2.2 14ae／14af／14ag 確為真斷言（程式碼核對＋標準輪實測皆 PASS）

- **B07-14ae**（無對話版，審查探針原樣）：斷言 (1) 首條鍵 `evt:test-ctx-15ae-a`；(2) P1 A→B 後 `(A→B)` 列恰 1 筆；(3) P2 A→C 後 `(B→C)` 列恰 1 筆、`(A→C)` 列 0 筆；(4) `resolve(A)=C`；(5) 等價鍵含 `evt:A／B／C`；(6) P1 重申請放行鍵 `evt:C`；(7) P2 同日再申請被 `[F14_CTX_DAILY]` 拒絕（非僅「被拒」——訊息須含該前綴）。七項皆為否定／精確斷言，無一為恆真式。標準輪 PASS。
- **B07-14af**（有對話版）：斷言 P2 有對話時 `(A→C)` 列應被 PK 衝突丟棄（0 筆）、家族別名列恰 2 筆（A→B、B→C）、`resolve(A)=C`、成環 C→A 與 C→B 皆被拒且訊息含「成環」、拒絕後 event_id 維持 C、別名列仍 2 筆。標準輪 PASS；複審員自寫探針（§2.5）亦獨立重現此分支。
- **B07-14ag**（舊 canonical 派生）：斷言鏈 A→B→C 建成後 `resolve(A)／resolve(B)` 皆為 C、等價鍵恰 3 項、未動別名帖 P3 的新對話鍵為 canonical `evt:C`（非帖子現值 A 的 `evt:A`）。標準輪 PASS。

### 2.3 機制更正屬實（`v_has_conv` 門檻 vs PK 衝突）

複審員核對原探針檔（`/tmp/review-alias-probe.sql` 仍在，逐行讀取）與守衛程式碼（0014 L863／L889 `[F14_CTX_OPEN]`，步驟 5 未結束檢查先於步驟 6 日計數），並以逐字重跑實證：

1. 原探針確實嘗試建立 C2（探針檔 L15–16，C1 之後立即插入 C2）。C1 未結束、同對同情境同日，守衛步驟 5 以 `[F14_CTX_OPEN]` 拒絕——複審員重跑親見此錯誤（§2.1 第二列）。
2. 原探針後段「關閉舊對話」步驟在複審員重跑中僅關閉 1 條（`old convs closed+yesterday: 1`）——C2 從未存在，故 P2 在 relink 時根本沒有對話。
3. 舊版 `relink_post_event()` 的 (舊→新) 列寫入受 `v_has_conv` 門檻守護（新版 L634 同款門檻保留，舊版亦同——審查報告 §6 引用的 `ON CONFLICT DO NOTHING` 句正在該門檻區塊內）。`v_has_conv=false` 時該寫入根本不會嘗試，故 (A→C) 列是**被門檻跳過，而非被 PK 衝突丟棄**。
4. 因此原審查報告 §6 的機制描述（「因 PK 衝突被 `ON CONFLICT DO NOTHING` 丟棄」）確不準確；但「缺失 (舊 canonical → 新 canonical) 列、跨帖限額拆分重現」的結論屬實——舊版無論哪條路徑都不會寫出 (B→C) 列。修復（canonical 列不以本帖有無對話為條件）正確且必要，0014 檔頭與函數註解的更正文字與實證一致。
5. 補充：PK 衝突路徑真實存在於另一分支——P2 **有**對話時 (A→C) 列確被 PK 衝突丟棄（14af 斷言第 (2) 項；複審員自寫探針 §2.5 亦證實家族列恰 2 筆）。兩種機制各在其分支，修復同時覆蓋兩者。

### 2.4 探針 C4 的拒絕碼說明（非缺陷）

逐字探針的 C4 被 `[F14_CTX_OPEN]`（而非 14ae 的 `[F14_CTX_DAILY]`）拒絕，原因是探針未先關閉 C3——C3 仍為未結束對話，守衛步驟 5 先於步驟 6 觸發。14ae 在 P1 重申請後先將其關閉，故 P2 再申請時走到步驟 6 的日計數。兩者皆為同一 canonical 家族同日第 2 條的正確拒絕，拆分皆未重現；差異僅為探針與測試的收尾步驟不同。

### 2.5 自寫探針：14af 有對話分支＋同 canonical 跳過（探針庫，獨立於標準輪）

- P3（U6→U7）、P4（U8→U7）同為 `probe2-ev-A`，各建對話後關閉；relink P3 A→B、P4 A→C 後，別名列恰 `{A→B, B→C}`、無 `(A→C)` 列、`resolve(A)=C`、家族稽核列 2 筆＝別名列 2 筆（無幽靈列，存在性檢查已先攔下 PK 衝突嘗試）。
- 同 canonical 跳過：relink P3 B→C（舊 canonical C＝新 canonical C）正常返回 `probe2-ev-C`、無錯誤、別名列仍 2 筆、稽核列仍 2 筆，無 CHECK 違反。

## 3. 幽靈稽核列修復與 O-1（親測）

- **MC-24**：標準輪 PASS，實測明細「別名列 12 筆＝別名稽核列 12 筆，`v_context_key_audit` 異常 0 筆」。
- **幽靈列機制直接實證**（探針庫）：對已存在的 `probe-ev-A` 執行 `INSERT ... ON CONFLICT (alias_event_id) DO NOTHING`，回傳 `INSERT 0 0`（未寫入任何列），但 `event.alias.created` 稽核列由 2 筆增為 3 筆，新增列為 `event.alias.created: probe-ev-A -> probe-ev-X`——一筆不存在的別名列的稽核列。證實 BEFORE 觸發器在推測寫入時即寫稽核列，存在性檢查在先的修復是對症的。
- **「修復前 12／14」旁證**：修復工人第一輪日誌已被第二輪覆寫，字面數字無法由日誌覆核；但機制＋算術可佐證——標準輪中會走 PK 衝突路徑的寫入恰為 14af 與 14ag 的 P2 A→C 兩處，每處衝突寫入依上段實證恰生 1 筆幽靈列，12 別名列＋2 幽靈列＝14 稽核列，與宣稱一致；修復後複審員實測為 12／12。
- **O-1**：0014 L957 由 `REVOKE SELECT` 改為 `REVOKE ALL ON public.v_context_key_audit FROM anon, authenticated`，L958 保留 `GRANT SELECT ... TO service_role`。探針庫親測 ACL：`anon` SELECT／INSERT／UPDATE／DELETE 皆 false；`authenticated` 四項皆 false；`service_role` SELECT true。修復屬實。
- 附註：探針庫上 `tester` 對該視圖仍有讀權（`relacl` 含 `tester=arwd`），來源為測試腳手架 `dbtest/00b-grants.sql` L5（重建流程於 migration 之後對 tester 授全表權），非 0014 所授；正式環境無 tester 角色。另，tester 讀視圖時 anomaly 計數與 service_role 不同（逐字探針末行在 tester 下計得 2，service_role 下親測為 0），因 tester 受 RLS 遮蔽看不到別名表、視圖的異常判定隨之失真；預期讀者僅 service_role，MC-24 亦以 service_role 計數，不列為缺陷（見 §6 O-R2-3）。

## 4. 修復範圍核對

- **0001–0013 凍結 13／13**：複審員以 `git hash-object` 逐檔親測（0001 `9d8d3937`、0002 `aaa03983`、0003 `784fb423`、0004 `962eb1b8`、0005 `1f06d50a`、0006 `7953a708`、0007 `9d1923f6`、0008 `c69f8561`、0009 `28bdfa6d`、0010 `99a003ca`、0011 `58ee58b5`、0012 `51c15884`、0013 `2c4398f9`），與重建腳本內 `check_freeze` 預期值一致，標準輪首亦通過。
- **0014 新 SHA 與行數**：`8d4ca54d6e730d961137961201c120e84f502ead`，1417 行（`git hash-object`＋`wc -l` 親測，與宣稱一致）。
- **只改缺陷相關部分**：0014 內與 D-REV-SEC09-01 相關的改動集中於 6 處註解／程式段（檔頭 D-REV-SEC09-01 註、函數頭二次 relink 註、舊值 canonical 解析、兩處先查存在性再寫入、O-1 授權註），其餘函數未動；全檔僅 2 處 `INSERT INTO event_context_aliases`（皆在 `relink_post_event()` 內，L636／L652）；物件計數與修復前審查 §1.5 逐項相同（表 20／政策 35／觸發器 63／92／函數 50／索引 56／外鍵 29／DEFINER 20／視圖 1），無新增物件、無範圍擴大。無舊版 0014 檔案可供逐行 diff（本機無 git 倉庫），故以物件計數＋總數對帳＋閘門三重佐證。
- **無 D11 觸及**：第 0 輪靜態閘門（MC-23）複審員重跑 9／9 PASS（無活動註冊表、posts.event_id 無 FK、無結構化情境欄位、情境鍵前綴僅 `evt:`／`standalone:`、無廣義 GRANT、posts.event_id 改寫僅在 `relink_post_event` 內 1 處、無 Artist UUID 異動、無 DROP 凍結物件／schema_migrations 操作、無 A03／正式採集內容）；資料庫層 MC-23 亦 PASS（無 registry 表、event_id 無 FK、conversations 欄位恰 14 欄、非法前綴鍵 0 筆）。未決定 evt 前綴三選一、未改 context_key 前綴／派生規則、未引入結構化情境欄位。

## 5. 文件更新核對

- **A5（`sec09/05-timezone-analysis.md`）預期文字修正，正確**：L13 與 L200–201 已將反序預期由「同一 5 項 FAIL」修正為「23 項 FAIL＝5 已知接受（R-27、R-35、R-48、G-01、R-88）＋16 基線順序假象＋2 衍生元測試（MC-04、SR-LOCAL-13）」；16 項清單（G-05、G-07、G-14、G-16、R-101、R-102、R-12、R-15、R-26、R-32、R-41、R-45、R-51-SR、R-84、R-96、R-99）與回歸報告 `sec09-regression-results.md` §4.2 逐字一致；L201 的 baseline-last 預期 4 項 FAIL（G-01、R-27、R-35、R-48）與 run3 實測一致。L1 標題與 L116 §3 標題仍寫「5 項 FAIL」，但 §3 內容為該 5 項已知接受項的逐項分析，標題所指並非反序總數；易誤讀，列為觀察項 O-R2-1，不須重跑。
- **ROLLBACK.md §5.1a，正確**：0014 SHA `8d4ca54d…`、1417 行、D-REV-SEC09-01 修復註（補寫舊 canonical 列不以本帖有無對話為條件、兩處先查存在性再寫入、412 項＝408／1／1／2、未解釋 FAIL 零）皆與複審員實測一致；物件計數表（表 20／政策 35／觸發器 63／92／函數 50／索引 56／外鍵 29／DEFINER 20／視圖 1）與 §1.4 實測一致；O-1 修復描述（`REVOKE ALL` 收回全部權限位）與 §3 實測一致。
- **TEST_PLAN.md T-REV-22，正確**：SEC-09 修復補充段的 SHA `8d4ca54d…`、1417 行、修復前 `cd060910…`／1367 行、補寫規則、兩處存在性檢查、MC-24「曾 12／14，修復後 12／12」（旁證見 §3）、新增 14ae／14af／14ag、標準輪 412 項＝408／1／1／2、物件計數不變，皆與複審員實測一致；證據路徑 `sec09-fix/sec09-fix-standard.log` 存在（第二輪日誌）。

## 6. 缺陷清單與觀察項

### 缺陷：無

### 觀察項（P3，不須重跑、不阻斷交付）

- **O-R2-1：A5 標題殘留「5 項 FAIL」字樣。**`sec09/05-timezone-analysis.md` L1 標題與 L116 §3 標題仍寫「反序回歸 5 項 FAIL」，雖內文（L13、L200–201）已正確修正為 23 項組成，標題仍易被誤讀為反序總數。建議日後改為「反序回歸已知接受 5 項 FAIL 逐項分析」等寫法；純文件措辭，不須重跑。
- **O-R2-2：並行落敗者仍可能留 1 筆幽靈稽核列。**兩處寫入保留 `ON CONFLICT DO NOTHING` 作並行 backstop；並行 relink 落敗者仍會走一次推測寫入並留下幽靈稽核列（§3 實證機制）。0014 註解已載明此殘留（「未覆蓋」）；MC-24 的別名列＝稽核列檢查會在發生時抓到。範圍極窄（須同一別名並行 relink），不須重跑。
- **O-R2-3：`v_context_key_audit` 的 anomaly 欄在無權讀別名表的角色下會誤報。**tester 讀視圖時探針 4 帖計得 2 筆異常，service_role 下為 0（§3 附註）。預期讀者僅 service_role，anon／authenticated 已零權限；正式環境無 tester 角色。不須重跑。

### 流程備註（非產品缺陷）

- 修復工人兩輪標準輪共用同一 `sec09-fix/` 日誌檔名，第二輪覆寫第一輪日誌，第一輪結果僅以其報告文字留存。本複審改以獨立目錄 `sec09-review2/` 重跑，未覆寫既有日誌；「修復前 MC-24 12／14」字面數字因此無法由日誌覆核，改以機制實證＋算術旁證（§3）。建議日後每輪使用獨立日誌目錄。

## 附：證據路徑

- 複審員標準輪：`dbtest/stage-b/sec09/sec09-review2/sec09-review2-standard.log`（主庫）、`sec09-review2-standard-control.log`（對照庫）、`sec09-review2-standard-dualcompare.log`、`sec09-review2-standard-scenb.log`、`sec09-review2-standard-scale.log`、`sec09-review2-standard-drill22/25/26.log`、`sec09-review2-standard-deno.log`、`sec09-review2-standard-mc27.log`；主控台輸出 `/tmp/review2-run.out`（凍結核對＋物件計數）。
- 靜態閘門：`dbtest/stage-b/sec09/sec09-review2/mc23-static-check.log`；Deno：`dbtest/stage-b/sec09/sec09-review2/deno-check.log`、`deno-test.log`；MC-28 差異檔：`mc28-baseline-diff.txt`、`mc28-tz-diff.txt`。
- 重跑腳本：`dbtest/rebuild-sec09-review2.sh`（僅改 LOGD 與日誌前綴，邏輯與 `rebuild-sec09-fix.sh` 一字未動）。
- 探針：原審查探針 `/tmp/review-alias-probe.sql`（逐字複本 `/tmp/review2-probe/review-alias-probe.sql`，僅改 6 行 `\c` 資料庫名）；探針輸出 `/tmp/review2-probe/probe.out`；探針庫 `chasing_review2_probe`（0001–0014 全新套用，零錯誤；複審結束後保留，未動任何產品檔案）。

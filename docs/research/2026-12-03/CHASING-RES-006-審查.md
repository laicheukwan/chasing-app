# CHASING-RES-006 獨立審查報告

- 任務 ID：CHASING-RES-006-REVIEW
- 審查對象：CHASING-RES-006（研究日期 2026-12-03）
- 審查日期：2026-12-03
- 審查員：獨立審查員（與研究執行者分離）
- 工作目錄：`~/workspace/research/chasing-res-001-004/`
- 狀態：REVIEWED / 審查完成（本報告為審查意見，不構成 APPROVED）
- 審查方法與限制：全程只以 `muse.read` 純文字閱覽讀檔、以 `browser.open` 讀取公開網頁；**未執行任何程式碼、未跑驗證腳本或測試、未在任何倉庫內跑 git 指令、未 clone、未修改任何被審查檔案、未推送**。因此 JSON 檔案的機器可讀性、UUID／日期的程式化校驗、夾具預期 verdict 的實跑結果，皆無法由本次審查獨立證實——報告本身亦如實標明此限制（見 §3）。R06-02 的審計結論未重讀原始碼覆核（審計對象 `/tmp/chasing-audit-00515f78/` 工作樹不在本次審查對象清單內）；本次僅核對 R06-02 與合併回報之間的一致性及其自述限制。

## 審查對象清單（皆已讀取）

- `CHASING-RES-006-回報.md`（合併回報）
- `R06-01-身份原型補正.md`、`R06-02-採集架構審計.md`、`R06-03-Source-Registry.md`、`R06-04-三團跨平台可行性.md`、`R06-05-Event-Registry.md`、`UI-DATA-CONTRACT.md`（R06-06）、`R06-07-擴展與成本評估.md`
- `prototype/artists-v2.json`、`prototype/fixtures/fixtures.json`、`prototype/source-registry.json`
- 抽查既有文件：`prototype/artists.json`、`共用資料模型補正.md`、`CHASING-RES-005-回報.md`、`prototype/validation-result.md`

## 1. HEAD 核對（GitHub API，2026-12-03 01:51 UTC 抓取）

以 `browser.open` 讀取三個分支的 API 端點，結果如下：

| 分支 | 報告所稱 | API 實測 HEAD | 結論 |
|---|---|---|---|
| `research/data-sources` | `06b9eeb28b30a7ac70645e1b8aaa15106534f841` | `06b9eeb28b30a7ac70645e1b8aaa15106534f841` | ✅ 一致 |
| `main` | `c9a49c72`（前綴） | `c9a49c72d1eaaa9592782cdde70f651552a78a13` | ✅ 一致 |
| `v0.2-accounts-sync` | `00515f78`（前綴） | `00515f782d4360e6e3db6f66be66718ef4311fc3` | ✅ 一致 |

補充說明：

- `research/data-sources` 遠端 HEAD 的提交訊息為「research: CHASING-RES-005 corrections and artist identity prototype (2026-12-03)」，基準 `868162299feda772205f27cf99b6023d06241bda`，狀態 RESEARCHED / PENDING REVIEW。**遠端 HEAD 仍是 RES-005 的提交，RES-006 文件尚未推送**——與合併回報 §12「待推送核對後填寫遠端 commit 與 blob SHA」的表述一致，非出入。
- `v0.2-accounts-sync` HEAD 提交訊息為 V02-SEC-07（2026-12-03 00:38:51Z），與 RES-005 回報 §1.4 所述一致。
- `main` HEAD 為 chasing-bot 自動更新提交（2026-12-02T15:29:57Z），SHA 前綴仍為 `c9a49c72`，與報告一致。
- 研究基準 `868162299feda772205f27cf99b6023d06241bda` 在 `artists-v2.json`（`baseline_commit`）、R06-03／R06-05／R06-07／UI-DATA-CONTRACT 各文件首部皆一致；`branch_parent_commit` `cfa4b438a829b8762be8b5335c41e051ef382f6e` 與 RES-005 回報所述研究分支父提交一致。

## 2. 一致性核對

### 2.1 合併回報與各分報告一致

抽查結果：**大致一致，未發現數字或結論的實質出入**。

- R06-01：合併回報 §1 的七筆 UUID v4、關聯用 slug、MBID／QID 雙缺規則、RES-005 腳本 6 類覆蓋缺口、夾具 PASS 4／FAIL 10，皆與 R06-01 §1／§6.3／§7 一致；「未經腳本實跑」的限制在合併回報 §1、§8、§9 三處皆有保留。
- R06-02：合併回報 §2 的 7 來源寫死、state.json 3 鍵全 null、KST 快照兩項後果、每小時必提交、event_id 風險 R1–R6、待確認 9 項，皆與 R06-02 摘要／§1／§3／§4／§7 一致。
- R06-03：合併回報 §3 的四層架構、7 筆來源清單與狀態（berriz-ive active、starship-notice active、ive-official-site degraded、x-ivestarship、youtube-ivestarship、instagram-ivestarship degraded、ticketmaster-discovery pending_review 且未掛藝人），皆與 R06-03 §3 及 `source-registry.json` 內容一致。**但 license_status 欄位存在問題，見 Major-1**。
- R06-04：合併回報 §4 的三團評級（IVE 高、aespa 中高、TWICE 中）、Weverse 公告實證、TWICE Schedule 疑似 JS 渲染、Bubble 三團否決、Ticketmaster 5,000 次／日，皆與 R06-04 §1／§3／§4 一致。
- R06-05：合併回報 §5 的兩層身份、拆分／三層匹配／合併保留較早 event_id、測試案例 11 項，皆與 R06-05 §1／§2 一致（§2 表格逐數為 11 項）。
- R06-06：合併回報 §6 的 Artist／Event 多對多、三層時間、phase_id、未知值用 null，皆與 UI-DATA-CONTRACT §1／§2／§5／§7 一致。**但契約漏列 R06-01 新增的 Artist `status` 欄位，見 Minor-4**。
- R06-07：合併回報 §7 的成本表（3／10／30／50／100 團）與硬約束排序，皆與 R06-07 §2.2／§5 一致；各欄數字逐項驗算無誤（見 §2.3）。

### 2.2 內部數字自洽

- **events.json 147／148 discrepancy：如實標示，無隱瞞。**R06-02 §1.7、§7.1 明確寫出 ARCHITECTURE.md 稱 148、MEMORY.md 稱 147、未全文計數、UNVERIFIED；合併回報 §2、§7、§9 三處皆保留此標示；R06-07 §1 亦標「條數 UNVERIFIED」。**小瑕疵**：R06-05 §3 在未加 UNVERIFIED 標註的情況下寫「現有 `data/events.json` 147 筆（2026-01-09 至 2027-01-31，含 33 場簽售會，見 MEMORY.md）」，與 R06-02 的待確認狀態不一致（見 Minor-5）。
- **R06-07 成本數學：逐項驗算無誤。**YouTube：每頻道 2,400 單位／天，3 團 7,200（72%）、10 團 24,000（2.4 倍）、30 團 72,000、50 團 120,000、100 團 240,000；4 頻道 9,600 未超、第 5 頻道起超額的推論正確。X：每團每月 $0.15–0.5，3 團 $0.45–1.5、100 團 $15–50，線性一致。IG：每團約 $10／月，3 團 ~$30、10 團 ~$100、100 團 ~$1,000，一致。events.json：每筆約 1 KB 的假設下，441 筆 ~0.4 MB、1,470 筆 ~1.5 MB、4,410 筆 ~4.4 MB、7,350 筆 ~7.4 MB、14,700 筆 ~15 MB，換算一致。但須注意：**147 筆基數本身 UNVERIFIED、每筆 1 KB 未量測**，衍生表數字繼承此不確定性；R06-07 §1 有標註，表格內未重複提醒（見 Minor-3 的一部分）。
- **R06-02 單價數學**：X 30–90 條／月 × $0.005 = $0.15–0.45，報告寫「約 $0.15–0.5」合理；IG 12 條 × 12 次／天 × 30 天 = 4,320 條 × $2.30／1,000 = $9.94，報告寫「≈ $10」正確。
- **「30 處 UNVERIFIED」（R06-04）計數無法重現**：R06-04 內文未給出總數；本次目視清點內文「UNVERIFIED」字樣約 24 處，另 §8 列出 18 項待確認事項（兩集合高度重疊、非相加關係）。合併回報 §4 的「文中 30 處 UNVERIFIED」未說明計數方法，無法由報告本身重現（見 Minor-1）。

### 2.3 artists-v2.json 與 artists.json 對照（抽查）

逐筆比對七筆紀錄的事實值（artist_id、uuid、MBID、QID、出生日期、姓名、aliases、sources、license_notes、members／member_of、debut_date_candidates、legacy_mapping s1–s10）：**v2 與 v1 逐字一致，無事實值改寫**；v2 僅新增結構欄位（每筆 `status: active`、`identity_checks`；頂層 `association_rule`、`uuid_role`、`external_id_policy`、`validation_layers`、`r06_01_note` ×2、`r06_01_changes`、`schema_version`／`task_id`／`based_on_*`）。與 R06-01 §5「僅做結構補正」的宣稱相符。

七筆 UUID 目視覆核（本次審查獨立逐字核對版本位與 variant 位）：

| artist_id | uuid | 版本位 | variant 位 |
|---|---|---|---|
| `ive` | `6a5d3421-d604-446d-9d8b-e2d5de08166a` | 4 | 9 |
| `anyujin` | `aedcfac7-7016-4e6b-a1f3-67cdd6784bba` | 4 | a |
| `gaeul` | `a407dc12-5774-441d-8e92-d43190abed2c` | 4 | 8 |
| `wonyoung` | `525d91b9-6238-44d9-a597-26125237356b` | 4 | a |
| `liz` | `ee1de04d-5064-4017-8663-9ccc9a66b048` | 4 | 8 |
| `rei` | `e861d2ce-a42e-47ca-b99d-efe3f5a62efa` | 4 | b |
| `leeseo` | `80ca3b72-1148-4f79-9839-a4e16260fa8e` | 4 | 9 |

七筆皆為 v4 形狀、互不相同、與 artist_id 一一對應；七筆 MBID 目視亦皆符合 v4 形狀。**但此為人工目視結果，非腳本輸出**——與報告自述的限制一致，正式採用前仍須實跑覆核。

另確認：v1 原型本身無每筆 `status` 欄位（R06-01 §5 C5 的缺口描述屬實）；v1 的 `merge_and_redirect_policy` 文字已提及「被合併筆標記 status 為 merged」，但紀錄層確無該欄位，R06-01 的指正成立。

## 3. 測試結果核對

### 3.1 RES-005 的 116/116

- `prototype/validation-result.md` 所載：116 項檢查、通過 116 項、失敗 0 項，逐條 PASS 清單完整（`uuid_format`、`mbid_format`、`external_id_missing_still_allowed`、`mbid_matches_res002_verified_values` 等皆在列）。合併回報與 R06-01 稱「116/116 通過」**記載屬實**。
- R06-01 §6.1 的關鍵區分正確且重要：**116 項全部屬於 Layer 1（格式與內部一致性）**，其 MBID／QID 一致性檢查依賴前輪實測期望值快照，本身不是一次新的 API 實測。合併回報 §1、§8 亦如實表述為格式檢查層面的結果，未誇大為身份實測。
- R06-01 §6.3 所列 7 項腳本覆蓋缺口，經與 `validation-result.md` 逐條對照屬實：檢查清單中確無版本位檢查、無日曆日期解析（僅 `dob_iso_format` 正則）、`member_of` 檢查僅體現為 `person_member_of_consistent`／`group_members_match_persons`（未見通用目標存在性檢查）、無 per-record `status`、無狀態一致性檢查、`debut_date_candidates`／`redirects`／`previous_ids` 形狀皆未出現在檢查清單中；`external_id_missing_still_allowed` 的說明文字亦如 R06-01 所述，僅證明原型中存在 null 的外部 ID，未證明 MBID＋QID 雙缺可建檔。

### 3.2 R06-01 的 14 個夾具

夾具設計方向正確：FX-01（同名）、FX-02（改名）、FX-06（非 v4 UUID）、FX-07（重複 uuid）、FX-08（懸空關聯）、FX-09（2004-13-40）、FX-10（單向關聯）、FX-11（關聯誤用 uuid）、FX-12（Event.artist_ids 誤用 MBID）、FX-13（redirects 自指）、FX-14（空字串）的預期 verdict 與其觸發規則在個案層面皆合理；FX-06 的 uuid `123e4567-e89b-12d3-a456-426614174000` 第 3 組確為版本 1，FX-09 的 `2004-13-40` 確非真實日期，FX-11 的 members 值確為 uuid 字串而非 slug。`expected_summary`（PASS 4、FAIL 10、共 14）與個案加總一致。

**但預期 PASS 的 4 案在完整規則集下站不住腳（見 Major-2）**，且全部 14 案的預期 verdict 皆未經腳本實跑——報告對此有如實標註（R06-01 §7、合併回報 §1／§8），標註本身無問題，問題在夾具內容與規則文字之間的不一致。

## 4. 來源證據抽查

### 4.1 已確認相符（本次審查以 browser.open 直接讀取）

| 抽查項 | 報告描述 | 實測結果 |
|---|---|---|
| Weverse aespa 公告 `weverse.io/aespa/notice/36692` | 首爾場 8/7–8 高尺巨蛋、票價 ₩198,000／₩165,000、限購每人每場 2 張、7 歲以上、Melon Ticket、預售／一般售票時間 | ✅ 逐字相符：2026-08-07（五）19:00、2026-08-08（六）19:00 KST，高尺天空巨蛋，票價與限購、年齡、韓國 Melon 驗證期 06-19 10:00–06-24 23:59:59、粉絲會預售 06-24 20:00、全球 Melon 06-25–06-29、一般售票 06-30 20:00 KST，皆與 R06-04 §3.2.2 一致。星期亦正確（8/7 為週五）。 |
| Weverse 巡演全表 `weverse.io/aespa/notice/35057` | 首爾 8/7–8、台北 8/11、聖保羅 9/4、聖地牙哥 9/6、利馬 9/9、墨西哥城 9/11、北美 9/15–10/11、歐洲 2027-01-14 曼徹斯特至 2027-02-02 巴黎 | ✅ 相符（小註：9/9 一站頁面原文為「SAN MIGUEL」，報告寫「利馬」為意譯，San Miguel 為利馬市轄區，實質無誤）。 |
| TWICE 官網 Schedule `twice.jype.com/schedule` | 月曆＋圖例結構已驗證，但文字抓取未提取到具體事件內容，疑似 JS 渲染 | ✅ 相符：頁面存在，月曆格（SUN–SAT）與圖例 T／E／A／R／S 皆可見，另有「14 THURSDAY」字樣，但無具體事件標題／時間；R06-04「須 live browser 實測」的保留正確。 |
| TWICE Wikidata QID Q20645861 | R06-04 §2 稱本次搜尋返回 Wikidata 頁面 | ✅ 相符：`wikidata.org/wiki/Q20645861` 標題為「Twice」，描述為「TWICE (South Korean girl group)」。 |
| GitHub Actions 公開倉庫免費 | R06-07 §1：公開倉庫標準 runner 免費且無分鐘上限 | ✅ 實質相符：GitHub 官方計費文件明文「Standard GitHub-hosted runners in public repositories」免費且不扣減 included compute usage；Free 方案 included compute usage 為 $12／月（R06-07「每月 $12（約 2,000 個 Linux 分鐘）」與 $0.006／分鐘的 2 核費率換算一致）。**但報告內未附官方文件 URL**，僅寫「GitHub 官方文件，2026-09-13、2026-11-07 二手整理交叉核實」，來源不可直接追溯；且「無分鐘上限」四字未見於本次讀取的計費頁原文，屬轉述而非引文（見 Minor-3）。 |

### 4.2 Berriz 條款頁——本次審查的新發現（Major-1 的關鍵證據）

R06-04 §3.1.2 誠實標示「本次未在條款全文中逐條核實自動化存取／爬取禁令」，此保留本身無誤。但本次審查直接讀取條款頁 `https://statics.berriz.in/policy/en/terms_250630.html` 前 201 行即見以下直接相關條文：

- Article 8(1)：內容僅供「personal and non-commercial purposes only」；
- Article 8(3)(1)：禁止將服務或內容用於商業目的；
- Article 8(3)(2)：禁止未經授權複製或散布內容；
- Article 8(3)(7)：禁止以未經授權方式存取伺服器或網路系統；
- Article 4(4)：公司可因「inappropriate system access」拒絕申請或終止合約。

亦即：條款中與自動採集最相關的限制，並非藏在全文深處，而是集中在第 8 條前段。R06-04「待確認」的定性仍成立（全文未逐條核對），但「尚未核實」不應再被理解為「尚無跡象」——**現有每小時自動抓取 Berriz 公告／日曆並公開轉載的作法，在條文字面上已存在直接衝突的跡象**。此點超出 RES-006 的文件範圍（涉及現行正式採集器的合規定位），須另行決策；但它直接導致 Major-1。

## 5. 授權邊界核對

- **皆在研究目錄內**：本輪 11 份交付物皆位於 `~/workspace/research/chasing-res-001-004/`（含 `prototype/` 子目錄），未見正式檔案修改的表述；各文件皆明文「不修改正式前端／採集器／data／Actions／migration／Supabase」，合併回報 §12 亦重申 main 與 v0.2-accounts-sync 未動（經 §1 API 核對屬實）。
- **無 APPROVED 標記**：全部 RES-006 文件皆標 `RESEARCHED / PENDING REVIEW（未標記 APPROVED）`；全文通讀未見將 RES-006 本身標為已批准的表述。唯一出現的「批准」字樣皆指向既有事項（如 R06-02 引述的 D014、RES-005 回報所述 SEC-07 八項政策），非對本輪研究的批准。
- **無捏造的 API key／平台 ID／憑證**：全文未見任何 key、token、密碼或憑證值。平台 ID 皆為已驗證的公開值（Berriz communityId=7、YouTube 頻道 `UC-Fnix71vRP64WXeo0ikd0Q`、各官方 handle）；查不到的 ID（Weverse 數字 communityId、X／YouTube 數字用戶／頻道 ID、Ticketmaster attraction ID、aespa QID、TWICE MBID）皆留空並標 UNVERIFIED，未猜測填補。R06-03 的 `ticketmaster-discovery` 亦未掛任何藝人、未申請 key。
- **既有文件抽查**：`prototype/artists.json` 與 `共用資料模型補正.md` 的內容與 RES-005 回報所述一致；共用資料模型補正的 Event `status` 枚舉含 `removed`，與 R06-06 契約的 `merged` 存在漂移（見 Minor-4）。「原有研究文件未改動」的宣稱，僅憑純文字閱覽無法驗證檔案層級的修改狀態（無 git 比對）；但 `artists.json` 七筆事實值與 RES-005 回報表逐字一致，內容層面無擅改跡象。

## 6. 問題清單

### Blocker（阻斷推送）：無

本次審查未發現須整批否決推送的阻斷級問題。合併回報與分報告的核心事實、數字與限制標示整體誠實，HEAD 核對全部通過，關鍵來源抽查全部相符。

### Major（重大，修正後再推送，或推送時明文登記為已知缺陷）

**Major-1｜`prototype/source-registry.json` 三筆 `license_status: verified` 與報告自身規則及證據矛盾**

- R06-03 §1.2 自定：`verified` =「已核對使用條款，允許採集」，且「未核對前一律 `review_needed`」。
- 但 JSON 中 `berriz-ive`、`x-ivestarship`、`youtube-ivestarship` 三筆皆標 `verified`，而：
  - `berriz-ive` 自身的 `license_note` 即寫「Berriz 使用條款全文未逐條核對商業使用條件……仍列為待確認」，同一筆紀錄內狀態與附註直接矛盾；其附註「行程事實引用屬合理使用範圍」是一項無依據的法律結論；
  - R06-04 §3.1.2 明言 Berriz 條款未逐條核實；本次審查讀取條款頁後更確認第 8 條含「僅個人非商業使用、禁未經授權複製／散布、禁未經授權存取伺服器」等條文（見 §4.2），`verified` 不成立；
  - `x-ivestarship`：R06-04 §4.1 明言「本次未逐條核實 X 條款對轉載行程資訊的限制」；
  - `youtube-ivestarship`：R06-04 §4.2 表明 YouTube 配額說法引述二手整理、「須以官方文件為準」。
- 其餘四筆（starship-notice、ive-official-site、instagram-ivestarship、ticketmaster-discovery）皆正確標為 `review_needed`，更顯三筆 `verified` 為不一致，而非統一口徑。
- 風險：Registry 原型是供實作直接取用的配置；`verified` 會被下游誤讀為「條款已核准、可啟用採集」，尤其 Berriz 是現行正式採集器正在使用的來源。
- 建議修正：三筆皆改為 `review_needed`，刪除或修正 berriz-ive 的「合理使用」斷言；在 R06-03／合併回報登記 Berriz 條款第 8 條的審查發現（本次審查 §4.2），並將 Berriz／Weverse／FANS 的條款逐條核對列為啟用前置條件（R06-04 已有此意，應貫徹到 Registry）。

**Major-2｜`prototype/fixtures/fixtures.json` 預期 PASS 的 4 案在完整規則集下不成立**

夾具的用途是「供未來驗證腳本逐案比對預期 verdict」；但預期 PASS 的 FX-01、FX-02、FX-04、FX-05 若以 R06-01 §6.2 的完整規則集執行，將因以下原因失敗：

- **全部 14 案的 artists 紀錄皆無 `sources` 欄位**：R-sources-present 要求「每筆至少一個來源 URL」，FX-01／FX-02／FX-05 為 `verified`／`unverified` 紀錄皆無來源，將全數觸發該規則。FX-01、FX-02 另為 `verification_status: verified` 卻無 `verified_at`，亦違反 R-verified-at（`verified` 筆必填）。
- **FX-04 主筆的 redirects 缺 `redirect_to`**：主筆 `luna` 的 redirects 僅含 `merged_from`，無 `redirect_to`；但 R06-01 §5 C7 與 §6.2 R-redirect-no-self-loop 皆要求「redirects 每項須含 `redirect_to`」。按規則文字，FX-04 應 FAIL，與預期 PASS 矛盾。
- **FX-04 被合併筆的 QID 未留檔**：被合併筆 `luna-dup` 的 QID 由 `Q100000005` 清空為 null，但 `previous_ids` 僅收錄 MBID 舊值，未收錄 QID 舊值；R-merge 要求「MBID／QID 清空並移入 `previous_ids`」，QID 舊值已遺失。
- 上述問題在 R06-01 §7 的夾具說明中未聲明「夾具僅測試列示規則、不含完整必填欄位」；`fixtures.json` 的 `note` 亦稱 expected 為「依 R06-01 驗證規則的預期整體 verdict」，「整體」二字使此矛盾無法以「僅測部分規則」開脫。
- 建議修正（二選一）：(a) 補齊夾具：每筆補 `sources`（虛構來源 URL 須標明為夾具專用）與 `verified_at`，FX-04 主筆補 `redirect_to: luna`（或修正規則文字，明確主筆 redirects 可免 `redirect_to`），被合併筆的 `previous_ids` 補 QID 舊值；(b) 明文限定夾具的驗證範圍為 `expected_failed_rules` 所列規則，並在 R06-01 §7 與 fixtures `note` 中寫明，預期 verdict 不含未列規則的檢查。任一修正皆須在實跑覆核時重新比對。

### Minor（輕微，建議修正，不阻斷推送）

**Minor-1｜合併回報「R06-04 文中 30 處 UNVERIFIED」計數無法重現。**R06-04 內文未給總數；本次目視清點內文「UNVERIFIED」字樣約 24 處，§8 另列 18 項待確認（兩集合重疊）。建議改為「約 30 處」或註明計數方法（是否含 §8 清單、是否含「待確認事項」標籤）。

**Minor-2｜R06-04 §3.1.4 IVE Bubble 成本敘述自相矛盾。**「IVE 全團 6 人全訂約 US$24／月，已超用戶月預算 ¥200（約 US$28，視匯率而定，6 人即近乎用盡……）」——US$24（約 ¥170）並未超過 ¥200，「已超」與括號內的「近乎用盡」互相矛盾。TWICE 9 人約 US$32–36／月「已超 ¥200」的說法正確，應比照修正 IVE 一句為「接近用盡、未計其他來源成本即無餘裕」。

**Minor-3｜R06-07 GitHub Actions 來源引用與措辭。**(a) §1 表格的來源欄僅寫「GitHub 官方文件，2026-09-13、2026-11-07 二手整理交叉核實」，未附官方文件 URL，讀者無法直接追溯；建議補上計費文件連結（本次審查確認的官方頁：GitHub Docs「About billing for GitHub Actions」）。(b) 合併回報 §7 寫「（2026-12-03 搜尋核實）」，與 R06-07 的 2026-09-13／2026-11-07 日期不一致。(c) 「無分鐘上限」未見於計費頁原文，建議改為「公開倉庫標準 runner 免費（不扣減額度）」的精確表述。(d) R06-07 §6「chasing-app 是否為公開倉庫（為公開，須核實）」一句自相矛盾（既斷言公開、又稱須核實），建議改為「chasing-app 為公開倉庫（GitHub Pages 託管可佐證），正式引用前再核實」。

**Minor-4｜UI-DATA-CONTRACT 與 R06-01／RES-005 的欄位漂移。**(a) 契約 §1 Artist 表未列出 R06-01 新增的每筆 `status` 欄位（active／merged），而契約自稱來源為 `artists-v2.json`；建議補列。(b) 契約 §2 Event 表的 `timezone_iana` 標 `required`，規則卻寫「無法確認為 null，不得推測」——required 與 nullable 矛盾，應改為 nullable。(c) Event `status` 枚舉：契約為 active／cancelled／changed／merged，RES-005《共用資料模型補正》§1 為 active／cancelled／changed／removed——`removed` 與 `merged` 的差異未說明（前者似為快照狀態語義滲入 Event），建議統一或註明分工。

**Minor-5｜R06-05 §3 未帶 UNVERIFIED 標註寫出 147 筆。**「現有 `data/events.json` 147 筆（2026-01-09 至 2027-01-31，含 33 場簽售會，見 MEMORY.md）」未提及 ARCHITECTURE.md 的 148 筆說法，與 R06-02 的待確認狀態不一致；建議補「條數 UNVERIFIED（147／148 待核）」。

**Minor-6｜R06-07 衍生表未重複提醒基數不確定。**§2.2／§2.4 的擴展數字建立在「約 147 筆／年」與「每筆約 1 KB（未量測）」兩個假設上；§1 雖有標註，但表格本身未附註，讀者易將衍生數字當作實測值。建議在表頭或表下加一行假設提醒。

## 7. 推送結論

**結論：有條件可推送——修正 Major-1 與 Major-2 後推送；若不修正即推送，須在合併回報中明文登記兩項為已知缺陷。**

- **無 Blocker**：HEAD 三分支核對全數通過；合併回報與分報告無實質數字或結論出入；147／148、116/116 的性質、未經腳本實跑等限制皆如實標示；關鍵來源抽查（Weverse 36692／35057、TWICE Schedule、Berriz 條款頁、GitHub 計費文件、TWICE QID）全部相符或實質相符；授權邊界乾淨（研究目錄內、無 APPROVED、無憑證／捏造 ID）。
- **修正後推送的具體內容**：
  1. `prototype/source-registry.json`：`berriz-ive`、`x-ivestarship`、`youtube-ivestarship` 的 `license_status` 由 `verified` 改為 `review_needed`；刪除或修正 berriz-ive `license_note` 中的「合理使用」斷言；合併回報 §10 增補 Berriz 條款第 8 條的審查發現（本報告 §4.2）。
  2. `prototype/fixtures/fixtures.json` 及 R06-01 §7：按 Major-2 的 (a) 或 (b) 方案修正，使預期 verdict 與規則文字一致。
  3. Minor-1～Minor-6 建議同批修正（皆為文字級改動，無須重做研究）。
- **若選擇不修正而直接推送**：必須在合併回報 §9（限制）中逐條登記 Major-1（Registry 三筆 license_status 高估，Berriz 條款第 8 條待合規決策，不得據此啟用採集）與 Major-2（夾具預期 PASS 僅在規則子集下成立，實跑前須先補齊或限定範圍），否則下游實作可能誤把 Berriz 當作已核准來源，或把夾具預期當作可直接比對的標準答案。
- **推送後仍待辦（非本次推送的前提）**：JSON 解析＋驗證腳本實跑一次（含 14 案夾具逐案比對）；TWICE Schedule 頁 live browser 實測；Weverse／Berriz／FANS 條款逐條合規判斷；Ticketmaster key 申請決策；events.json 147／148 條數全文計數。以上皆為報告本身已列出的待確認事項，本次審查同意其保留方式。

## 附錄：本次審查的核對軌跡

- GitHub API（browser.open，2026-12-03 01:51 UTC 抓取）：`api.github.com/repos/laicheukwan/chasing-app/branches/research/data-sources`、`.../branches/main`、`.../branches/v0.2-accounts-sync`。
- 公開網頁（browser.open，2026-12-03 01:46–01:53 UTC 抓取）：`weverse.io/aespa/notice/36692`、`weverse.io/aespa/notice/35057`、`twice.jype.com/schedule`、`statics.berriz.in/policy/en/terms_250630.html`（前 201 行）、`docs.github.com/.../about-billing-for-github-actions`、`wikidata.org/wiki/Q20645861`。
- 文件閱覽：§開頭所列 15 份文件全文（含兩個單行 JSON 原型全文）。
- 未執行事項：未執行任何程式碼、驗證腳本或測試；未跑 git 指令；未修改被審查檔案；未推送。本報告為本次審查唯一新增檔案。

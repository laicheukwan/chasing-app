# R07-04｜夾具實跑報告（CHASING-RES-007-A）

- 任務 ID：CHASING-RES-007-A
- 研究日期：2026-12-04
- 工作目錄：`~/workspace/research/chasing-res-001-004/`
- 驗證腳本：`prototype/validate-res007.py`（`python3 validate-res007.py --log prototype/test-log-res007.md`）
- 完整測試日誌：`prototype/test-log-res007.md`（與下述結果為同一次執行 `--log` 輸出）
- 狀態：RESEARCHED / PENDING REVIEW（未標記 APPROVED）
- 性質：研究目錄內的驗證報告。**不修改正式採集器、Actions、前端、正式資料庫、main、`v0.2-accounts-sync`、migration 或 Supabase；不推送、不合併。**

## 0. 驗收判讀（先讀）

任務要求「既有 14 個身份夾具全部 PASS」，其完整含義見任務書第 3 點：**若夾具預期 FAIL，須說明是夾具本身預期 FAIL（負向測試）還是實作缺陷**。本報告的判讀標準：

- **verdict 一致即為通過**：實跑 verdict（PASS／FAIL）與夾具 `expected` 一致。
- 預期 PASS 的夾具（FX-01／02／04／05、EX-01／03／05／06／09／10）實跑必須為 PASS。
- 預期 FAIL 的夾具（其餘 10 案身份＋7 案活動）為**負向測試**：實跑 FAIL 即為通過，代表驗證規則正確攔下錯誤資料；不是實作缺陷。
- `expected_failed_rules` 為 v2 編號（`fixtures.json` 檔案凍結未改），本輪**不作字面比對**，只作 v2→v3 對照（見 §2.2）；任一預期 FAIL 案若實跑為 PASS，即為實作缺陷——本輪無此情況。

## 1. 總結果

| 驗證對象 | 檢查數 | 通過 | 失敗 | 判定 |
|---|---|---|---|---|
| `prototype/artists-v3.json`（Artist Registry v3，7 筆） | 257 | 257 | 0 | 全部通過 ✅ |
| `prototype/events-v1.json`（Event Registry v1，14 筆） | 333 | 333 | 0 | 全部通過 ✅ |
| 既有身份夾具 `prototype/fixtures/fixtures.json`（14 案） | 14 案 verdict | 14 案一致 | 0 案不一致 | 全部一致 ✅ |
| 補充活動夾具 `prototype/fixtures/fixtures-events-res007.json`（13 案） | 13 案 verdict | 13 案一致 | 0 案不一致 | 全部一致 ✅ |

- 身份夾具：預期 PASS 4 案實跑皆 PASS；預期 FAIL 10 案實跑皆 FAIL（負向測試通過）。
- 補充活動夾具：預期 PASS 6 案實跑皆 PASS；預期 FAIL 7 案實跑皆 FAIL（負向測試通過）。
- **實作缺陷：0 件。未解決項目：0 件。**（見 §6）

## 2. 既有 14 個身份夾具逐案結果

夾具檔 `prototype/fixtures/fixtures.json`（`fixtures_version: r06-01-fixtures-1`）**未修改**：本輪只讀取執行；預期結果、預期規則、夾具內容皆保持 2026-12-03 原樣。

| 夾具 | 標題 | 預期 | 實跑 | 預期觸發規則（v2，夾具原文） | 實跑觸發規則（v3） | 判定 |
|---|---|---|---|---|---|---|
| FX-01 | 同名兩人（虛構） | PASS | PASS | — | — | 一致 ✅ |
| FX-02 | 改名，artist_id 不變 | PASS | PASS | — | — | 一致 ✅ |
| FX-03 | 合併未處理：兩筆 active 共用 MBID | FAIL | FAIL | R-mbid-unique | R-mbid-unique | 一致 ✅（負向測試） |
| FX-04 | 合併已處理：merged、MBID 移入 previous_ids | PASS | PASS | — | — | 一致 ✅ |
| FX-05 | MBID 與 QID 同時缺失仍可建檔 | PASS | PASS | — | — | 一致 ✅ |
| FX-06 | 非法 UUID：版本非 v4 | FAIL | FAIL | R-uuid-v4 | R-uuid-v4 | 一致 ✅（負向測試） |
| FX-07 | 重複 uuid | FAIL | FAIL | R-uuid-unique、R-uuid-artist-id-1to1 | R-uuid-unique、R-uuid-artist-id-1to1 | 一致 ✅（負向測試） |
| FX-08 | member_of 指向不存在的 artist_id | FAIL | FAIL | R-assoc-target-exists | R-assoc-target-exists、R-assoc-uses-uuid | 一致 ✅（負向測試） |
| FX-09 | 日期格式錯誤（2004-13-40） | FAIL | FAIL | R-date-valid | R-date-valid | 一致 ✅（負向測試） |
| FX-10 | members 與 member_of 不一致 | FAIL | FAIL | R-members-bidirectional | R-members-bidirectional、R-assoc-uses-uuid、R-assoc-target-exists | 一致 ✅（負向測試） |
| FX-11 | 關聯欄位誤用 uuid 而非 artist_id slug | FAIL | FAIL | R-assoc-uses-artist-id、R-assoc-target-exists | R-assoc-target-exists | 一致 ✅（負向測試，見 §2.2） |
| FX-12 | Event.artist_ids 誤用 MBID | FAIL | FAIL | R-event-artist-ids-uses-artist-id | R-event-artist-ids-uses-uuid | 一致 ✅（負向測試） |
| FX-13 | redirects 自我指向 | FAIL | FAIL | R-redirect-no-self-loop | R-redirect-no-self-loop、R-merge、R-merge-previous-ids-complete、R-redirect-chain-terminates | 一致 ✅（負向測試） |
| FX-14 | 外部 ID 用空字串而非 null | FAIL | FAIL | R-no-empty-string | R-no-empty-string、R-mbid-format | 一致 ✅（負向測試） |

### 2.1 預期 PASS 4 案的說明

- **FX-01（同名兩人）**：名字相同不報錯；artist_id、uuid、MBID、QID 四者皆不同且格式合法。名字不得作識別碼（R-same-name）。
- **FX-02（改名）**：artist_id 仍為 `nova`，舊名在 aliases，MBID／QID 不變。v3 下改名亦不改 uuid，規則相容。
- **FX-04（合併已處理）**：被合併筆 `status=merged`、MBID／QID 已清空並移入 `previous_ids`（舊 MBID 與舊 QID 皆有留檔），主筆 redirects 有 `merged_from`＋`redirect_to` 記載。本案在 v3 下 PASS 的關鍵：驗證器允許 redirects 以 slug 書寫（映射層），只要能解析到登錄藝人；機器關聯欄位才嚴格要求 uuid。該案無 members／member_of 關聯值，故不受關聯鍵變更影響。
- **FX-05（雙缺建檔）**：MBID 與 QID 皆為 null，但 artist_id／uuid 合法、`verification_status` 誠實標 `unverified`（R-status-consistency、R-empty-external-ids）。

### 2.2 v2→v3 規則對照與語義變更（重要）

| v2 規則（夾具原文） | v3 對應 | 說明 |
|---|---|---|
| R-mbid-unique、R-uuid-v4、R-uuid-unique、R-uuid-artist-id-1to1、R-assoc-target-exists、R-date-valid、R-members-bidirectional、R-redirect-no-self-loop、R-no-empty-string | 同名 | 規則不變，逐字對應 |
| R-assoc-uses-artist-id | **R-assoc-uses-uuid（語義反轉）** | v2 要求關聯用 slug、uuid 不得出現；v3 要求關聯用 uuid、slug／MBID／QID 不得出現 |
| R-event-artist-ids-uses-artist-id | **R-event-artist-ids-uses-uuid** | 同上；正確值由 slug 改為已登錄藝人 uuid |

逐案差異說明（verdict 皆不變，僅觸發規則集合有增減）：

- **FX-11（語義反轉，重點）**：原目的為「關聯欄位誤用 uuid 而非 slug」。v3 下 uuid 已是正確的關聯值類型，因此該案**不再因「用了 uuid」而失敗**；它失敗的真正原因是 members 內的 uuid（`78787878-7878-4787-8787-878787878787`）**不在該 dataset 的登錄藝人內**（該 dataset 唯一藝人的 uuid 為 `13131313-...`），即懸空參照（R-assoc-target-exists）。verdict FAIL 保留，但理由已由「類型錯誤」變為「目標不存在」。夾具檔案凍結未改，其 `title`／`purpose`／`reason` 仍為 v2 文字；**本報告為該案在 v3 下的權威解讀**，後續若修訂夾具，應將 FX-11 改寫為「關聯欄位填入未登錄的 uuid」或補一案「關聯欄位填入 slug 即 FAIL」。
- **FX-10**：除預期的 R-members-bidirectional 外，另觸發 R-assoc-uses-uuid 與 R-assoc-target-exists——v3 下 members 填 slug（`duo-member`）本身即違規（機器關聯須填 uuid），且該 slug 值亦不在 uuid 值域內。單向關聯的原問題仍在，三條規則皆指向同一缺陷。
- **FX-08**：除預期的 R-assoc-target-exists 外，另觸發 R-assoc-uses-uuid——`ghost-group` 既非 UUID v4 格式，亦不在登錄藝人內。
- **FX-13**：除預期的 R-redirect-no-self-loop 外，另觸發 R-merge、R-merge-previous-ids-complete、R-redirect-chain-terminates——該筆 `status=merged` 卻未清空外部 ID 留檔（`previous_ids` 為空）、重定向鏈自我循環無法終於 active。原預期規則仍有觸發，附加規則為同一缺陷的不同面向。
- **FX-14**：除預期的 R-no-empty-string 外，另觸發 R-mbid-format——空字串 `""` 同時不是合法 MBID。
- **FX-12**：MBID（`99999999-9999-4999-8999-999999999999`）外形雖為 UUID v4，但**不是已登錄藝人的 uuid**；行程關聯值必須是藝人 uuid，故觸發 R-event-artist-ids-uses-uuid。此案證明「UUID 形狀正確 ≠ 身份正確」，須以登錄表比對。

## 3. 補充測試：活動去重／合併／時間解析／來源衝突（13 案）

夾具檔 `prototype/fixtures/fixtures-events-res007.json`（`fixtures_version: res-007-fixtures-events-1`，新建，與既有夾具分開存放）。每案為獨立 `events` dataset；藝人 uuid 參照以 `artists-v3.json` 為準（驗證器載入比對，不在夾具內重寫藝人表）。來源一律為 `https://example.invalid/prototype-event-source` 佔位符。

| 夾具 | 標題 | 預期 | 實跑 | 預期觸發規則 | 實跑觸發規則 | 判定 |
|---|---|---|---|---|---|---|
| EX-01 | 去重：兩來源指向同一活動（硬匹配） | PASS | PASS | — | — | 一致 ✅ |
| EX-02 | 重複 event uuid | FAIL | FAIL | R-EV-uuid-unique | R-EV-uuid-unique、R-EV-no-silent-duplicate | 一致 ✅（負向測試） |
| EX-03 | 合併已處理：merged、重定向指回主筆 | PASS | PASS | — | — | 一致 ✅ |
| EX-04 | 合併未處理：merged 但無 redirects／merged_from | FAIL | FAIL | R-EV-merged-has-redirect | R-EV-merged-has-redirect | 一致 ✅（負向測試） |
| EX-05 | 時間解析：KST 18:00 對應 UTC 09:00 | PASS | PASS | — | — | 一致 ✅ |
| EX-06 | 時間解析：Berriz 全日程 15:00Z，KST 日期 +1 天 | PASS | PASS | — | — | 一致 ✅ |
| EX-07 | 時間解析失敗：25:00 與 2 月 30 日 | FAIL | FAIL | R-EV-dates-real | R-EV-dates-real（date、starts_at_utc）、R-EV-time-parse | 一致 ✅（負向測試） |
| EX-08 | 來源衝突：場館矛盾，仍標 verified | FAIL | FAIL | R-EV-status-consistency | R-EV-status-consistency | 一致 ✅（負向測試） |
| EX-09 | 來源衝突：進 pending_review 佇列 | PASS | PASS | — | — | 一致 ✅ |
| EX-10 | 平台不同簽售：同日兩場分筆，不合併 | PASS | PASS | — | — | 一致 ✅ |
| EX-11 | 舊 id 碰撞：兩筆共用 legacy_event_id | FAIL | FAIL | R-EV-legacy-unique | R-EV-legacy-unique | 一致 ✅（負向測試） |
| EX-12 | 時間解析失敗：starts_at_utc 與 date 的 KST 日期不一致 | FAIL | FAIL | R-EV-kst-date-consistent | R-EV-kst-date-consistent | 一致 ✅（負向測試） |
| EX-13 | 時間解析失敗：全日程 15:00Z，date 誤寫 UTC 日期 | FAIL | FAIL | R-EV-kst-date-consistent | R-EV-kst-date-consistent | 一致 ✅（負向測試） |

補充說明：

- **EX-02**：除預期的 R-EV-uuid-unique 外，另觸發 R-EV-no-silent-duplicate——兩筆同日／同類型／同平台／同藝人，靜默重複檢查亦將其攔下。兩條規則皆指向同一重複問題。
- **EX-03 與 events-v1 的合併筆互為印證**：同一合併形狀（主筆＋被合併筆雙雙記載重定向、來源移交主筆、uuid 保留）在夾具與原型中皆通過。
- **EX-05／EX-06／EX-12／EX-13**：時間解析四案覆蓋 KST 換算的正反兩面。EX-06 驗證 Berriz 全日程規則（`is_all_day=true` 時 `starts_at_utc` 固定 15:00Z，真實 KST 日期＝UTC 日期＋1 天）；EX-13 證明誤寫 UTC 日期會被攔下（少算一天的同類錯誤，見 R06-02 §3 與 MEMORY.md Berriz 條目）。
- **EX-08／EX-09**：同一衝突輸入、僅 `verification_status` 不同（verified vs pending_review），一 FAIL 一 PASS，證明狀態一致性檢查確實區分兩種處理。
- **EX-10**：去重鍵含 platform（同日同專輯、平台不同即不同活動），與 R06-05 §1.3「平台不同即不同活動」一致。
- **EX-11**：`legacy_event_ids` 全域唯一；跨年沿用舊人工 id（`ive-gda-0110`）會被攔下，與 events-v1 的金唱片大獎案例呼應。

## 4. 測試日誌摘要

完整日誌：`prototype/test-log-res007.md`，由 `python3 validate-res007.py --log prototype/test-log-res007.md` 同一次執行產生（退出碼 0）。日誌結構：

1. `artists-v3.json`：257 項檢查，257 通過，0 失敗（無 FAIL 行）。
2. `events-v1.json`：333 項檢查，333 通過，0 失敗（無 FAIL 行）。
3. 身份夾具 14 案逐案 verdict 與觸發規則（見 §2）。
4. 補充活動夾具 13 案逐案 verdict 與觸發規則（見 §3）。
5. 總結：四項全部一致 ✅。

執行環境：Python 3.12（`python3`），僅用標準庫（`json`、`re`、`datetime`、`zoneinfo`）；離線執行，未呼叫任何外部 API、未連網。

## 5. 驗證分層說明

| 層 | 內容 | 本輪狀態 |
|---|---|---|
| Layer 1 格式檢查 | JSON 結構、slug／UUID v4／QID 格式、日期為真實日曆日期、空字串禁令、必填欄位、唯一性、關聯目標存在、雙向一致性、KST 時間換算 | ✅ 已跑（本報告全部內容） |
| Layer 2 身份核實 | MBID／QID 是否指向同一真實藝人、同名消歧、合併／改名／重定向的人工判定 | 未跑——須人工參與；本輪只檢查機器可驗的形狀與一致性 |
| Layer 3 外部 API 實測 | 以 MusicBrainz ws/2 與 Wikidata wbgetentities 即時查詢核對 | 未跑——本輪未呼叫任何外部 API；MBID／QID／出生日期沿用 RES-002／E1 已驗證結果，v3 僅以程式比對與 v2 快照逐字一致 |

**Layer 1 通過 ≠ Layer 2／3 通過**（沿用 R06-01 §6.1 的關鍵區分）。本報告的「全部通過」僅指 Layer 1。

## 6. 異常及待決策事項

- **實作缺陷：0 件。** 27 案夾具 verdict 全部與預期一致，無任何一案須修正原型／驗證腳本以湊 PASS；夾具預期結果未被竄改（`fixtures.json` 未動，mtime 仍為 2026-12-03）。
- **未解決項目：0 件。**
- **待決策事項**（非缺陷，見 R07-01 §8）：
  1. UUID 作永久關聯鍵的正式採用待 PM 定案；D05／D06 定義在分支文件中查無（SEC-09 前置關卡同一發現）。
  2. FX-11 的 `title`／`purpose`／`reason` 仍為 v2 文字，在 v3 下語義反轉（見 §2.2）；後續修訂夾具時應改寫該案，不宜在本輪擅改凍結的夾具檔。
  3. `fixtures.json` 的 `expected_failed_rules` 為 v2 編號；後續若升級夾具版本，須同步更新為 v3 編號（verdict 不變）。
  4. 多藝人同台（IVE＋aespa）案例因 aespa 未註冊而未收入 events-v1；待 aespa 實查建檔後再補。
  5. 核心分支 HEAD `0b92fa7a` 未能在本地 archive 副本獨立核對（見 R07-01 §8 第 2 點）。

## 7. 檔案清單與 SHA 摘要

研究目錄：`~/workspace/research/chasing-res-001-004/`。以下 SHA-256 為本輪交付時的實測值（`sha256sum`）：

| 檔案 | SHA-256（前 16 碼） | 說明 |
|---|---|---|
| `R07-01-artist-registry.md` | `f5440cf9a1056f72` | Artist Registry 修正說明 |
| `R07-04-fixture-report.md`（本檔） | —（本檔；最終 SHA 以交付時 `sha256sum` 為準，不自列） | 夾具實跑報告 |
| `prototype/artists-v3.json` | `4d928247260d98df` | Artist Registry v3 原型（7 筆） |
| `prototype/events-v1.json` | `0e29b780cf56c0e7` | Event Registry v1 隔離原型（14 筆） |
| `prototype/validate-res007.py` | `3e6278754973f6cf` | 驗證腳本（Layer 1，離線） |
| `prototype/test-log-res007.md` | `5abe2a796d0ffaf3` | 完整測試日誌（同次執行 `--log` 輸出） |
| `prototype/fixtures/fixtures-events-res007.json` | `359fa05898cf3cc1` | 補充活動夾具（13 案） |
| `prototype/build_artists_v3.py` | `137a70f09af483f3` | v3 生成腳本（重現用） |
| `prototype/build_events_v1.py` | `5d9323df7d2a298` | events-v1 生成腳本（重現用） |
| `prototype/build_fixtures_events.py` | `544610ca7f88a9b6` | 補充夾具生成腳本（重現用） |

未修改的先前檔案（mtime 仍為 2026-12-03，僅唯讀讀取）：`prototype/artists.json`、`prototype/artists-v2.json`、`prototype/fixtures/fixtures.json`、`prototype/validate_artists.py`。

### 7.1 完整 SHA-256

由 `sha256sum` 實測（2026-12-04，交付時）：

```
f5440cf9a1056f72444eb7d136613088afa18b9841f77c1c722743ea952798ae  R07-01-artist-registry.md
4d928247260d98df583cef43af4a56f5d3eee4bc5d5a7711fb67e05ec4fe8961  prototype/artists-v3.json
0e29b780cf56c0e7b43499b888ae45588e639e6d315bf42ecdef1c4342f7ad89  prototype/events-v1.json
3e6278754973f6cf80967cb70de656b7bf41ce1d17d0841cdcb5fb66f637f8c3  prototype/validate-res007.py
5abe2a796d0ffaf3697ebd731530cc739710489c81d4975ff3e7ea2a691dab2b  prototype/test-log-res007.md
359fa05898cf3cc19b6ab19087051e711ac52a2f4376a5461c29adc80443b041  prototype/fixtures/fixtures-events-res007.json
137a70f09af483f3b99c3e9bbd587421452883d87315a32c5374fdeb04732c2a  prototype/build_artists_v3.py
5d9323df7d2a298deb0787dc5571080e6c1c4e85e03b32ec09e2988135b4b2eb  prototype/build_events_v1.py
544610ca7f88a9b688da083c99fe1a63933eef4d2a582da1ddfea562d0a20bf0  prototype/build_fixtures_events.py
```

未修改的先前檔案（供對照，證明未動）：

```
83e028e23305be84b317fcaf7b790777f3f86612f41b1f0bd4cf314c74cd84cb  prototype/fixtures/fixtures.json
825c60ad49282cc0c66fc136cac8862c192118a536df272627093982aefe08ed  prototype/artists-v2.json
```

R07-04 本檔的 SHA 不自列（填入即變動）；最終版 SHA 以交付時 `sha256sum` 實測為準。

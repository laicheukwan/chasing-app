# CHASING-RES-007 回報（合併版）

- 任務 ID：CHASING-RES-007
- 研究日期：2026-12-04
- 執行主機：InstaBox（Linux Debian 持久環境）
- PM 批准：D05–D10（見異常 A-1：定案原文在工作目錄內查無定義）
- 基準研究 HEAD：c39e861b9d6b555f653cf67d61e9cf6e1e8b474e（research/data-sources，RES-006 恢復交付）
- 研究基準 commit：868162299feda772205f27cf99b6023d06241bda
- 狀態：RESEARCHED / PENDING REVIEW（未標記 APPROVED）

## 0. 前置關卡

- 遠端 research/data-sources HEAD 經 `git ls-remote` 核對為 `c39e861b9d6b555f653cf67d61e9cf6e1e8b474e`，與任務給定基線一致。
- RES-006 manifest 12 檔 blob SHA 以 Python 逐一比對遠端 tree，**12/12 全數相符**，關卡通過。
- 遠端 main HEAD：fc4733547b6fe9dfecd7a51e6b24b98f390648d7；v0.2-accounts-sync HEAD：0b92fa7aec32257b923da41c26a104a613c53e3e（SEC-08 恢復交付後）。

## 1. 任務摘要

| 項 | 內容 | 結果 |
|---|---|---|
| 1 | Artist Registry 修正：UUID 為永久關聯鍵 | 完成，artists-v3.json（7 筆） |
| 2 | Event Registry 隔離原型 | 完成，events-v1.json（14 筆示例事件） |
| 3 | Event UUID／Context ID／F-14 限額／合併安全契約 | 完成，契約草案 R07-03，待 PM 確認 |
| 4 | 14 個身份夾具實跑＋補充測試 | 完成，14/14 verdict 一致；補充 13/13 |
| 5 | Berriz 官方條款獨立核實 | 完成，Major-1 確認屬實 |
| 6 | IVE／aespa／對照組覆蓋率 | 完成，對照組 TWICE（JYP） |
| 7 | UI V2 共用資料契約 | 完成，UI-DATA-CONTRACT-v2.md |

## 2. Artist Registry 修正（R07-01）

- v2 以 slug 為主鍵；**v3 改為 UUID 為永久關聯鍵**，slug／MBID／QID／alias 降級為映射層。
- 既有七個 UUID 全部保留（由生成腳本程式斷言，非手打）；`members`／`member_of`／`Event.artist_ids` 一律填 uuid；redirects 雙寫 slug＋uuid 並檢查兩者指向同一筆。
- 檔案：[R07-01-artist-registry.md](sandbox://workspace/research/chasing-res-001-004/R07-01-artist-registry.md)、[prototype/artists-v3.json](sandbox://workspace/research/chasing-res-001-004/prototype/artists-v3.json)。
- 驗證：artists-v3.json **257/257 通過**（含七 UUID 與 v2 逐字比對、事實值逐欄比對）。

## 3. Event Registry 隔離原型（R07-02，併入 R07-01／R07-04）

- 獨立永久 UUID、多來源映射、去重、延期、取消、合併及舊 ID 重定向，全部在研究目錄內的隔離原型。
- 檔案：[prototype/events-v1.json](sandbox://workspace/research/chasing-res-001-004/prototype/events-v1.json)（14 筆示例事件，覆蓋 R06-05 §2 全部 11 類案例）。
- 驗證：events-v1.json **333/333 通過**。
- 多藝人同台（IVE＋aespa）未收入原型：aespa 未註冊、無已驗證 uuid，按「未知資料不得猜測」不編造填入，待實查建檔後再補。

## 4. 統一身份契約草案（R07-03）

- 承接方案 B，修正 RES-006 草案：關聯鍵改為 `artist_uuid`／`event_uuid`／`phase_uuid`（UUID v4），slug（`artist_id`／`evt-<slug>`／`phase_id`）降級為永久不變的穩定別名（顯示＋查詢入口，須經對照表解析為 UUID 後才作關聯）。
- Event 身份層：`source_record_id`＋永久 `event_uuid` 兩層身份，`evt-<slug>` 為別名；現行人工／自動 id 全部凍結為 `legacy_event_ids`，禁止用新 UUID 改寫現有收藏關聯；拆分／多場次、延期／取消／改名／場館變更皆保持同一 `event_uuid`。
- F-14 情境鍵三選一，**首選 B**：`f14-ctx:evt:<event_uuid>`／`f14-ctx:standalone:<post_id>`，以命名空間前綴徹底區分速率限制鍵與身份值；C（結構化欄位）為可接受的長期替代方案，須另立 migration＋重跑回歸；A（維持現狀）不推薦。另建議情境鍵後綴由 `event_id` 改為永久 `event_uuid`，須與 Muse 協調（涉 0013 計數鍵格式）。
- 合併安全契約 M-01～M-08：合併保留歷史及舊 ID；禁止合併後限額重設（被合併情境計數不遷移、不合併、不清零）；禁止合併放大額度（合併後每對每日仍為 1 條）；收藏與個人行程不因合併失效；合併須人工批准並留檔；合併可逆但不溯及既往；重定向不得成環、須壓平為 1 跳；已建立對話的情境鍵合併後不重算。
- 檔案：[R07-03-identity-contract.md](sandbox://workspace/research/chasing-res-001-004/R07-03-identity-contract.md)（309 行，待 PM 確認事項 D-07-01～D-07-13）。
- 佐證：SEC-08 恢復交付唯讀審查 §5.4 已實證「Event ID 改名／合併會拆分限額、無別名映射」，M-02／M-03 即為針對該發現的契約回應。

## 5. 測試夾具實跑（R07-04）

- 既有 14 個身份夾具：**14/14 verdict 一致**——預期 PASS 4 案（FX-01/02/04/05）實跑皆 PASS；預期 FAIL 10 案皆為負向測試，實跑皆 FAIL 即通過。**實作缺陷 0 件，未解決項目 0 件，夾具未被竄改。**
- 補充活動夾具 13 案：**13/13 verdict 一致**——預期 PASS 6 案（EX-01/03/05/06/09/10）、預期 FAIL 7 案（皆負向測試通過），覆蓋去重、合併、KST 時間解析（含 Berriz 全日程 15:00Z → KST 日期 +1 天正反兩面）、來源衝突。
- 驗證腳本：[prototype/validate-res007.py](sandbox://workspace/research/chasing-res-001-004/prototype/validate-res007.py)（離線 Layer 1，不呼叫外部 API），退出碼 0；完整日誌見 [prototype/test-log-res007.md](sandbox://workspace/research/chasing-res-001-004/prototype/test-log-res007.md)（重跑驗證與日誌完全一致）。
- 檔案：[R07-04-fixture-report.md](sandbox://workspace/research/chasing-res-001-004/R07-04-fixture-report.md)、[prototype/fixtures/fixtures-events-res007.json](sandbox://workspace/research/chasing-res-001-004/prototype/fixtures/fixtures-events-res007.json)。
- FX-11 語義反轉（重點）：原目的「關聯欄位誤用 uuid」在 v3 下不再成立——該案 FAIL 的真正原因是 members 內的 uuid 未登錄（懸空參照），而非用了 uuid。Verdict FAIL 保留，理由已變；夾具檔凍結未改，後續修訂夾具時應改寫該案。FX-10／FX-08／FX-13／FX-14 實跑除預期規則外另觸發 v3 附加規則，verdict 不變。
- Layer 2／3 未跑：本輪僅 Layer 1 離線靜態檢查；未做新的人工身份核實、未呼叫 MusicBrainz／Wikidata。Layer 1 通過 ≠ 身份已無可驗。

## 6. Berriz 官方條款獨立核實（R07-05）

- 本輪重新直接讀取兩個版本條款全文（現行版 516 行、舊版 505 行）＋ Service Guidelines 全文（140 行）＋ robots.txt。**RES-006 審查 Major-1 經獨立重核確認屬實。**
- 第 8 條第 1 項（僅個人非商業使用）、第 3 項第 1／2／7 款（禁商業目的、禁未經授權複製／散布、禁未經授權存取伺服器）、第 4 條第 4 項（可因不當系統存取終止合約）、第 10 條第 6 項、第 18 條第 6–7 項在現行版中全部仍然存在。
- 五類判定：公開可讀 ✅ 部分可讀；自動存取 ❌ 有直接衝突跡象；資料儲存 ❌ 無授權依據；再發布 ❌ 有直接衝突跡象；商業使用 ❌ 明文禁止。
- 建議維持「限制或停用（二選一）」，不自行改變正式採集狀態。
- 檔案：[R07-05-berriz-terms.md](sandbox://workspace/research/chasing-res-001-004/R07-05-berriz-terms.md)（276 行）。
- 更正 N-1：先前報告稱 `terms_250630.html`「生效日 2026-06-30」有誤，附則原文為 *June 30, 2025*（即 2025-06-30，與檔名一致）；2026-06-30 是 Service Guidelines 的生效日，疑似先前混淆。
- 新增 N-2：商店連結指向的通用版 `terms.html` 已是新規，生效日 **2026-11-24**；關鍵合規條文實質不變，此後引用應以 2026-11-24 版為準。
- 新增 N-3：Service Guidelines 全文已核實——§3 禁未經授權存取伺服器／網路系統「以盜取或查看資料」；§4 僅允許授權範圍內的個人保留／使用，禁向未經授權的第三方提供內容。衝突跡象比先前報告更強。
- Berriz 日曆端點公開抓取返回 HTTP 403：本輪一次 `browser.open` 請求即被拒，依限制未重試、未更換參數、未以其他工具繞過。此 403 僅證明抓取工具視角被拒，**不能證明**端點下線或採集器被封鎖；端點當前即時可用狀態標 UNVERIFIED，先前 2026-12-01 的成功驗證仍為最後一次成功記錄。
- 搜尋確認無 Berriz 官方開發者文件／公開 API（僅第三方下載工具 Berrizdown 使用未文件化端點）。

## 7. 三組藝人資料覆蓋率（R07-06）

- 對照組選定 **TWICE（JYP）**——三團三家不同公司（Starship／SM／JYP）、三個不同粉絲平台（Berriz／Weverse／FANS），且 TWICE 是唯一有專屬官網 Schedule 頁的團體。
- 來源存在性計分（滿分 8）：**IVE 6.0、aespa 5.5、TWICE 5.0**。
- 共通結論：唯一三團通用的公開行程層是官方社群（X／YouTube／Instagram）；粉絲平台三者互不相通，沒有任何一團擁有公開文件化的行程 API；付費私訊（Bubble／Lysn）三團皆有但皆不可採。
- 本輪實查更新：aespa Weverse 公告 notice/36692 全文重核，與 R06-04 逐字相符；TWICE 官網 Schedule 頁重核：頁面存在、免登入可讀，但事件標題／時間仍無法以文字提取；FANS TWICE 公告一則（ONCE 5th 驗證公告）免登入讀取全文成功；Starship IVE 頁重核僅專輯列表、無行程表；aespa.com 重核無行程內容。
- 檔案：[R07-06-coverage.md](sandbox://workspace/research/chasing-res-001-004/R07-06-coverage.md)（257 行）。

## 8. UI V2 共用資料契約（R07-07）

- 關聯全改 UUID；Event 新增 `event_uuid`、`ends_at_utc`、`ticket_status`（枚舉待定案）、售票起止、參與總截止 `participation_deadline_utc`（與活動日期分開保存）、來源證據 `evidence` 陣列；Source 新增可信度 `credibility`（草案枚舉待產品確認）與 `license_note`；Spot 新增 `name_aliases`、`transport_note`、場館時區換算規則；Phase 新增 `phase_uuid` 與 `deadline_precision`；新增 §8 隱私與收錄邊界（禁止私人航班／住宿／住址／非公開行程）。
- `participation_level`／`offline_relevance` 枚舉仍待產品定案，本版未自定。
- 檔案：[UI-DATA-CONTRACT-v2.md](sandbox://workspace/research/chasing-res-001-004/UI-DATA-CONTRACT-v2.md)（240 行，附 §9 修訂對照表 V2-01～V2-24）。

## 9. 驗收對照

| 驗收項 | 結果 |
|---|---|
| 既有 14 個身份夾具全部 PASS | 14/14 verdict 一致（PASS 4＋負向 FAIL 10），實作缺陷 0 件 |
| UUID 關聯一致，改名不破壞身份 | 通過（artists-v3 257/257、events-v1 333/333） |
| 活動合併保留歷史及舊 ID | 契約 M-01～M-08，補充夾具覆蓋 |
| 未知資料不得猜測，所有研究資料可追溯 | 通過（aespa 未建檔、多處 UNVERIFIED） |
| 完整 SHA、Diff、測試日誌、合規矩陣及資料契約 | 見 §10、§11 及各檔案 |

## 10. 檔案清單與 SHA-256

| 檔案 | SHA-256 |
|---|---|
| R07-01-artist-registry.md | f5440cf9a1056f72444eb7d136613088afa18b9841f77c1c722743ea952798ae |
| R07-03-identity-contract.md | （見提交後 blob SHA 清單） |
| R07-04-fixture-report.md | 9f4976061330b7833eee4a20214ea1c1a9eb6b3729171a865ff56c93a822a497 |
| R07-05-berriz-terms.md | （見提交後 blob SHA 清單） |
| R07-06-coverage.md | （見提交後 blob SHA 清單） |
| UI-DATA-CONTRACT-v2.md | （見提交後 blob SHA 清單） |
| prototype/artists-v3.json | 4d928247260d98df583cef43af4a56f5d3eee4bc5d5a7711fb67e05ec4fe8961 |
| prototype/events-v1.json | 0e29b780cf56c0e7b43499b888ae45588e639e6d315bf42ecdef1c4342f7ad89 |
| prototype/validate-res007.py | 3e6278754973f6cf80967cb70de656b7bf41ce1d17d0841cdcb5fb66f637f8c3 |
| prototype/test-log-res007.md | 5abe2a796d0ffaf3697ebd731530cc739710489c81d4975ff3e7ea2a691dab2b |
| prototype/fixtures/fixtures-events-res007.json | 359fa05898cf3cc19b6ab19087051e711ac52a2f4376a5461c29adc80443b041 |
| CHASING-RES-007-回報.md | （見提交後 blob SHA 清單） |

## 11. 提交

- 集中提交至 research/data-sources 分支（push-files 路線；直接 git push 在本環境無憑證）。推送授權卡片已批准，未超時、未重試。
- 遠端提交：**2bbee0690c96a5126c033c48446bd1e0f02d267d**（父提交鏈：2bbee06 ← 8b6c00a ← c39e861b）。
- 15 檔 blob SHA 已與遠端逐一核對，全數相符（清單見研究目錄 res007-blob-sha.txt）：
  - R07-01-artist-registry.md：a3ec367682e53755b8020745cd4ab79feecfae2f
  - R07-03-identity-contract.md：e551ed1bd0806ff4a6f14beef672cb4803f72b28
  - R07-04-fixture-report.md：aa08a73245697342af4c5a9eaefb4901f9bb78d0
  - R07-05-berriz-terms.md：e1d89082fd96607f3fbb7058b69c961b60700bbf
  - R07-06-coverage.md：2eb13aaa3d8e319485c26993f2db6b7b0874412c
  - UI-DATA-CONTRACT-v2.md：ea7d2b20c2afa9d973ac82a54e00aae6666c36a8
  - CHASING-RES-007-回報.md：5eeb60dd84eb7460d93bb11c8ff7f1ba697e652f
  - prototype/artists-v3.json：29b97c474dd5145a9b593be837689b5c04472cf8
  - prototype/events-v1.json：a85608ba44609735e2518bfbc79986a5703ec668
  - prototype/validate-res007.py：f7c8ea0f039d5b31428fc541be5a300cdbc33300
  - prototype/test-log-res007.md：13232e31ca87fbd46aa875e6b6aa3abc899ac596
  - prototype/fixtures/fixtures-events-res007.json：881bb35d9c2f1ecc4d57445ec3fd825ddb6a77a8
  - prototype/build_artists_v3.py：cf0ebde492238c2e1929ef14093552f0f7210a67
  - prototype/build_events_v1.py：447e2f9d896f5066b2f6eb28e40b7e9f10a3ec3e
  - prototype/build_fixtures_events.py：51ca1cdc348ff8c867a120ac6128fa5301286db6
- Diff（c39e861b → 2bbee06）：16 檔、5,620 行插入、0 刪除，全部在 docs/research/2026-12-03/ 及 DECISIONS.md。其中 1 檔（DECISIONS.md，16 行）為推送期間由另一路同步的 HQ-PM-D05–D10 決策文件（commit 8b6c00a，見 §12 A-1 補記）；其餘 15 檔為本輪成果。
- main（fc47335）與 v0.2-accounts-sync 未被本輪修改；v0.2-accounts-sync 遠端 HEAD 在本輪期間由 0b92fa7a 前進至 0a3b82c9（HQ-PM-D05–D10 同步），與本任務無關。

## 12. 異常

- **A-1（最重要）：D05–D10 定案原文查無——已於推送期間由另一路補齊。** 本輪執行時，PM 批准的 D05–D10 在分支 DECISIONS.md、R02 報告、RES-006 文件、記憶中皆查無定義（遠端 DECISIONS.md 全文 grep D05–D10 為 0 命中）；SEC-09 已於 2026-12-04 04:14 因前置關卡未通過整輪暫停。本輪任務 1 的 UUID 規則以任務書為依據，非已驗證 PM 決策。**補記（2026-12-04 04:22–04:23）：** 推送期間，PM 已將 HQ-PM-D05 至 D10 同步至遠端 DECISIONS.md（commit 8b6c00a，現為本輪提交的父提交之一；v0.2-accounts-sync 新 HEAD 0a3b82c9）。HQ-PM-D05：Artist UUID 為永久關聯鍵，保留既有七個 UUID；slug、外部 ID、別名為映射。HQ-PM-D06：獨立永久 Event UUID，保留來源映射及歷史身份；具體 Event/Context 契約須經 PM 聯合審批後實作。HQ-PM-D07：先核實 Berriz 條款，再決定是否停用；不得自行修改正式採集。HQ-PM-D08：Muse SEC-09 允許隔離環境修復及測試，限已批准任務。HQ-PM-D09：InstaBox RES-007 允許研究分支原型及測試。HQ-PM-D10：IVE、aespa 及一組對照藝人；對照組由 InstaBox 提案並說明理由。**上述定義與本輪任務書前提逐字相符，故本輪 UUID 規則的前提已獲追認；但正式切換仍須 PM 明確批准後另立任務。** 另注意：HQ-PM-D05–D10 與歷史 D005–D010 為不同編號，不覆蓋既有政策；F-14 結構化欄位或前綴選擇（HQ-PM-D11）**尚未批准**，涉及 F-14 統一身份契約的任務（D-07-09）暫緩，SEC-09 已恢復執行。
- **A-2：F-14-PAIR 實作仍為 UNVERIFIED。** 本地 clone 副本僅有 migration 0001–0012，無 0013，全文檢索無 `f14`／`context_key`／`evt:` 字串；R07-03 §7 對 0013 不作任何事實主張，覆核待取得含 0013 的 clone 後進行（D-07-10）。核心分支 HEAD 0b92fa7a 未能在本地 archive 副本獨立核對（副本為 12-03 歸檔點），以任務書＋記憶為準，標 UNVERIFIED。
- **A-3：FX-11 語義反轉。** 見 §5。夾具檔凍結未改，後續修訂夾具時應改寫該案；`expected_failed_rules` 為 v2 編號，升級夾具版本時須同步為 v3 編號（verdict 不變）。
- **A-4：Berriz 條款生效日更正與新規。** 見 §6（N-1、N-2、N-3）。
- **A-5：Berriz 日曆端點一次抓取返回 HTTP 403。** 見 §6；端點當前即時可用狀態 UNVERIFIED。
- **A-6：本地 archive 副本 HEAD 為 d6b4188（12-03 歸檔點），未含核心分支最新 commit；** 本輪研究結論不受影響，但 F-14 覆核與 D05–D10 定案核查須以遠端為準。

## 13. 待決策事項

- D-07-01～D-07-13（身份契約：D05／D06 定案前提、夾具修訂、slug 查詢鍵、Registry 規則、star_id 過渡、(G)I-DLE slug、spot_id、F-14 三選一核心定案、0013 覆核、合併安全契約與草案整體批准、C1–C6 對照）
- D-07-14～D-07-18（UI V2：credibility 枚舉、ticket_status 枚舉、參與程度枚舉、階段多語言、artists 入庫與否）
- D-B-01～D-B-04（Berriz：限制或停用三選一、既有 Berriz 事件處置、更正登記、日曆端點可用狀態確認）
- U-V-01～U-V-10（覆蓋率待確認，其中 U-V-02 TWICE Schedule 頁 live browser 實測、U-V-03 FANS 其餘公告是否免登入可讀為後續關鍵）
- D-ARCH（多藝人架構決策）、D-ID（身份契約草案批准）、MVP P0 是否立項、Ticketmaster key 是否申請（本輪不批准）

## 14. 後續整合建議

1. PM 先補齊 D05–D10 定義並確認身份契約草案（D-07-01、D-07-09、D-07-11／12），再啟動正式切換任務。
2. Berriz 採行建議三選一（D-B-01）及既有事件處置（D-B-02）須先定案；日曆端點可用狀態由正式採集環境另行確認（D-B-04）。
3. F-14 覆核待取得含 migration 0013 的 clone 後進行（D-07-10）；情境鍵後綴改 event_uuid 須與 Muse 協調。
4. 夾具升級時改寫 FX-11、同步 v3 規則編號，重新登記並重新批准執行。
5. 正式 schema 變更須另立任務與 migration；本輪未修改正式採集器、Actions、前端、正式資料庫、main、核心開發分支、migration 或 Supabase；未啟用新來源、未申請付費服務；未合併分支。完成後停止，等待下一步批准。

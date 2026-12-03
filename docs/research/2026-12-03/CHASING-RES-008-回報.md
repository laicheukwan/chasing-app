# CHASING-RES-008-回報

- 任務 ID：CHASING-RES-008
- 研究日期：2026-12-04
- 研究分支：research/data-sources
- 工程基線：25ae56c070fbee97f96b68bcc97028e97b0fe6db（RES-007 補充提交）
- 研究基準：868162299feda772205f27cf99b6023d06241bda
- 狀態：RESEARCHED / PENDING REVIEW
- 執行主機：InstaBox（Linux Debian 持久環境）

## 0. 前置關卡：通過

| 核對項 | 結果 |
|---|---|
| 遠端 HEAD | e8edd4203a7565a552e758d0e1191840b1db66d9，與任務書一致 |
| 25ae56c→e8edd420 新增提交 | 僅 1 個提交 `e8edd42 docs: record approved HQ PM decisions D12-D18 for RES-008`，僅修改 DECISIONS.md（+13 行），無其他改動 |
| D12–D18 定案原文 | 已親自讀取遠端 DECISIONS.md（見 §0.1），非憑記憶或推測 |
| RES-007 manifest（15 檔 blob SHA） | 15/15 核對通過（見 §0.2） |
| RES-007 報告及測試證據 | 報告檔現行版 blob SHA 805d926a…034f4，與遠端一致；測試腳本重跑全數通過（見 §7） |

### 0.1 HQ-PM-D12 至 D18（2026-12-04，APPROVED，遠端 DECISIONS.md 原文）

- D12：Berriz 維持現狀，繼續合規研究；正式採集變更須另行明確批准，不得擴大採集或繞過存取限制。
- D13：正式確認 TWICE 為第三組對照藝人，範圍 IVE、aespa、TWICE。
- D14：開放 Layer 2／3 合規身份驗證，僅允許合法授權的來源及存取方式；未知 ID 不得猜測。
- D15：研究 Event＋Session UUID 分層，僅隔離原型，正式契約待審批。
- D16：建立新版測試夾具，保留舊版及規則映射。
- D17：完善 UI V2 資料契約草案，暫不正式接入。
- D18：允許 RES-008 研究分支原型及測試。

D11 繼續凍結，F-14 正式身份契約不得實作。

### 0.2 RES-007 manifest 核對說明

res007-blob-sha.txt 記載的 15 檔中，14 檔與遠端 blob SHA 直接一致；唯一差異為 `CHASING-RES-007-回報.md`：清單記的是補充提交前的舊版（5eeb60dd…），補充提交 25ae56c 修訂了該檔（21 行插入、3 行刪除），現行遠端 blob SHA 為 805d926a…034f4，本地研究目錄原件 hash-object 亦為 805d926a…034f4，三方一致。Diff（c39e861b→25ae56c）為 DECISIONS.md＋回報檔共 16 檔（RES-007 本輪 15 檔＋DECISIONS.md 同步），無其他路徑改動。

## 1. 任務 1——FX-11 新版夾具及規則映射（D16）

- 新版夾具 `prototype/fixtures/fixtures-v2.json`（16 案）：FX-01～FX-14 dataset 與舊版逐字相同，僅文字與預期規則改為 v3；FX-11 改寫為「members 內 uuid 必須已登錄，否則 FAIL（懸空參照）」；新增 FX-15（填 slug 即 FAIL）與 FX-16（填已登錄 uuid 且雙向一致即 PASS，正向對照）。
- 規則映射 `R08-01-fx11-規則映射.md`：FX-11 專節＋規則層對照＋16 案逐案對照（舊版規則→新版規則→verdict 是否改變→依據）。
- 舊版夾具凍結：`fixtures.json` SHA-256 83e028e2…cd84cb，與 R07-04 §7.1 實測值一致，未修改；`events-v1.json`、`validate-res007.py` 皆未動。
- 驗證（`validate-res008-fx11.py`，退出碼 0）：新版 verdict＋規則字面比對 16/16；舊版回歸 14/14；dataset 同一性 14/14。
- **FX-11 新舊對照**：verdict FAIL 不變；預期規則由 2 條減為 1 條（刪去已語義反轉的 `R-assoc-uses-artist-id`，該值為合法 UUID v4 故不觸發 `R-assoc-uses-uuid`）；唯一真正原因是懸空參照 `R-assoc-target-exists`。16 案 verdict 全部不變（PASS 5／FAIL 11）。RES-007 報告 A-3 已補正關閉。

## 2. 任務 2——IVE、aespa、TWICE Layer 2／3 合規身份驗證（D13、D14）

### 2.1 驗證結果（2026-12-04 實查）

| 團體 | Layer 1（逐筆） | Layer 2（Spotify／Apple／YouTube／Melon，逐欄） | Layer 3（主平台） |
|---|---|---|---|
| IVE | VERIFIED 7／0／0 | VERIFIED 16／UNVERIFIED 12／NOT RUN 0（共 28 欄） | VERIFIED 1／0／0（Berriz） |
| aespa | VERIFIED 5／0／0 | VERIFIED 10／UNVERIFIED 10／NOT RUN 0（共 20 欄） | VERIFIED 1／0／0（Weverse，當日直接讀取） |
| TWICE | VERIFIED 10／0／0 | VERIFIED 19／UNVERIFIED 21／NOT RUN 0（共 40 欄） | VERIFIED 1／0／0（FANS，當日直接讀取一則公告） |
| 合計 | **VERIFIED 22／0／0** | **VERIFIED 45／UNVERIFIED 43／NOT RUN 0（共 88 欄）** | **VERIFIED 3／0／0** |

- Layer 1 以 MusicBrainz ws/2＋Wikidata wbgetentities 交叉核對（P434／P527／P569），15 筆新紀錄全數一致。
- Layer 2 以 MB url-rels 為主來源，團體 Spotify ID 另交叉核對（aespa 由 Spotify 官方 Newsroom 確認，TWICE 由 MB＋雙追蹤器確認）。
- 歧義已消解：TWICE 主頻道為 `UCzgxx_DM2Dcb9Y1spb9mUJA`（@TWICE），日本頻道列次要；Apple 重複條目 `1718467619` 未填入。
- 未驗證者一律留 null，無猜測填入的 ID，無身份衝突。

### 2.2 Artist UUID Registry v4

- `prototype/artists-v4.json`：22 筆（IVE 7／aespa 5／TWICE 10）；既有七個 IVE UUID 全部保留，v3 已驗證事實值逐字相同；新增 15 筆 UUID 首次分配（對照檔 `prototype/res008-new-uuids.json`，重跑建構沿用，保證可重現）。
- 驗證（`validate-res008-artists.py`）：**238／238 通過，0 失敗**（v3 繼承 50 項、格式 9 項、證據交叉核對 88 項、關聯一致性 25 項、分層驗證一致性 66 項）。
- 附帶發現：IVE 團體 Instagram（`IVEstarship`）本輪由 null 改為已驗證。
- 證據萃取檔 `prototype/res008-evidence.json`（程式自原始 API 回應萃取，非手打），建構腳本 `prototype/build_artists_v4.py`、證據萃取腳本 `prototype/gen_res008_evidence.py`。

### 2.3 待確認事項（R08-02）

U-08-01～U-08-11（含 TWICE Apple 重複條目、WINTER 第二 IG、Jeongyeon 個人 Weverse 傳聞、成員 Layer 2 第二來源抽查、MISAMO 小分隊未建檔）。

## 3. 任務 3——Berriz 維持現狀，繼續核實（D12）

### 3.1 條款版本／日期：無更新

現行版仍 2026-11-24 生效（516 行）、舊版 2025-06-30（505 行）、Service Guidelines 2026-06-30（140 行）、robots.txt 25 行。讀取依據為 2026-12-03 20:14 UTC 的官方頁面抓取快照；快照之後的即時變更不在核查範圍內。

### 3.2 RES-007 引用核對

第 4 條第 4 項、第 8 條第 1 項／第 3 項第 1／2／7 款、第 10 條第 6 項、第 12 條第 3 項、第 13 條、第 18 條第 6–7 項、Guidelines §3／§4／§6 皆逐字相符，行號一致。

兩項引用更正（皆不影響五類判定）：

- N-5：第 11 條實際刪除的是舊版第 2 項「敗壞公共秩序與善良風俗」，「與公司服務無關」一項仍存在（舊第 6 項→新第 5 項），RES-007 §3.10 說法有誤。
- N-6：新版第 10 條第 2 項新增公司使用會員貼文的兩款許可（宣傳、統計），RES-007 未列出。

### 3.3 五類判定：不變

公開可讀 ✅ 部分可讀；自動存取 ❌ 直接衝突跡象；資料儲存 ❌ 無授權依據；再發布 ❌ 直接衝突跡象；商業使用 ❌ 明文禁止。

### 3.4 授權與替代來源

- 仍無官方開發者 API 文件或授權計畫；唯一已驗證的聯繫管道為通用客服 `support@berriz.in`、客服中心 `https://berriz.in/en/support`、韓國電話 1522-7035，其是否受理數據授權申請 UNVERIFIED；未聯繫、未申請。
- 無單一來源能完整取代 Berriz；X 覆蓋高但非結構化且條款未核對，Ticketmaster（唯一官方 API）只覆蓋海外場，Starship 官網無行程表。

### 3.5 日曆端點 HTTP 403

本輪單次公開請求再次返回 HTTP 403（連續第二次），依限制未重試、未繞過；端點即時可用狀態仍 UNVERIFIED，不得推定失效或被封鎖。

### 3.6 新增發現

已發布 `data/events.json`（148 筆）僅 1 筆保留 `auto-berriz-*` id——經 `tokenClash` 合併的 Berriz 內容失去來源標記，實際 Berriz 佔比無法從 id 計數得知，影響停用決議的執行（須先以 Actions 日誌逐筆還原）。

### 3.7 建議

維持 RES-007「限制或停用（二選一，待批准）」；依 D12 本輪未改變正式採集狀態。詳見 `R08-03-berriz-合規覆核.md`（293 行）。

## 4. 任務 4——Event＋Session UUID 分層研究原型（D15）

- 原型 `prototype/events-v2.json`（16 筆 Event、20 個 Session），建構腳本 `prototype/build_events_v2.py`（冪等，先驗 v1 SHA；遷移規則 M1–M10 詳見腳本 docstring 與 W1 回報 §2.1）。
- 驗證（`validate-res008-events.py`，退出碼 0）：**385／385 項檢查通過，0 失敗**。執行中修正兩處驗證腳本規則界定（全日程 Session 豁免 `time` 要求；來源層 `split_from` 分型檢查），非原型資料錯誤。
- 覆蓋清單：多場次（E02 午場＋晚場 2 Session）、延期（E05 Session postponed，舊日期留 `previous_dates`）、取消（Event 層 E06／Session 層 E15 下午場）、拆分（E14 一 Session 拆為二，原 Session 保留）、合併（E09 被合併筆 redirects 指回 E01；E02 併入 v1 晚場筆，舊 uuid 留 `previous_ids`）、去重（E16 同一來源重複 intake 合併為一，history `deduped`）、改名（E01 舊名入 `previous_titles`，uuid 不變）、收藏相容（`favorites_compat` 5 筆：preserved 1、via_redirect 2、via_previous_ids 1、UNKNOWN 1——`ive-gda-0110` 因 2026 年筆不在原型檔內而標 UNKNOWN，不得猜測）。
- v1 14 個 uuid 全數可追溯，13 筆直接繼承者與 v1 逐字相同。
- 驗證皆為 Layer 1 離線靜態檢查，未呼叫外部 API；Layer 1 通過 ≠ Layer 2／3 通過。

## 5. 任務 5——migration 0013 唯讀核查（D11 凍結，不實作正式契約）

- **0013 blob SHA：`2c4398f992033d60b6cf5f04d3bb9629be0e95f1`**（255 行，`v0.2-accounts-sync` HEAD `0a3b82c9`，唯讀 `git fetch`＋`git show` 取得，未 checkout、未改任何檔案；0001–0013 全部 blob SHA 已列入 R08-05 §0.1）。
- **F-14 相容性結論**：0013 實作的是 R07-03 三選一中的**選項 A（維持現狀：`evt:<event_id>`／`standalone:<post_id>`）**，而 R07-03 首選 B（`f14-ctx:` 前綴＋`event_uuid` 後綴）、不推薦 A。行為層面（伺服器端派生、快照一次、合併不遷移計數）與草案一致；命名空間分離與後綴永久身份兩點不相容，須 PM 定案 D-07-09 後另立任務。C-F14-6（拒絕須記稽核）未實作；M-08 實質符合，M-02／M-03 無對應防護。
- **防繞過證據（已驗證的強控制）**：伺服器端派生、自帶鍵拒絕 `[F14_CTX_TAMPER]`、生成列正規化無向對、建議鎖與計數鍵一致、部分唯一索引縱深防禦、每人每日 15 條總上限保留。逐條核對表見 R08-05 §3（§3.1–§3.8，附行號）。
- **防繞過缺口清單（G-1～G-8）**：
  - G-1 standalone 重發新帖取全新額度（仍存在，已批准的已知殘留風險 D-3）
  - G-2 Event 改名／合併拆分限額、無別名映射（仍存在，D-4 無註冊表）
  - G-3 後綴沿用不穩定現行 `event_id`
  - **G-4（本輪新發現）**：0013「declined 不算未結束、次日可重申請」的規則會被 0003 既有唯一索引 `uq_conversations_open`（`status <> 'closed'`）擋下——declined 對話須先手動關閉才能重申請，且 23505 會被誤對映為 `[F14_CTX_OPEN]`
  - G-5 管理員改寫 `event_id` 可使同對同日取得第 2 條
  - G-6 service_role 經 UPDATE 改寫 `context_key` 無程式碼層稽核
  - G-7 `event_id` 無值域校驗
  - G-8 F-14 拒絕無稽核寫入
- **仍 UNVERIFIED**：service_role 豁免經 PostgREST 是否生效（SEC-08 §5.3，REMOTE TEST REQUIRED；檔案內 `session_user` 用法與 0003 模式一致，但檔案文字無法證明 API 路徑行為；fail-closed 方向）、「每日＝UTC 日」（migration 未鎖定時區）、333/333 回歸覆蓋範圍（本輪未讀測試證據）。
- **F-09**：`revoke insert on public.reviews from authenticated` 已驗證；0004 RLS 政策保留、SELECT 不動、service_role 不受影響；0007 重跑 `grant on all tables` 的恢復風險與 G-17 探針防範已載明於檔內（探針執行狀態本輪 UNVERIFIED）。
- 0013 尚未套用正式遠端，報告只核對檔案文字，不證明遠端執行行為。詳見 `R08-05-migration-0013-核查.md`（323 行）。

## 6. 任務 6——UI V2 資料契約 v3 及三組藝人線下活動覆蓋矩陣（D17，不正式接入）

### 6.1 UI-DATA-CONTRACT-v3.md

以 v2 為基礎，新增 §2A **Session 實體**（`session_uuid`／`session_id`／場次時間精度／場次場館／場次狀態／場次售票／場次截止，D15 僅隔離原型）、Event 層多場活動首場／末場／總覽規則、Phase 新增 `session_id`（值為 `session_uuid`）、Artist 新增 `layer_verification` 與 `layer3` 欄位；§9 新增**五組枚舉定案建議（全部標待批准）**：`credibility` 沿用 v2 四值、`ticket_status` 沿用 v2 五值、`participation_level` 建議六值（`full`／`partial`／`appearance`／`mc`／`online`／`unknown`）、`offline_relevance` 建議四值、`session_status` 建議六值；修訂對照 V3-01～V3-12，待確認事項新增 D-08-01～D-08-06（沿用 v2 的 D-07 系列全部保留）。僅草案，不正式接入。

### 6.2 線下活動覆蓋矩陣（R08-06）

3 組 × 6 類，VERIFIED 格數：IVE 5／6、aespa 3／6、TWICE 3／6；**公開錄製三團皆 UNVERIFIED**，18 格皆無「無此類活動」、無 NOT RUN。演唱會為唯一三團皆 VERIFIED 的類型；簽售只有 IVE 已覆蓋（33 場）。

另更正一項計數：`data/events.json` 實計 **148 筆**（147 已官宣＋1 待核實），任務書所稱 147 條為已官宣數。

待確認事項：U-08-12～U-08-20（aespa／TWICE 簽售、TWICE 見面會／展覽、三團公開錄製皆未專項核實）。

## 7. 任務 7——完整原型回歸測試（協調員執行）

全部離線靜態檢查（Layer 1），不呼叫任何外部 API。原始測試日誌：`prototype/test-log-res008-regression.md`。

| 套件 | 檢查數 | 通過 | 失敗 | 退出碼 |
|---|---|---|---|---|
| validate-res007.py（artists-v3 257＋events-v1 333＋身份夾具 14＋活動夾具 13） | 617 | 617 | 0 | 0 |
| validate-res008-fx11.py（新版 16＋舊版回歸 14） | 30 | 30 | 0 | 0 |
| validate-res008-events.py（events-v2） | 385 | 385 | 0 | 0 |
| validate-res008-artists.py（artists-v4） | 238 | 238 | 0 | 0 |
| validate_artists.py（RES-005 原型） | 116 | 116 | 0 | 0 |
| 建構可重現性（重跑 3 支建構腳本，blob SHA 位元組一致） | 3 | 3 | 0 | 0 |
| **合計** | **1389** | **1389** | **0** | — |

總判定：全部通過。實作缺陷 0 件。

## 8. 推送（本輪提交）

- 分支：research/data-sources；推送前遠端 HEAD e8edd4203a7565a552e758d0e1191840b1db66d9（已核對，見 §0）。
- 推送後遠端 HEAD：**9c22b02a5527e1e11fb0612184bc63e65b67694d**（父節點即 e8edd420，訊息 `research: CHASING-RES-008 Layer 2/3 identity, Event+Session prototype, Berriz re-verification, migration 0013 review (2026-12-04)`，提交時間 2026-12-04 05:01:20 +0800；授權卡片已批准，未超時、未重試）。
- Diff（e8edd420→9c22b02a）：**24 files changed, 9807 insertions(+)，0 deletions**——全部為新增，全部在 `docs/research/2026-12-03/`。
- 24 檔 blob SHA 逐檔核對：研究目錄原件＝clone 樹＝遠端，24/24 一致（清單見研究目錄 `res008-blob-sha.txt`）。
- main（fc4733547b6fe9dfecd7a51e6b24b98f390648d7）與 v0.2-accounts-sync（0a3b82c9b2b627fbbe36be01b49d4309f68d1066）未被本輪修改。
- 補充提交：本檔 §8 於推送後填入實際 SHA 及 Diff，另以補充提交推送（僅修訂本檔），遠端 blob SHA 見補充核對。

## 9. 異常

- **A-1（已解釋，無影響）**：W2 回報 clone HEAD 在 e8edd42 與 d6b4188 之間變動——實為本地 clone HEAD 本來就是 d6b4188（RES-001-004 本地歸檔提交），遠端為 e8edd420；本輪未執行任何 git 操作改變 clone 狀態，交付物不依賴 clone 即時 HEAD；推送前已重新鎖定遠端 HEAD，仍為 e8edd420，無變動。
- **A-2**：Spotify 直開失敗：`browser.open` 直開 `open.spotify.com/artist/<id>` 兩次皆無可提取內容（依指示未重試）；團體 Spotify ID 已改以官方／第三方來源確認，僅記錄為方法限制。
- **A-3**：MusicBrainz 503 約 8 次，皆退避重試成功，未繞過限流；Melon 頁面未直接抓取（JS／地區限制），Melon ID 以 MB url-rels 為單一來源。
- **A-4**：W1 驗證腳本兩處規則界定修正（全日程 Session 豁免 `time` 要求；來源層 `split_from` 分型檢查），為驗證腳本修正，非原型資料錯誤。
- 停止條件未觸發：基線相符、未遇授權缺失導致的中斷、未繞過任何存取限制、無身份衝突、無資料污染。

## 10. 待決策事項總表

- **D-08-03-01～05（Berriz）**：N-5／N-6 更正登記、是否批准向 `support@berriz.in` 發送授權請求、替代來源條款核對順序、是否僅讀 Actions 日誌確認 Berriz 可用狀態及加來源告警、停用執行前的 Berriz 內容溯源還原；沿用 D-B-01～D-B-04。
- **D-08-05-01～08（migration 0013）**：G-4 的 declined 關閉流程確認、D-07-09 三選一、D-07-11 M-01～M-08 批准、service_role 豁免遠端實測、UTC 日遠端確認、F-14 拒絕稽核與 `context_key` 改寫稽核是否補入後續 migration、D-07-10 關閉確認（R07-03 §7.1 的 UNVERIFIED 可改為「檔案文字已驗證，遠端行為見 U-05-01／U-05-02」）。
- **D-08-01～D-08-06（UI V2 v3）**：五組枚舉定案及 Session 分層定案。
- **U-08-01～U-08-20（覆蓋率／驗證待確認）**：U-08-01～11（Layer 2／3 細項）、U-08-12～20（線下活動覆蓋細項）。
- **沿用**：D-07-01～D-07-18（身份契約／UI V2）、D-ARCH（多藝人架構決策）、D-ID（身份契約草案批准）、MVP P0 是否立項、Ticketmaster key 是否申請（本輪不批准）。

## 11. 研究檔案清單（本輪新增 24 檔，全部在 docs/research/2026-12-03/）

| # | 檔案 | 任務 |
|---|---|---|
| 1 | CHASING-RES-008-回報.md | 總回報 |
| 2 | CHASING-RES-008-W1-回報.md | 任務 1＋4 總回報 |
| 3 | R08-01-fx11-規則映射.md | 任務 1 |
| 4 | R08-02-layer23-身份驗證.md | 任務 2 |
| 5 | R08-03-berriz-合規覆核.md | 任務 3 |
| 6 | R08-05-migration-0013-核查.md | 任務 5 |
| 7 | R08-06-線下活動覆蓋矩陣.md | 任務 6 |
| 8 | UI-DATA-CONTRACT-v3.md | 任務 6 |
| 9 | prototype/artists-v4.json | 任務 2 |
| 10 | prototype/build_artists_v4.py | 任務 2 |
| 11 | prototype/validate-res008-artists.py | 任務 2 |
| 12 | prototype/test-log-res008-artists.md | 任務 2 |
| 13 | prototype/res008-evidence.json | 任務 2 |
| 14 | prototype/res008-new-uuids.json | 任務 2 |
| 15 | prototype/gen_res008_evidence.py | 任務 2 |
| 16 | prototype/events-v2.json | 任務 4 |
| 17 | prototype/build_events_v2.py | 任務 4 |
| 18 | prototype/validate-res008-events.py | 任務 4 |
| 19 | prototype/test-log-res008-events.md | 任務 4 |
| 20 | prototype/fixtures/fixtures-v2.json | 任務 1 |
| 21 | prototype/build_fixtures_v2.py | 任務 1 |
| 22 | prototype/validate-res008-fx11.py | 任務 1 |
| 23 | prototype/test-log-res008-fx11.md | 任務 1 |
| 24 | prototype/test-log-res008-regression.md | 任務 7 |

## 12. 限制遵守聲明

僅研究分支及隔離原型；未修改正式採集器、Actions、前端、正式資料庫、main、核心開發分支、migration 或 Supabase；未啟用新來源、未申請付費服務；未合併分支；未改變 Berriz 正式採集狀態；未繞過任何存取限制。完成後已停止，等待下一步批准。

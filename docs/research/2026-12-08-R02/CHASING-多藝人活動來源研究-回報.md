# CHASING｜多藝人活動來源研究回報

> **R02 修訂（2026-12-08，任務 CHASING-SRC-MULTI-ARTIST-R02）**：本文件為 R01 固定提交 `e84bb08944dadbcf7b5089245be4ae6f373dd4f0`（父提交 `f060a57`）的修訂版，僅改動 R02-01～R02-04 四項指定內容（逐項對照見同目錄 `R02-CHANGES.md`）；其餘章節與 R01 原文逐字相同。R01 原文永久保留於 `docs/research/2026-12-08/`，本文件位於 `docs/research/2026-12-08-R02/`。狀態仍為 RESEARCHED / PENDING REVIEW（未批准，僅供 PM 與 Codex 後續決策）。

- 任務 ID：CHASING-SRC-MULTI-ARTIST
- 研究日期：2026-12-08
- 研究分支：research/data-sources
- 基準 commit：**f060a5729a21463e0cccd4eef8bce9eed018d639**（研究開始時遠端 HEAD）
- 研究目錄：`~/workspace/research/chasing-res-001-004/`
- 狀態：RESEARCHED / PENDING REVIEW（未批准，僅供 PM 與 Codex 後續決策）

## 0. 前置與基線說明

### 0.1 基線異動記錄

任務書給定基線為 D01–D83／HEAD d36d0d1，但研究開始時（2026-12-08）遠端 research/data-sources 已推進至 **f060a57**：其間新增兩個提交——`98d0391`（同步 HQ-PM-D84–D112）與 `f060a57`（交付 Codex DATA-03 候選，26 檔、1,930 行插入）。本輪以實際遠端 HEAD f060a57 為基準，並已親自讀取 DECISIONS.md D84–D112 原文。

D84–D112 要點（與本任務相關）：D77–D83 資料工程移交 Codex 維持；DATA-01／02／03 為 Codex 隔離工作（DATA-03 七來源 adapter、單一 Git publisher、135/135 隔離驗收 PASS，正式接入仍 NO-GO）；D26 不擴大 Berriz 存取維持；D11 正式契約凍結；禁止修改或合併 main、force push、正式部署、遠端 migration、付費、真實來源請求／正式採集變更、觸發 Actions、寄信及擴大範圍。

### 0.2 已讀既有成果（避免重複研究）

本輪三路工作者先讀既有成果，只補新缺口：

- RES-001～004（Concert Radar／MusicBrainz／Wikidata／KpopAPI）、補充證據 E1／E2／E3、整合建議、身份方案比較
- RES-005（藝人身份原型）、RES-006（R06-01～07：身份補正、採集架構審計、Source Registry、三團可行性、Event Registry、擴展成本）、RES-007（R07-01～06）、RES-008（R08-01～06）
- Berriz R01（合規專項）、Berriz R02（A1～A4、B1～B2）、D20 聯合安全核查
- 原型：artists.json／artists-v3／artists-v4、source-registry.json、UI-DATA-CONTRACT-v3、fixtures-v2

**限制聲明**：Codex DATA-02／DATA-03 研究（分支內 `docs/research/2026-12-05/`）未能自本機 clone 副本讀取——本機 clone 內 `docs/research/` 僅有 `2026-12-03/`，無 `2026-12-05/` 目錄（B、C 兩路以 `find` 核查確認；A 路改經公開網頁直接讀取基準 commit 版本）。本輪未重做 DATA-02／03 的內容；若 PM 需要對照，應以分支上 `docs/research/2026-12-05/` 為準。

### 0.3 研究方法

三路並行，各自獨立核查後由本報告綜合：

- A 路：IVE／aespa／TWICE 官方來源（SRC-A-官方來源.md，611 行）
- B 路：聚合／身份來源覆蓋（SRC-B-聚合身份來源.md，347 行）
- C 路：採集工具評估（SRC-C-採集工具評估.md，452 行）

全部為研究及公開資料核查。未繞過登入、反爬或存取控制；未啟動真實自動採集；未安裝生產依賴；未修改產品程式碼；未申請 API key；未聯繫任何平台；未推送正式分支。無法核實者一律標 UNVERIFIED，不得推測填補。

## 1. 總結論

1. **官方來源是唯一能覆蓋全部四類線下活動的來源層。** 演唱會、簽售會、粉絲見面會、快閃店四類中，簽售／見面會／快閃店在六個聚合／身份來源中無任何一個可覆蓋，只能依賴官方公告（Berriz／Weverse／FANS／官網／零售商公告）。
2. **身份與活動必須分開處理。** 身份資料走 MusicBrainz（MBID）＋Wikidata（QID）雙基底（P0，不變）；活動事實走官方來源為主幹，Ticketmaster 只能補覆蓋地區內的售票演唱會（P1，有條件）。
3. **本輪最大進展在 TWICE 與 aespa 的官方來源層。** 線下活動來源存在性：IVE 5/6 不變；aespa 3→**4/6**（簽售會由 UNVERIFIED 改為 VERIFIED）；TWICE 3→**4.5/6**（簽售會＋快閃店升級，見面會部分 VERIFIED）。公開錄製三團仍皆 UNVERIFIED。
4. **合規是接入順序的決定因素，不是覆蓋率。** 三大粉絲平台（Berriz／Weverse／FANS）皆為「公開可讀、自動存取受限」：Berriz 維持現況待決策（D26）；Weverse 與 Berriz 條款高度同構（禁機械存取）；FANS 自動化禁令為三平台中最明確（第 10 條第 3 款第 12 項明文點名腳本、bot、爬蟲）。
5. **三項採集工具皆不納入正式採集鏈。** Scrapling 列為研究備選（反爬能力與條款禁令衝突，禁用）；social-media-research-skills 與 muse-grok-x-search 僅可作一次性人工研究／輿情輔助。
6. **TWICE 已進入「團體歸 JYP、成員個人約分散」階段。** Jihyo 離開 JYP 成立 EMITHAUS（仍為 TWICE 成員）；Jeongyeon 轉 BARO 並開設個人 Weverse 社區（含 Calendar）。團體行程來源不變；成員個人行程須按成員拆分來源，不可假設「TWICE 官網＝全部成員行程」。

## 2. 來源矩陣

### 2.1 官方來源矩陣（活動事實主幹）

| 來源 | 團體 | 公開行程／公告 | 需登入／金鑰／付費 | 穩定 ID | 更新頻率 | 取消／變更識別 | 合規等級 |
|---|---|---|---|---|---|---|---|
| Berriz 公告＋日曆 | IVE | 有（公告每頁 10 條、日曆 API） | 免登入；無公開 API 文件 | communityId=7；公告／日曆 ID | 每小時排程（實測觸發僅約 8%，R02 B1） | 無結構化標記，須公告文本比對 | **C 紅**：維持現況，D26 待決策；403 原因 UNVERIFIED |
| Starship 官網 | IVE | 無行程頁，僅專輯列表 | 免登入 | 無 | 不適用 | 不適用 | B 黃：公開可讀，無行程可採 |
| Weverse 公告 | aespa | 有（公告免登入可讀；40306／40307 全文已讀） | 免登入讀；無公開 API | 社區 slug `aespa`；公告 ID 遞增（35057～40307） | 隨官方發布 | **有官方延期公告實證**（**線上延遲串流**延播 12/1→12/5；線下場次不受影響，見 R02-03） | B 黃：條款禁機械存取，未批准前不得啟用正式採集 |
| Weverse Shop 公告 | aespa | 有（簽售／中獎／延期／直播票務） | 免登入讀 | 藝人 ID `133` | 隨官方發布 | 有延期公告實證 | B 黃：同 Weverse 條款 |
| SMTOWN App | aespa | App 內有 SCHEDULE 功能（第三方證據） | 登入／API 皆 UNVERIFIED | — | UNVERIFIED | UNVERIFIED | 灰：未驗證 |
| JYP 官網 Schedule＋Notice | TWICE | 有（Schedule 月曆、Notice 列表） | 免登入讀 | NoticeNumber（1440／1441 等，僅 Notice 公告；Schedule 無事件級 ID，見 R02-02） | 隨官方發布 | UNVERIFIED（月度圖片，事件無法文字提取） | B 黃：robots.txt 禁 /api/、/_next/，不可作採集入口 |
| JYP FANS App | TWICE | 有（公告／事件部分免登入可讀，3 則已驗） | 部分免登入；無公開 API | 社區 slug `twice`；notice/event ID | 隨官方發布 | UNVERIFIED | B 黃：自動化禁令最明確，禁腳本／bot／爬蟲 |
| 零售商簽售公告 | aespa／TWICE | 有（Withmuu、JYP SHOP、日本零售商） | 報名須購專輯＋登入；中獎名單為個人資訊，不得採集 | 零售商公告板 | 隨零售商發布 | 公告板可回溯（推論） | B 黃：僅公告層可作來源，中獎名單禁採 |
| 官方 X／YouTube／IG | 三團 | 有（唯一三團通用層） | 免登入讀；API 須 key（現有來源） | 帳號 handle；數字 ID UNVERIFIED | 隨官方發布 | 無結構化標記，須逐條解析 | B 黃：非結構化；X／IG 條款未逐條核對 |
| Melon Ticket | IVE／aespa 韓國場 | 有（經公告引用；prodId 穩定） | 訂票須登入；無公開 API | prodId（如 214159） | 隨售票 | UNVERIFIED（下架後不可回溯） | B 黃：僅作票務佐證 |
| NOL World（原 Interpark Global） | TWICE 韓國場 | 有（首爾終場售票方，本輪已解決） | 訂票須登入；無公開 API | — | 隨售票 | UNVERIFIED | B 黃：僅作票務佐證 |
| Ticketmaster Discovery API | 三團海外場 | 有（售票演唱會目錄） | 須申請免費 key；5,000 calls/day | US artist ID：IVE 2860741、aespa 2887549、TWICE 2548848；Discovery K-ID 僅 aespa 有候選 | 未公布（售票系統直連，推論） | 有 `status` 欄位（未實測，UNVERIFIED） | **A 綠（有條件）**：唯一官方 API 授權來源；韓／日／港／台覆蓋 UNVERIFIED；第 10 條限流保留權、第 11 條禁從 API 獲利 |

### 2.2 聚合／身份來源矩陣

| 來源 | 身份資料 | 活動資料 | 需金鑰／付費 | 穩定 ID | 更新頻率 | 取消／變更識別 | 合規等級 |
|---|---|---|---|---|---|---|---|
| MusicBrainz | **適用 P0**：MBID＋外部 ID 映射，三團已驗 | **不適用**：Event 實體僅 22 筆零星歷史紀錄（IVE 6／aespa 9／TWICE 7），無場館／票務，含日期錯誤 | 免費免 key；1 req/s | MBID 穩定 | 社群編輯，無 SLA | `cancelled` 欄位存在但實測皆 false，不可用 | A 綠（身份 only）：核心 CC0 |
| Wikidata | **適用 P0**：QID 身份中樞，三團已驗 | **不適用**：無行程類屬性 | 免費免 key；wbgetentities 最多 50／call | QID 穩定 | 定期快照（WDQS v2 已於 2026-11-23 全面開放；v1 至 2027-06-30） | 不適用 | A 綠（身份 only）：CC0 |
| Kuromi API | 有條件適用 P2：三團 `/group` 首次實測成功，MBID／QID 與直查吻合 | **不適用**：無活動端點 | 免 key；限流數字 UNVERIFIED | 回傳 MBID／QID（上游穩定 ID） | 快取 TTL 1h～24h | 不適用 | 灰：授權／條款 UNVERIFIED，不得作唯一依賴 |
| Concert Radar | 不適用 | **不適用**：本身無活動資料，僅轉發 Ticketmaster；已停更 59 天、無亞洲覆蓋 | — | — | 已停滯（HEAD 2026-10-10） | 不適用 | D 灰：不採納 |
| KpopAPI | 不適用（查無存在證據） | 不適用 | — | — | — | — | D 灰：不採納 |
| FanGraph API | 未核查（搜尋中偶然發現，不在任務範圍） | 未核查 | 須 key（自稱） | — | — | — | 灰：日後可另開任務 |

### 2.3 線下活動覆蓋矩陣（來源存在性，對照 R08-06）

| 類型 | IVE | aespa | TWICE |
|---|---|---|---|
| 簽售會 | ✅ VERIFIED（33 場） | ✅ VERIFIED（本輪升級：Weverse Shop＋日本零售商） | ✅ VERIFIED（本輪升級：Withmuu／JYP SHOP） |
| 見面會 | ✅ VERIFIED（1 場） | ✅ VERIFIED（證據升級：40306／40307 全文） | ⚠️ 部分 VERIFIED（粉絲派對 10/17 有據；正式 fan meeting 仍待核實） |
| 演唱會 | ✅ VERIFIED（33 場） | ✅ VERIFIED | ✅ VERIFIED |
| 快閃／展覽 | ✅ VERIFIED（快閃 3＋展覽 1） | ✅ VERIFIED（SMTOWN &STORE） | ✅ VERIFIED（本輪升級：官網 Notice 1440／1441；展覽本身仍無據） |
| 公開錄製 | ❓ UNVERIFIED | ❓ UNVERIFIED | ❓ UNVERIFIED |
| 其他（頒獎／音樂節等） | ✅ VERIFIED | ❓ UNVERIFIED | ✅ VERIFIED |
| **VERIFIED 格數（／6）** | **5（不變）** | **4（由 3 升至 4）** | **4.5（由 3 升至 4.5）** |

計數口徑：來源存在性，非行程完整率（沿用 R08-06）。

## 3. 合規等級定義與判定

| 等級 | 定義 | 來源 |
|---|---|---|
| **A 綠（有條件可接入）** | 官方授權或開放授權明確，自動存取有依據；仍須遵守限流／署名／快取條件 | MusicBrainz、Wikidata（身份 only）；Ticketmaster（活動，須先申請 key 並通過條款審查） |
| **B 黃（公開可讀、自動存取受限）** | 公開可讀，但條款限個人非商業使用或禁機械存取；正式採集須另行批准，現階段僅能人工查閱／人工檔補錄 | Weverse、Weverse Shop、FANS、JYP 官網、Starship 官網、零售商公告、Melon／NOL／YES24、官方社群 |
| **C 紅（維持現況待決策）** | 現行使用在條文字面上有直接衝突跡象；維持現況，不得擴大 | Berriz（D26；D-B-01～D-B-04 待決策） |
| **D 灰（不採納／未驗證）** | 停更、查無存在、授權未驗證或不在範圍 | Concert Radar、KpopAPI、Kuromi（授權 UNVERIFIED，僅有條件快取代理候選）、Bubble／Lysn（付費牆內私訊，否決）、FanGraph（未核查） |

關鍵條文（本輪重核無變化）：Berriz 第 8 條第 1 項（僅個人非商業使用）、第 3 款第 2 項（禁未經授權複製／散布）、第 7 項（禁未經授權存取伺服器或網絡系統）；Weverse 第 4 條 (c) 機械存取、第 8 條 (a) 個人非商業使用（與 Berriz 高度同構）；FANS 第 10 條第 3 款第 12 項（明文禁腳本、bot、爬蟲）、第 12 條（限個人非商業使用）；Ticketmaster 第 10 條（限流／封鎖保留權，定時批量抓取屬高風險類）、第 11 條（禁從 API 獲利，權利人要求時 24 小時內下架）。

## 4. 資料欄位映射

### 4.1 身份資料 → Artist Registry（沿用 RES-007／008，UUID 為永久關聯鍵）

| 欄位 | MusicBrainz | Wikidata | Kuromi（有條件快取） |
|---|---|---|---|
| artist_uuid（CHASING 內部主鍵） | —（映射用） | —（映射用） | — |
| mbid | artist MBID（已驗：IVE／aespa／TWICE 團體＋IVE 6 成員；aespa／TWICE 成員須 lookup 逐條複核） | P434 | 回傳 MBID |
| wikidata_qid | url-rels | QID（P527 成員關係已驗） | 回傳 QID |
| slug／alias | — | — | —（CHASING 自有映射層） |
| 外部 ID（Spotify／Apple／YouTube／Melon／X） | url-rels | P856／P2002／P2003／P2397 等 | 回傳部分 |

### 4.2 活動資料 → Event＋Session Registry（UI-DATA-CONTRACT-v3）

| 契約欄位 | Berriz 日曆 | Weverse 公告 | FANS 事件 | JYP 官網 | Ticketmaster Discovery |
|---|---|---|---|---|---|
| event_uuid／session_uuid | 須由 CHASING 生成（來源無 UUID） | 須生成 | 須生成 | 須生成 | 須生成（來源 ID 僅作映射） |
| source_record_id | 日曆事件 ID（auto-berriz-*） | 公告 ID（40306 等） | notice／event ID | NoticeNumber（僅 Notice 公告）；Schedule 無事件級 ID，填 null（日期不得充當 source_record_id，見 R02-02） | 事件 ID |
| title／announcement_text | 公告標題＋內文 | 公告標題＋內文（全文可讀） | 公告標題＋內文 | Notice 標題（Schedule 事件標題無法文字提取） | name |
| starts_at_utc／timezone_iana | startDate（isAllDay=true 時須 KST 換算，RES-006 已證） | 文本日期時間（如 2026-11-28 18:00），須解析＋標註 KST | 文本日期 | 月曆圖片，須人工讀取 | localDate＋時區（結構化） |
| venue／spot | 日曆地點欄位（若有） | 公告內文 | 公告內文 | Notice 內文 | venue（地址、城市、國家、經緯度、時區） |
| ticket_status／sales | 無 | Melon prodId（見面會） | 無 | 無 | priceRanges／sales／presales／ticketLimit／購票 url |
| participation_deadline_utc | 無結構化欄位 | 公告內文（報名截止） | 公告內文 | 公告內文 | null（無獨立報名／抽選截止證據；`sales` 為售票窗口，不得冒充參與截止，見 R02-01） |
| status（取消／延期） | 無結構化標記 | 無結構化欄位；**有線上延遲串流延播公告實證**（12/1→12/5，僅適用線上串流，不適用線下場次，見 R02-03） | UNVERIFIED | UNVERIFIED | `status` 欄位（未實測） |
| evidence／credibility | 來源連結＋快照 | 來源連結＋全文快照 | 來源連結 | 來源連結 | 來源連結＋API 回應 |
| license_note | review_needed（D26 待決策） | review_needed（條款禁機械存取） | review_needed（自動化禁令最明確） | review_needed | 須登記 Affiliate／署名要求（U-3 未結） |

**核心缺口（R02 修正）**：沒有任何來源提供結構化的參與截止時間（Ticketmaster 的 `sales`／`presales` 為售票窗口，非參與截止，見 R02-01）；除 Ticketmaster `status`（未實測）外，沒有任何來源提供結構化的取消／延期狀態；票務狀態除 Ticketmaster 售票窗口外，全部須以公告文本比對或人工檔補錄識別（DATA-02 C04 sidecar 為已設計的補償方案，Coding 另審）。

## 5. 優先接入順序（僅供決策，未批准）

| 優先級 | 項目 | 條件／前置決策 |
|---|---|---|
| **P0** | 身份：MusicBrainz＋Wikidata 雙基底，擴至 aespa／TWICE | 沿用 RES-005／007／008；aespa／TWICE 成員 MBID／QID 須逐條複核（U-22／U-23）後方可寫入對照表 |
| **P1** | 活動：Ticketmaster Discovery API（僅覆蓋地區售票演唱會） | 須 PM 批准申請免費 key；正視第 10 條限流保留權（不得沿用每小時定時批量抓取）與第 11 條禁獲利；韓／日／港／台覆蓋須先結案 U-1／U-2 |
| **P2** | 活動：官方來源人工查閱＋人工檔補錄（Weverse aespa、FANS＋JYP 官網 TWICE、Berriz IVE 維持現況） | 正式自動採集一律須另行批准；Berriz 依 D-B-01（限制或停用二選一）定案後執行；Weverse／FANS 須先取得授權或完成合規審查 |
| **P3** | Kuromi 唯讀快取代理（身份對照加速） | 須先結案授權（U-10）與限流（U-11）；不得取代 MB＋Wikidata，不得作唯一依賴 |
| **不採納** | Concert Radar、KpopAPI | 結論不變 |
| **不納入正式鏈** | Scrapling、social-media-research-skills、muse-grok-x-search | 僅一次性人工研究／輿情輔助（見 §6）；Scrapling 反爬功能禁用 |

## 6. 採集工具評估摘要

| 工具 | 授權 | 維護風險 | 適用場景 | 正式鏈 | 關鍵限制 |
|---|---|---|---|---|---|
| Scrapling | BSD-3-Clause（已驗） | 低（v0.5.3，2026-12-06；108k stars） | 公開 HTML 官網結構探查（研究備選） | **不納入** | 主打繞過 Cloudflare Turnstile＋TLS 指紋模仿，與 Weverse／FANS／X／IG 條款禁令直接衝突，**禁用**；接入須引入 Python＋瀏覽器，改架構（D11 凍結下不做） |
| social-media-research-skills | 技能 MIT；資料層商業 API 付費 | 中（repo 僅 7 提交、0 release；廠商鎖定） | 一次性人工研究輔助（競品／趨勢） | **不納入** | 免費僅 100 credits，之後 $1.88／1k；X／IG 禁令不因中介而解除；無 Weverse／Berriz／FANS 覆蓋 |
| muse-grok-x-search | 技能 MIT；使用須付費訂閱／API key | 高（單一作者、6 提交；Grok Build 2.x 已實證使 x_search 失效） | 一次性人工輿情輔助（X 反應查詢） | **不納入** | Premium $30／月已超月預算 ¥200；須互動 device-code 登入，**無法進 GitHub Actions**；回傳 Grok 摘要非原始結構化資料，須人工點開核對 |

三項工具皆不違反 D26 本身（皆與 Berriz 無直接關係），但皆不得用於擴大 Berriz 存取。重新評估觸發條件見 SRC-C §6.4。

## 7. 風險

| # | 風險 | 等級 | 說明 |
|---|---|---|---|
| R-1 | Berriz 合規未解除 | 高 | 現行每小時自動抓取＋公開轉載在條文字面上有直接衝突跡象；D-B-01（限制或停用二選一）仍待決策；日曆端點 403 原因仍 UNVERIFIED；tokenClash 溯源 107 筆中 70 筆逐筆 UNVERIFIED |
| R-2 | Weverse／FANS 自動化禁令 | 高 | 兩平台條款皆禁機械存取，FANS 更明文點名腳本／bot／爬蟲；正式採集須授權，否則只能人工查閱 |
| R-3 | 排程稀疏（Actions 觸發僅約 8%） | 中 | R02 B1 已證：整點排程在高負載佇列中被延遲／丟棄；「每小時自動更新」對外說法與實測不符；觸發率回升會使 Berriz 實際呼叫量回升，須與 D-B-01 一併決策 |
| R-4 | TWICE 成員經紀約分裂 | 中 | 團體歸 JYP、成員個人約分散（Jihyo→EMITHAUS、Jeongyeon→BARO、Chaeyoung 去向 UNVERIFIED）；成員個人行程來源須按成員拆分，Registry 須登記成員所屬變更 |
| R-5 | 身份資料錯誤外溢 | 中 | MusicBrainz Event 實測含日期錯誤（aespa SMTOWN LIVE 誤為 2016-01-31）與拆分不一致；成員 MBID／QID 寫入前須逐條複核，否則整批活動歸屬錯 |
| R-6 | Ticketmaster 條款與覆蓋風險 | 中 | 第 10 條限流／封鎖保留權（定時抓取屬高風險類）；韓／日／港／台覆蓋 UNVERIFIED；`priceRanges` 回傳率、5／秒 vs 2／秒矛盾未解 |
| R-7 | 取消／變更識別能力缺失 | 中 | 除 Ticketmaster `status`（未實測）外無結構化取消標記；Weverse 僅有線上延遲串流延播公告實證（12/1→12/5，不適用線下場次，見 R02-03）；其餘來源皆 UNVERIFIED，須文本比對或人工補錄 |
| R-8 | 工具維護與成本風險 | 低–中 | Scrapling pre-1.0 破壞性變更；ScrapeCreators 廠商鎖定＋付費；grok-x-search 單一作者＋上游測試版已斷裂；三者皆不進正式鏈，風險已隔離 |

## 8. 本輪變化發現彙總（18 項，C-01～C-18）

新增來源層：Weverse Shop 公告層（aespa，藝人 ID 133）；Jeongyeon 個人 Weverse 社區（slug `yujeongyeon`，含 Calendar）；零售商簽售公告層（Withmuu、JYP SHOP、日本零售商）。

已解決的先前 UNVERIFIED：aespa／TWICE Ticketmaster 數字 ID（Discovery K-ID 僅 aespa 有候選）；TWICE 韓國場售票方 NOL World；Jeongyeon 個人 Weverse 社區；aespa 簽售；TWICE 簽售；TWICE 快閃店；FANS 條款全文核實；Jihyo 離開 JYP 傳聞確認。

確認無變化者：Berriz 條款／robots.txt、Weverse 條款、TWICE Schedule 頁、Weverse 公告 36692、FANS 公告 jozomg45lv、Starship IVE 頁、aespa.com、Concert Radar、KpopAPI、Ticketmaster 條款（2023-06-27）。

身份變化旗標：Jeongyeon 轉 BARO＋個人 Weverse 社區；Jihyo 離開 JYP＋成立 EMITHAUS（仍為 TWICE 成員）；Chaeyoung 離開 JYP（僅一處表述，去向 UNVERIFIED）。

## 9. UNVERIFIED 清單彙總（本輪）

- **A 路（24 項，U-A-01～U-A-24）**：Berriz 日曆端點即時狀態；TWICE Schedule 事件內容（須 live browser 實測）；FANS 是否全部免登入可讀；X／YouTube 數字 ID；SMTOWN App 登入／API；行程完整率；三團公開錄製逐筆核對；aespa／TWICE Discovery K-ID；TWICE 官網／FANS 取消公告實例；其他 TWICE 成員個人 Weverse 社區；Ticketmaster 事件狀態欄位；Chaeyoung 去向；EMITHAUS 官方渠道；日本官網行程內容等（完整清單見 SRC-A §9）。
- **B 路（24 項，U-1～U-24）**：Ticketmaster 韓／日／港／台覆蓋、品牌指南、註冊流程、`priceRanges` 回傳率、5／秒 vs 2／秒矛盾、快取「合理期間」、Kuromi 條款／限流／倉庫／營運者、MB 商標、KpopAPI 存在性、Kuromi `limit=5` 異常、MB 搜尋升級影響、三團 attractionId、成員 MBID／QID 逐條複核、FanGraph API（完整清單見 SRC-B §4）。
- **C 路（15 項，R02 已修正其中 2 項，見 R02-04）**：研究分支 HEAD／DECISIONS.md 原文（R02 已結案：`laicheukwan/chasing-app` 為公開 repo，固定提交 `e84bb089` 的 DECISIONS.md 可免登入讀取，D84–D112 已讀回）；D11 凍結原文與範圍（R02 已結案：原文可公開讀取）；Codex DATA-02／03 未能讀取；Scrapling 未結 issue 精確現值／破壞性變更／MCP CAPTCHA 指示；ScrapeCreators 免費 bonus credits（1,200 vs 7,000 不一）／服務條款全文；X／IG／Meta 條款官方原文；Grok Build 訂閱額度／定價（完整清單見 SRC-C §7）。
- **本輪結案**：Kuromi `/group` 三團實測成功（B 路 C-1／C-2）；A 路 8 項已解決（見 §8）。

## 10. 待決策事項（未批准，僅供 PM 與 Codex 決策）

- D-SRC-01：P0 身份擴展至 aespa／TWICE（成員 MBID／QID 逐條複核後寫入對照表）是否批准。
- D-SRC-02：是否批准申請 Ticketmaster 免費 key（P1），並接受第 10 條限流保留權與第 11 條禁獲利約束。
- D-SRC-03：Weverse／FANS 正式採集授權路徑（申請授權信／維持人工查閱），與 Berriz D-B-01 一併決策。
- D-SRC-04：TWICE 成員個人行程是否納入收錄範圍；若納入，按成員拆分來源的 Registry 規則。
- D-SRC-05：Kuromi 唯讀快取代理是否推進（須先結案授權 U-10 與限流 U-11）。
- D-SRC-06：Scrapling 研究備選的使用條件（SRC-C §6.1 五項條件）是否採納。
- D-SRC-07：來源級監測及 provenance 契約（R02 B2）與本輪欄位映射的整合方式，Coding 另審。
- 沿用：D-B-01～D-B-04（Berriz）、D-ARCH（多藝人架構決策）、D-ID（身份契約草案批准）、MVP P0 是否立項、D11 正式契約凍結、D26 不擴大 Berriz 存取。

## 11. 研究檔案清單（本輪新增 4 檔）

| 檔案 | 內容 | 位元組 |
|---|---|---|
| CHASING-多藝人活動來源研究-回報.md | 本報告（綜合） | 見 SHA 清單 |
| SRC-A-官方來源.md | A 路：官方來源（611 行） | 73,539 |
| SRC-B-聚合身份來源.md | B 路：聚合／身份來源（347 行） | 40,638 |
| SRC-C-採集工具評估.md | C 路：採集工具評估（452 行） | 56,571 |

限制遵守：僅研究及公開資料核查；未繞過登入、反爬、存取控制或 Berriz 合規限制；未啟動真實自動採集；未安裝生產依賴；未修改產品程式碼；未申請 API key；未啟用正式採集；未部署；未合併；未推送正式分支。完成後已停止，等待 PM 指令。

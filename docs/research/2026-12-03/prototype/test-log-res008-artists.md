# 測試日誌：RES-008 任務 2——Layer 2／3 身份驗證（artists-v4）

- 任務 ID：CHASING-RES-008-W2（任務 2）
- 研究日期：2026-12-04（CST）
- 工作目錄：`~/workspace/research/chasing-res-001-004/`
- 基準：研究分支 `research/data-sources`，任務給定 HEAD `e8edd4203a7565a552e758d0e1191840b1db66d9`
  （本輪以 `git show e8edd42` 親自核對：僅 DECISIONS.md 一檔，+13 行，D12–D18 已批准；
  另見異常 A-1：任務執行期間 clone 的 HEAD 在 e8edd42 與 d6b4188 之間變動，本輪未執行任何
  git checkout／reset，交付前須由協調員重新鎖定 HEAD）。
- 狀態：RESEARCHED / PENDING REVIEW（未標記 APPROVED）
- 性質：唯讀研究。未登入任何帳號、未申請任何 API key、未付費、未繞過存取限制、
  未修改正式採集器／Actions／前端／正式資料庫／migration／Supabase；未推送或合併分支。

## 1. 執行步驟

| # | 步驟 | 指令／工具 | 結果 |
|---|---|---|---|
| 1 | 核對基線 | `git log`、`git show e8edd42`、`grep DECISIONS.md` | HEAD 當時為 e8edd42；D12–D18 文本與任務書一致；工程基線 25ae56c、研究基準 8681622 皆見於決策文本 |
| 2 | 讀取既有成果 | `prototype/artists-v3.json`、`build_artists_v3.py`、`UI-DATA-CONTRACT-v2.md`、`R07-06-coverage.md` | v3 七筆 UUID、外部 ID、待確認事項已掌握；R07-06 覆蓋率（IVE 6.0／aespa 5.5／TWICE 5.0）沿用 |
| 3 | Layer 1 實查：MB＋Wikidata 公開 API | `curl`／Python `urllib`（MusicBrainz ws/2、Wikidata wbgetentities，免 key，User-Agent `CHASING-Research/RES-008`，MB 限流 1 req/s，503 時退避重試） | aespa／TWICE 團體＋13 名成員的 MBID／QID／出生日期全部交叉核對通過（見 §2） |
| 4 | Layer 2 實查：MB url-rels | 同上（`inc=url-rels`，團體 3 筆＋成員 19 筆） | 團體 Spotify／Apple／YouTube／Melon 全數取得；成員 45／88 欄取得（見 §3） |
| 5 | Layer 2 交叉核對：Spotify 團體 ID | `browser.search`（Spotify Newsroom 官方稿、checkleaked／mystreamcount 雙追蹤器）；`browser.open` 直開 open.spotify.com 兩次皆無可提取內容（見異常 A-2，未重試） | aespa `6YVMFz59CuY7ngCxTxjpxE` 由 Spotify 官方 Newsroom 確認；TWICE `7n2Ycct7Beij7Dj7meI4X0` 由 MB＋雙追蹤器一致確認 |
| 6 | Layer 2 歧義消解 | `browser.search`（TWICE Apple 重複條目、兩支 YouTube 頻道） | 主頻道 `UCzgxx_DM2Dcb9Y1spb9mUJA`（@TWICE，19.6M 訂閱）與日本頻道 `UCCRb6nYKaT8tzLA8CwDdUtw`（@twicejapan_official，5.28M）已區分；Apple 主條目 `1203816887`（五地店面一致），重複條目 `1718467619` 僅 na 店面一次，未填入 |
| 7 | Layer 3 實查 | `browser.open`（`weverse.io/aespa/feed`、`app.fans/community/twice/notice/jozomg45lv`，2026-12-04） | 兩頁皆免登入直接讀取成功；Berriz 沿用 2026-12-01 驗證（communityId=7） |
| 8 | 證據萃取 | `python3 prototype/gen_res008_evidence.py` | 自 `/tmp/res008/raw/` 原始 API 回應程式萃取，寫入 `prototype/res008-evidence.json`（23,597 位元組） |
| 9 | 建構 v4 | `python3 prototype/build_artists_v4.py` | 首次執行鑄造 15 個新 UUID（寫入 `prototype/res008-new-uuids.json`），產出 `prototype/artists-v4.json`（22 筆） |
| 10 | 驗證 | `python3 prototype/validate-res008-artists.py` | 初跑 237／238（1 項為驗證腳本自身比對錯誤，已修正）；修正後 **238／238 全部通過**；重建後重跑仍為 238／238（UUID 沿用 map 檔，可重現） |

## 2. Layer 1 實查記錄（2026-12-04）

- aespa 團體：MB 搜尋首位（score 100，KR，2020-10-26）MBID `b51c672b-85e0-48fe-8648-470a2422229f`；
  Wikidata `Q100877982`（South Korean musical group），P434 與 MBID 一致，P571 單值 2020-10-26，
  P527 四名成員 QID 與 MB artist-rels 四名成員 MBID 一一對應。
- TWICE 團體：MB 搜尋首位（score 100，KR，2015-07-07）MBID `8da127cc-c432-418f-b356-ef36210d82ac`；
  Wikidata `Q20645861`，P434 與 MBID 一致，P571 無值，P527 九名成員 QID 與 MB artist-rels
  九名成員 MBID（2015-07-07 起）一一對應；另有 MISAMO 小分隊 MBID（未建檔，見 R08-02 §5）。
- 13 名成員：逐人以 MB ws/2 讀取（name／type／disambiguation／aliases）＋ Wikidata
  wbgetentities（P569 出生日期、P434 MBID），13／13 兩來源一致。MB 曾回 503 約 8 次
  （giselle、mina、chaeyoung、ningning、jihyo、tzuyu、anyujin、liz 各一次），
  皆以 5–30 秒退避重試後成功，未繞過限流。
- IVE 七筆 Layer 1 沿用 v3（RES-002／E1），本輪未重查；驗證腳本斷言其 MBID／QID／出生日期
  與 v3 逐字相同（A3 全數通過）。

## 3. Layer 2／3 驗證結果（計數）

| 團體 | Layer 1（逐筆） | Layer 2（Spotify／Apple／YouTube／Melon，逐欄） | Layer 3（主平台） |
|---|---|---|---|
| IVE | VERIFIED 7／UNVERIFIED 0／NOT RUN 0 | VERIFIED 16／UNVERIFIED 12／NOT RUN 0（共 28 欄） | VERIFIED 1／UNVERIFIED 0／NOT RUN 0（Berriz=7；成員 6 筆 not_applicable） |
| aespa | VERIFIED 5／UNVERIFIED 0／NOT RUN 0 | VERIFIED 10／UNVERIFIED 10／NOT RUN 0（共 20 欄） | VERIFIED 1／UNVERIFIED 0／NOT RUN 0（Weverse=aespa；成員 4 筆 not_applicable） |
| TWICE | VERIFIED 10／UNVERIFIED 0／NOT RUN 0 | VERIFIED 19／UNVERIFIED 21／NOT RUN 0（共 40 欄） | VERIFIED 1／UNVERIFIED 0／NOT RUN 0（FANS=twice；成員 9 筆 not_applicable） |
| **合計** | **VERIFIED 22／0／0** | **VERIFIED 45／UNVERIFIED 43／NOT RUN 0（共 88 欄）** | **VERIFIED 3／0／0** |

- Layer 2 團體三筆皆為 4／4 VERIFIED；成員 19 筆中 2 筆 0／4（MOMO、MINA：MB 無任何 Layer 2 rel），
  其餘 1–3／4。成員 YouTube 頻道 19／19 未驗證（無任何成員有 MB youtube rel）。
- Layer 3 不在籍平台：IVE 不在 Weverse／FANS、aespa 不在 Berriz／FANS、TWICE 不在 Berriz——皆為
  已驗證不存在（沿用 R06-04），不計入 UNVERIFIED；TWICE Weverse 團體社區缺席已驗證，
  但 Jeongyeon 個人社區傳聞未核實，單列 UNVERIFIED（見 R08-02 §4.3）。

## 4. 驗證腳本結果

- `validate-res008-artists.py`：**238／238 通過，0 失敗**（A：v3 繼承 50 項；B：格式 9 項；
  C：證據交叉核對 88 項；D：關聯一致性 25 項；E：layer_verification 一致性 66 項）。
  驗證範圍含：七個 IVE UUID 逐字相同、15 筆新 MBID／QID／DOB 與證據檔逐字相同、
  Layer 2 四欄與證據值相同（含 5 項人工覆寫斷言）、members／member_of UUID 互為一致、
  legacy_mapping 僅 aespa／twice 補 uuid。
- 建構可重現性：重跑 `build_artists_v4.py` 後驗證仍為 238／238（新 UUID 沿用
  `res008-new-uuids.json`，不再重新鑄造）。

## 5. 異常及未執行事項

- **A-1（基線浮動）**：任務執行期間，`chasing-app` clone 的 HEAD 在 e8edd42（任務給定）與
  d6b4188 之間變動；本輪未執行任何 git 操作。本輪交付物不依賴 clone 的即時 HEAD
  （e8edd42 的內容已於任務開始時以 `git show` 親自核對；e8edd42 commit 物件仍存在，
  `git cat-file -t e8edd42` 返回 `commit`）。協調員提交前須重新鎖定 HEAD。
- **A-2（Spotify 直開失敗）**：`browser.open` 直開 `open.spotify.com/artist/<id>` 兩次皆
  「無可提取內容」（依指示未重試、未換工具繞過）。團體 Spotify ID 改以 Spotify 官方
  Newsroom（aespa）及 MB url-rels＋雙獨立追蹤器（TWICE）確認；直接開啟失敗不證明 ID
  錯誤，亦不證明頁面不存在，僅記錄為方法限制。
- **A-3（MusicBrainz 503）**：MB ws/2 在成員逐筆查詢中共回 503 約 8 次，皆以退避重試成功；
  未提高頻率、未更換來源繞過。
- **未執行**：Melon 頁面未直接抓取（JS／地區限制），Melon ID 以 MB url-rels 為單一來源
  （見 R08-02 §3.3）；Weverse／FANS 數字 communityId 未公開揭露，留 UNKNOWN，未猜測；
  未登入任何平台、未申請 API key、未修改正式檔案、未推送。

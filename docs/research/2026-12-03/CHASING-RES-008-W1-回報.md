# CHASING-RES-008-W1 回報：任務 1 夾具補正＋任務 4 Event/Session 原型

- 任務 ID：CHASING-RES-008-W1
- 研究日期：2026-12-04
- 工作目錄：`~/workspace/research/chasing-res-001-004/`
- 狀態：RESEARCHED / PENDING REVIEW（未標記 APPROVED）
- 性質：研究目錄內的成果回報。**不修改正式採集器、Actions、前端、正式資料庫、main、`v0.2-accounts-sync`、migration 或 Supabase；不推送、不合併、不部署、不遠端遷移。**

## 0. 基線核對（先讀，親自核對）

| 項目 | 任務書給定值 | 實測值 | 判定 |
|---|---|---|---|
| 研究分支 HEAD | `e8edd4203a7565a552e758d0e1191840b1db66d9` | 遠端 `origin/research/data-sources` 為 `e8edd4203a7565a552e758d0e1191840b1db66d9` ✅ | 一致 |
| `25ae56c` → `e8edd420` 差異 | 僅 `DECISIONS.md` 一檔，+13 行 | `git diff --stat`：`DECISIONS.md \| 13 +++++++++++++`，1 file changed ✅ | 一致 |
| 工程基線 | `25ae56c070fbee97f96b68bcc97028e97b0fe6db` | 本地物件存在，訊息為 RES-007 報告附錄 ✅ | 一致 |
| 研究基準 | `868162299feda772205f27cf99b6023d06241bda` | 本地物件存在（V02-SEC-06-B）✅ | 一致 |
| D12～D18 | 以遠端 `DECISIONS.md` 為準，親自讀過 | 已讀遠端 diff 全文：D12 Berriz 維持現狀；D13 確認 TWICE 為第三組對照藝人；D14 開放 Layer 2／3 合規身份驗證（僅合法授權來源，未知 ID 不得猜測）；D15 研究 Event＋Session UUID 分層（僅隔離原型）；D16 建立新版測試夾具（保留舊版及規則映射）；D17 完善 UI V2 資料契約草案（暫不正式接入）；D18 允許 RES-008 研究分支原型及測試 ✅ | 已核對 |
| D11 | 繼續凍結，F-14 正式身份契約不得實作 | 本輪無任何正式契約實作 ✅ | 遵守 |

附註：唯讀 clone 副本（`chasing-app/`）本地 checkout 仍為較舊的 `d6b4188`，未以此為準；基線以 `git fetch` 後的遠端分支為準核對。本輪未寫入 clone 副本（僅 `git fetch`／`git show`／`git diff` 唯讀操作）。

## 1. 任務 1——補齊 RES-007 驗收證據，建立新版 FX-11 及規則映射

### 1.1 背景

RES-007 報告 A-3：FX-11 語義反轉——在 v3 下該案 FAIL 的真正原因是 members 內 uuid 未登錄的懸空參照（dangling reference），而非用了 uuid；verdict 保留，舊夾具檔凍結未改，後續修訂時應改寫。

### 1.2 交付

- 新版夾具 `prototype/fixtures/fixtures-v2.json`（`fixtures_version: r08-01-fixtures-v2`，16 案）：
  - FX-01～FX-14 的 dataset 與舊版逐字相同（驗證腳本以 deep equal 檢查，14/14 相同）；只改 title／purpose／reason 文字（v2→v3 語義）與 `expected_failed_rules`（v2 編號→v3 編號）。
  - FX-11 改寫：語義改為「members 內 uuid 必須已登錄，否則 FAIL（懸空參照）」；預期規則只剩 `R-assoc-target-exists`。
  - 新增 FX-15（R07-04 §2.2 建議）：關聯欄位填入 artist_id slug 即 FAIL；新增 FX-16（正向對照）：關聯欄位填入已登錄 uuid 且雙向一致即 PASS。
- 規則映射 `R08-01-fx11-規則映射.md`：規則層對照（v2→v3，含語義反轉的兩條規則）＋逐案對照表（16 案：舊版規則→新版規則→verdict 是否改變→依據）＋FX-11 專節。
- 建構腳本 `prototype/build_fixtures_v2.py`（冪等；先驗舊版 SHA，不符即中止）與驗證腳本 `prototype/validate-res008-fx11.py`（重用 `validate-res007.py` 的 v3 驗證邏輯，不複製、不改舊腳本；新版作 verdict＋規則字面比對，舊版作 verdict 回歸）。

### 1.3 FX-11 新舊對照摘要

| 項目 | 舊版（v2） | 新版（v3） |
|---|---|---|
| title | 關聯欄位誤用 uuid 而非 artist_id slug | members 內 uuid 未登錄（懸空參照） |
| 失敗原因 | 「用了 uuid」是類型錯誤 | uuid 格式合法，失敗原因是該 uuid 未登錄（懸空參照） |
| 預期觸發規則 | R-assoc-uses-artist-id、R-assoc-target-exists（2 條） | R-assoc-target-exists（1 條） |
| 實跑觸發規則 | R-assoc-target-exists（RES-007 日誌） | R-assoc-target-exists（本輪實跑）✅ |
| verdict | FAIL | FAIL（不變） |
| dataset | `crew` members `["78787878-7878-4787-8787-878787878787"]` | 逐字相同，未改 |

### 1.4 測試結果

執行命令（工作目錄根部）：`python3 prototype/validate-res008-fx11.py --log prototype/test-log-res008-fx11.md`，**退出碼 0**。

| 檢查 | 通過／總數 | 判定 |
|---|---|---|
| 舊版凍結檢查（SHA 與 R07-04 §7.1 比對） | 一致，未修改 | ✅ |
| 新版 dataset 同一性（FX-01～FX-14） | 14/14 逐字相同 | ✅ |
| 新版夾具 verdict＋規則字面比對 | 16/16 案一致 | ✅ |
| 舊版夾具回歸（verdict，唯讀） | 14/14 案一致 | ✅ |

16 案 verdict 全部不變（PASS 5 案：FX-01／02／04／05／16；FAIL 11 案：其餘）。規則集合有增減者為 FX-08／10／11／12／13／14，皆有據可查（見 R08-01 §3）；**實作缺陷：0 件**。

## 2. 任務 4——Event＋Session UUID 分層研究原型

### 2.1 設計

以 RES-007 的 `events-v1.json`（14 筆示例事件，獨立永久 UUID）為基礎，建立 `prototype/events-v2.json`（16 筆 Event、20 個 Session）。遷移規則 M1～M10（詳見 `build_events_v2.py` 開頭 docstring）：

- **M1 身份繼承**：v1 14 個 uuid 逐字繼承為 v2 event_uuid，全數可追溯（為某筆 v2 event_uuid，或出現於某筆 previous_ids）。
- **M2 多場次**：v1 午場／晚場合併為同一 Event（event_uuid 取午場筆），下掛 2 個 Session；晚場 uuid＋event_id 留 previous_ids。
- **M3 Session 身份**：每個 Session 有獨立永久 session_uuid（UUID v4）＋人類可讀 session_id（`ses-<slug>`），以 `session.event_uuid` 指回父 Event。
- **M4 延期**：Session 延期只改 Session 的 date／starts_at_utc，舊日期保留於 `previous_dates` 及 history（postponed，附 old／new date）。
- **M5 取消分層**：Event 取消 vs Session 取消——單一 Session 取消不取消整個 Event；全部 Session 取消時 Event 亦須為 cancelled。
- **M6 拆分**：原 Session 保留（status=split，split_into 列出新 Session uuid），新 Session 各帶 split_from，三者共享同一來源。
- **M7 合併**：被合併 Event／Session 不刪除，舊 event_uuid／session_uuid 保留於 previous_ids，redirects 指回存活筆。
- **M8 去重**：同一來源重複 intake 合併為一筆 Session（history change=deduped，v2 新增），不另建筆。
- **M9 改名**：title 可改，舊名移入 previous_titles，event_uuid 不變。
- **M10 收藏相容**：`favorites_compat` 以 legacy_event_id／舊 event_id 對照新 UUID；無法對照者標 UNKNOWN，不得猜測。

### 2.2 覆蓋清單

| 覆蓋項 | 原型位置 | 驗證要點 |
|---|---|---|
| 多場次（同一 Event 多 Session） | E02 `evt-ive-concert-seoul-20261206`：午場＋晚場 2 個 Session | Session uuid 唯一、隸屬正確、去重鍵須含 session_uuid |
| 延期（Session 延期保留歷史） | E05 `evt-ive-fan-concert-20261213`：Session postponed，previous_dates 保留 2026-12-06 | postponed 須附 previous_dates 及 history old／new date |
| 取消（Event 層） | E06 `evt-ive-showcase-20261208`：Event＋唯一 Session 皆 cancelled | 全部 Session 取消時 Event 須為 cancelled |
| 取消（Session 層） | E15 `evt-ive-fansign-seoul-20261221`：上午場照常、下午場取消，Event 仍 active | 單場取消不取消整個 Event |
| 拆分（一個 Session 拆為兩個） | E14 `evt-ive-fanmeeting-seoul-20261222`：原 Session（split）拆為 11:00／16:00 兩場 | split_into／split_from 互相指回，共享來源僅拆分兄弟可共享；另有 v1 拆分兄弟 E03／E04（Event 層） |
| 合併（兩個 Event 合併） | E09 被合併筆（Event＋Session 皆 merged，redirects 指回 E01）；E02 併入 v1 晚場筆，舊 event_uuid 留 previous_ids | 舊 id 保留、重定向目標存活、鏈須終於存活筆 |
| 去重（同一來源重複紀錄合併為一） | E16 `evt-ive-musicbank-20261218`：`berriz-calendar:2001` 重複 intake 合併為一筆 Session（history deduped）；E01 兩來源合併為同一場次 | Session 內 source_record_ids 不重複；deduped 須指回已列出的來源 |
| 改名不破壞身份 | E01 `evt-ive-m-countdown-20261204`：previous_titles=[M! Countdown]，history renamed，event_uuid 不變 | 改名者須有 history renamed 且 uuid 繼承自 v1 |
| 收藏相容性 | `favorites_compat` 5 筆：preserved 1、preserved_via_redirect 2、preserved_via_previous_ids 1、UNKNOWN 1（`ive-gda-0110`，2026 年筆不在原型檔內，不得猜測） | 每筆須可解析（Event＋Session 存在且隸屬一致）或標 UNKNOWN（resolves_to 皆為 null 且附 note）；重定向目標須存活 |
| UUID 穩定 | 13 筆直接繼承的 event_uuid 與 v1 逐字相同；新鑄 UUID 寫死於建構腳本，重跑冪等 | v1 14 個 uuid 全數可追溯 |

Session 狀態分布：scheduled 15、cancelled 2、postponed 1、merged 1、split 1（共 20）；Event 狀態分布：active 14、cancelled 1、merged 1（共 16）。

### 2.3 測試結果

執行命令（工作目錄根部）：`python3 prototype/validate-res008-events.py --log prototype/test-log-res008-events.md`，**退出碼 0**。

| 檢查 | 通過／總數 | 判定 |
|---|---|---|
| events-v2.json 全部檢查（R-EV2-*，含檔案層級、身份、繼承、KST、狀態、延期、改名、合併、拆分、去重、收藏相容） | **385/385，通過 385，失敗 0** | ✅ |

執行過程中的兩處修正（皆為驗證腳本的規則界定問題，非原型資料錯誤，已修正並重跑通過）：
1. 全日程 Session（`is_all_day=true`，starts_at_utc 為 15:00Z 日期標記）不應要求 `time`——`R-EV2-session-time-missing` 增加全日程豁免。
2. v1 形狀的來源層 `split_from`（僅含 `source_record_id`，無原 Session 可指）不應要求 `session_uuid` 存在——改為分兩型檢查：含 `session_uuid` 者須存在；僅含來源者須附 `source_record_id`（共享來源另由來源唯一性檢查把關）。

## 3. 驗證分層說明

| 層 | 內容 | 本輪狀態 |
|---|---|---|
| Layer 1 格式檢查 | JSON 結構、UUID v4／slug 格式、日期為真實日曆日期、空字串禁令、必填欄位、唯一性、關聯目標存在、雙向一致性、KST 時間換算、合併／拆分／延期／取消／去重／收藏對照 | ✅ 已跑（本報告全部內容） |
| Layer 2 身份核實 | MBID／QID 是否指向同一真實藝人、同名消歧、合併／改名／重定向的人工判定 | 未跑——須人工參與；本輪只檢查機器可驗的形狀與一致性 |
| Layer 3 外部 API 實測 | 以 MusicBrainz／Wikidata 即時查詢核對 | 未跑——本輪未呼叫任何外部 API；MBID／QID 沿用 RES-002／E1 已驗證結果 |

**Layer 1 通過 ≠ Layer 2／3 通過**（沿用 R06-01 §6.1 的關鍵區分）。本報告的「全部通過」僅指 Layer 1。

## 4. 異常及待決策事項

- **實作缺陷：0 件。未解決項目：0 件。** 兩輪驗證皆為退出碼 0，無任何一案須修正原型／驗證腳本以湊 PASS；舊版夾具與 v1 原型檔案皆未動（見 §5）。
- **停止條件未觸發**：基線相符、無身份衝突、無資料污染。
- 待決策事項（非缺陷，須 PM／創始人定案）：
  1. UUID 作永久關聯鍵及 Event＋Session 分層的正式採用待 PM 定案；D11 繼續凍結，F-14 正式身份契約不得實作——本輪只做隔離原型，不構成正式契約，暫不接入 UI V2（D17 僅完善草案）。
  2. 本輪成果為 RESEARCHED / PENDING REVIEW，正式採用、推送與合併須另行批准；本輪未推送，協調員集中提交。
  3. `favorites_compat` 的 UNKNOWN 案（`ive-gda-0110`）：2026 年同活動筆不在原型檔內，須待正式資料對照後再定，不得猜測。
  4. 多藝人同台（IVE＋aespa）案例因 aespa 未註冊而未收入 events-v2；待 aespa 實查建檔後再補（沿用 R07-04 §6；D13 已確認 TWICE 為第三組對照藝人，D14 開放 Layer 2／3 合規身份驗證，僅允許合法授權的來源及存取方式）。
  5. E02 的合併方式（v1 午場／晚場兩筆併為同一 Event）為本原型採用的遷移決策 M2；正式遷移時須另行確認「同日多場次是否合併為同一 Event」或維持分筆，兩種形狀在本原型中皆有對照（E02 合併 vs E07／E08 平台不同分筆）。

## 5. 檔案清單與 SHA 摘要

研究目錄：`~/workspace/research/chasing-res-001-004/`。以下 SHA-256 為本輪交付時的實測值（`sha256sum`；建構腳本重跑冪等，輸出 SHA 不變）：

### 5.1 本輪新增檔案（8 檔原型＋2 檔報告）

| 檔案 | SHA-256 | 用途 |
|---|---|---|
| `R08-01-fx11-規則映射.md` | —（本輪報告之一；最終 SHA 以交付時為準，不自列） | 任務 1 規則映射：FX-11 專節＋規則層對照＋16 案逐案對照 |
| `CHASING-RES-008-W1-回報.md`（本檔） | —（本檔；最終 SHA 以交付時為準，不自列） | 任務 1＋4 總回報 |
| `prototype/fixtures/fixtures-v2.json` | `134a37c3ff652dfbccca32a9da99a5923b1f47a9fe156ce356bea64ef20ac6c3` | 新版身份夾具（16 案，v3 規則） |
| `prototype/build_fixtures_v2.py` | `895add7989bdcad989729beb56a507082fd9c7c81ad432ef5ed232789133ac04` | 新版夾具建構腳本（冪等，先驗舊版 SHA） |
| `prototype/validate-res008-fx11.py` | `ee463045a6ed50a1d947738fb2124e85272dab082710cc90b5fadb3523940185` | 新版夾具驗證腳本（verdict＋規則字面比對＋舊版回歸） |
| `prototype/test-log-res008-fx11.md` | `344f940588c71bd32c76b5656d934c906270afc83c8a1080bb470e05dad3face` | 任務 1 完整測試日誌（同次執行 `--log` 輸出） |
| `prototype/events-v2.json` | `15070b0c0f196f6eac2a7e234c2ec40dae4c3a0b7a872cbbf9fe9f72e6e942cc` | Event＋Session 分層原型（16 筆 Event、20 個 Session） |
| `prototype/build_events_v2.py` | `613124d78223051b5d8f533f9faf9199c4fb1c508cf67486fcb8e53c10050aa3` | events-v2 建構腳本（冪等，先驗 v1 SHA，UUID 寫死） |
| `prototype/validate-res008-events.py` | `aa613e528533fe15335aa02a4c89ccdcce0ecd601b3221ac2cabd8de8ef6db6e` | events-v2 驗證腳本（385 項檢查，R-EV2-*） |
| `prototype/test-log-res008-events.md` | `f491e0f969377109cd271d8ea8054207c8df197b1c06a63cde5d5b0ee63e83b5` | 任務 4 完整測試日誌（同次執行 `--log` 輸出） |

### 5.2 未修改的既有檔案（供對照，證明未動）

| 檔案 | SHA-256 | 說明 |
|---|---|---|
| `prototype/fixtures/fixtures.json` | `83e028e23305be84b317fcaf7b790777f3f86612f41b1f0bd4cf314c74cd84cb` | 舊版夾具（凍結，與 R07-04 §7.1 一致；mtime 仍為 2026-12-03） |
| `prototype/fixtures/fixtures-events-res007.json` | `359fa05898cf3cc19b6ab19087051e711ac52a2f4376a5461c29adc80443b041` | 補充活動夾具（未動） |
| `prototype/events-v1.json` | `0e29b780cf56c0e7b43499b888ae45588e639e6d315bf42ecdef1c4342f7ad89` | Event Registry v1（未動；建構腳本先驗此 SHA） |
| `prototype/validate-res007.py` | `3e6278754973f6cf80967cb70de656b7bf41ce1d17d0841cdcb5fb66f637f8c3` | RES-007 驗證腳本（未動；新腳本以 importlib 重用其邏輯） |

### 5.3 未做的事

- 未修改正式採集器、Actions、前端、正式資料庫、main、`v0.2-accounts-sync`、migration、Supabase；未啟用新來源、未付費、未繞過平台限制。
- 未修改核心開發分支或操作遠端資料庫；未合併 main、未部署、未遠端遷移、未推送（協調員集中提交）。
- 未呼叫任何外部 API；全部驗證為離線靜態檢查（Layer 1），僅用 Python 標準庫。

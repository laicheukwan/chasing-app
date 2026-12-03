# CHASING 研究任務 CHASING-RES-001-004：第一批候選專案核查

> **RES-005 補正記錄（2026-12-03，任務 CHASING-RES-005）**：本文件為第一批研究的原始記錄，內容予以保留。本補正新增以下更正，不抹除原始決策過程：
> - **舊 MBID 主鍵方案已被取代**：本文件摘要與後續建議第 1 項原稱「以 MBID 為主」，已由方案 B 取代——CHASING 自有 `artist_id` 為內部主鍵，MBID、Wikidata QID 只作外部映射（見 `補充架構-身份識別方案比較.md` 及 `整合建議.md` 頂部的取代聲明）。
> - **基準說明更正**：研究基準為 `86816229`；研究分支 `research/data-sources` 實際父提交為 `cfa4b438`。兩者之間包含 Final QA 程式碼、測試及文件改動（44 個檔案、13,335 行新增，含 `supabase/functions/delete-account/index.ts`、dbtest 測試及證據、日誌），不僅 HANDOFF／TODO_LIST。上一輪歸檔回報稱「只改 HANDOFF.md 與 TODO_LIST.md」有誤，在此更正。
> - **最新核心開發 HEAD 評估**：v0.2-accounts-sync 遠端 HEAD 已由 `cfa4b438` 前進至 `00515f78`（V02-SEC-07，2026-12-03 08:38：八項產品政策定案登記＋部署前影響評估，8 個檔案、553 行新增，僅文件與政策，無業務程式碼、無 migration、無 `data/events.json`、無 GitHub Actions 改動）。與本研究的關係：無影響，不自動合併；研究基準維持 `86816229`。
> - **待確認事項已解決一項**：其餘 5 名成員 Q 號與姓名的逐條對照已由 E1 完成（見 `補充證據-E1-musicbrainz-wikidata.md`）：GAEUL Q109420011、REI Q109571132、張員瑛 Q56476186、LIZ Q109420139、LEESEO Q109572155，全部經 `wbgetentities`＋P527＋P434 三重對照驗證。
> - **新增歸檔文件**：四份補充文件已歸檔至 `docs/research/2026-12-03/`（見下方文件清單）；RES-005 原型（`prototype/artists.json` 七筆、資料契約、共用資料模型補正）亦已歸檔，見 `CHASING-RES-005-回報.md`。

- **研究任務 ID**：CHASING-RES-001-004
- **研究日期**：2026-12-03
- **Repository**：laicheukwan/chasing-app
- **現行開發分支**：v0.2-accounts-sync
- **基準 commit**：`868162299feda772205f27cf99b6023d06241bda`
- **研究狀態**：完成，**未標記 APPROVED**，等待批准。
- **授權邊界**：本輪僅唯讀 GitHub 存取、公開資料研究及本地研究文件撰寫。未修改任何程式碼、分支，未操作 Supabase，未安裝產品依賴，未接入付費服務，未部署，未合併分支。

## 基準核對

- 基準 commit `8681622`（標題「V02-SEC-06-B: stage-b tests 11-16 + R-52/R-82/R-102/R-85 updates + ha…」）已於 GitHub commit 頁核實存在：https://github.com/laicheukwan/chasing-app/commit/868162299feda772205f27cf99b6023d06241bda
- 本地獨立工作目錄 `~/workspace/research/chasing-res-001-004/chasing-app/` 為 clone 的 main（HEAD `c9a49c7`），**未切換到基準 commit**：本機執行環境對 clone 下來的倉庫內容發出執行風險提示，本輪停止在該目錄內執行任何 git 指令，改以純文字讀取與 GitHub 網頁（raw 檔）唯讀讀取分支文件。分支文件（AGENTS.md、ARCHITECTURE.md、DECISIONS.md、HANDOFF.md、TODO_LIST.md）均取自 `v0.2-accounts-sync` 分支的 GitHub raw 檔，未在本機修改任何分支。
- 若 Muse 更新開發分支，須先評估與基準 commit `8681622` 的差異，確認是否影響本研究的架構假設，不自動覆蓋既有研究基準。

## 已讀架構要點（影響本研究結論的約束）

- 靜態站（GitHub Pages、單一 index.html、無建置步驟）＋每小時 GitHub Actions 跑 `scripts/fetch-events.mjs`（7 個來源：X 付費、IVE 官網、Starship GraphQL、YouTube、IG 經 Apify、Berriz 公告與日曆免費免登入），輸出 `data/events.json`；誠實規則：無明確日期一律寫「未公布」／「待確認」，絕不編造。
- 行程資料無藝人實體表；V0.2 的 `star_id` 目前是本機序號 s1–s10，架構文件已註明須映射為穩定代碼。
- V0.2 Supabase（新加坡、Free，18 張表）：`user_follows(user_id, star_id)`、`user_favorites(user_id, event_id ＋ 11 個 snapshot_* 欄位）`、`user_events（個人行程，含 linked_event_id）`、`posts（venue / meet_where / meet_time）`。
- 硬約束：D001 Supabase Free、D007 最低限度營運（使用者已明確表示不會後續維護運營）、D010 逐版本實作、未經批准不得接入付費服務。

## 研究文件清單

| 檔案 | 內容 |
|---|---|
| `README.md`（本文件） | 任務總覽、基準核對、文件清單、摘要 |
| `RES-001-concert-radar.md` | Concert Radar 核查：參考，不建議採用 |
| `RES-002-musicbrainz.md` | MusicBrainz 核查：建議採用（MBID 身份識別） |
| `RES-003-wikidata.md` | Wikidata 核查：建議採用（Q 號身份中樞） |
| `RES-004-kpopapi.md` | KpopAPI 核查：不建議採用（無法確認存在） |
| `整合建議.md` | 藝人 ID 映射方案、官方活動來源策略、Radar／How to Meet／Spots 共用資料模型、整合優先級、MVP 及成本；**注意：其中「MBID 為主鍵」建議已被方案 B 取代，見文件頂部取代聲明** |
| `補充證據-E1-musicbrainz-wikidata.md` | 補充證據：MusicBrainz API 文件／限流／授權、IVE 六名成員 Wikidata QID 逐條對照（已歸檔，RES-005） |
| `補充證據-E2-ticketmaster-concertradar.md` | 補充證據：Ticketmaster 條款原文、Concert Radar 維護狀態及授權（已歸檔，RES-005） |
| `補充證據-E3-kuromi.md` | 補充證據：Kuromi API 可用性、授權及 IVE 實際回應（已歸檔，RES-005） |
| `補充架構-身份識別方案比較.md` | 補充架構：方案 A（MBID 主鍵）與方案 B（自有 artist_id 主鍵）比較，推薦 B（已歸檔，RES-005） |
| `prototype/artists.json` | RES-005 藝人身份原型：IVE＋六名成員共七筆（已歸檔） |
| `prototype/資料契約.md` | RES-005 原型資料契約，供 UI 原型使用（已歸檔） |
| `prototype/validate_artists.py`、`prototype/validation-result.md` | RES-005 原型驗證腳本及結果：116 項檢查全部通過（已歸檔） |
| `共用資料模型補正.md` | RES-005 共用資料模型補正：Event 用 artist_id、Spots 獨立地點、How to Meet 多階段（已歸檔） |
| `CHASING-RES-005-回報.md` | RES-005 合併回報一份（已歸檔） |
| `chasing-app/` | 獨立 clone 的倉庫工作副本（唯讀使用，未修改、未推送） |

## 摘要

| 任務 | 對象 | 結論 |
|---|---|---|
| RES-001 | Concert Radar | 參考，不建議採用——抄 ingest 模式，不 fork 整站；它本身停更逾 7 週、無亞洲覆蓋、技術棧與 CHASING 不相容 |
| RES-002 | MusicBrainz | 建議採用，限縮為 MBID 身份識別與外部 ID 映射；IVE 團體與 6 名成員 MBID 已實查 |
| RES-003 | Wikidata | 建議採用，限縮為 Q 號身份識別中樞＋外部 ID 映射；本輪額外以 `wbgetentities` 驗出 IVE 雙 MBID 的真相（另一組為 REI & LIZ 小分隊） |
| RES-004 | KpopAPI（Anish-M-code） | 不建議採用；公開證據無法確認該專案存在 |

## 後續整合建議（摘要，詳見 `整合建議.md`）

1. **P0**：~~以 MusicBrainz MBID 為主、Wikidata Q 號為輔，建立 IVE＋6 成員的藝人對照表快照（`data/artists.json`），每月／每季 Actions 同步一次；行程事實仍以 Berriz 等官方來源為準。~~【RES-005 取代：改為方案 B——CHASING 自有 `artist_id` 為內部主鍵，MBID、QID 只作外部映射；RES-005 已完成七筆原型 `prototype/artists.json`，見 `CHASING-RES-005-回報.md`。行程事實仍以 Berriz 等官方來源為準不變。】
2. **P1**：核對 Ticketmaster 官方條款原文後，考慮在 `fetch-events.mjs` 加第 8 個來源專補歐美巡演場；參考 Concert Radar 的 ingest 模式（`first_seen_at`、新演出標示、健康檢查），不引入其整套技術棧。【RES-005 補充：條款原文已核對（E2），第 10 條對定時批量抓取保留限流／封鎖之權，不建議直接沿用每小時定時抓取；申請 key 前須先覆核。】
3. **P2**：實測 Kuromi API 的 IVE 回應；評估 Kpopping Developer Pack 的授權與會員成本。【RES-005 補充：Kuromi 已部分實測（E3），`/group/ive` 兩輪逾時、授權未驗證，不得列為資料模型依賴。】
4. **不採用**：KpopAPI（無法驗證存在）、Concert Radar 整站 fork。
5. **MVP 預估**：約 2–4 天人工，$0 新增費用（API、Actions、託管皆免費額度內），不新增伺服器與付費服務。
6. **待批准事項**：本整合建議本身；是否申請 Ticketmaster key；~~是否建立 `research/data-sources` 分支或推送研究文件（須先提交決策卡，本輪不自行建立或推送）。~~【已完成：`research/data-sources` 分支已建立，六份文件已於 b09b042 歸檔；四份補充文件及 RES-005 成果已於 RES-005 一併歸檔。是否申請 Ticketmaster key、MVP P0 是否立項，仍待決定。】

## 區分說明（按補充協作規則）

- **已驗證事實**：附原始來源連結與核查日期 2026-12-03 的結論，例如 MBID／Q 號實查值、Ticketmaster 限流、Wikidata CC0。
- **技術推論**：標明「推論／建議」的內容，例如雙主鍵方案、共用資料模型、三層來源策略，尚未批准、尚未實作。
- **候選方案**：整合優先級表中的 P0–P2 項，需批准後才執行。
- **待確認事項**：各報告末尾與 `整合建議.md` 單列的項目，例如 Ticketmaster 條款原文、Kuromi API 的 IVE 實測回應。【RES-005 更新：其中「其餘 5 名成員 Q 號逐條對照」已由 E1 解決；Ticketmaster 條款原文、Kuromi IVE 實測已由 E2／E3 部分完成，見 `CHASING-RES-005-回報.md`。】

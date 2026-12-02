# RES-004：KpopAPI 核查報告

- **核查對象**：KpopAPI，https://github.com/Anish-M-code/KpopAPI
- **核查日期**：2026-12-03
- **核查方法**：公開網頁搜尋（browser.search）＋頁面抓取（browser.open）。目標倉庫頁抓取失敗，詳見第 2 點。
- **結論**：**不建議採用。查不到這個專案的公開存在證據。**

## 核心先行結論

**查不到這個專案的公開存在證據。** 以 `"Anish-M-code/KpopAPI"`、`"Anish-M-code" KpopAPI`、 `site github.com Anish-M-code KpopAPI` 等多組精確搜尋，均無任何命中目標倉庫的結果；直接抓取目標 URL 亦回報「not found」。因此以下第 1、3、4、5 點關於「該專案本身」的內容，**全部是「查不到」，不是「沒有」**——不能排除它曾存在、私有、改名或網址有誤，但以 2026-12-03 公開可查的證據，無法確認它存在、更無法確認其功能。

搜尋時反覆出現的另一個同名專案 `chrischriscris/kpopapi` 是**不同作者、不同專案**，以下會明確標示，絕不把它的資料套用到 Anish 的專案上。

## 1. 實際功能與架構

**目標專案查不到，無法確認語言、框架、端點與資料來源。**

- 目標 `Anish-M-code/KpopAPI`：精確搜尋零命中，倉庫頁抓取失敗，無 README、無程式碼、無端點可核查。
  - 來源：https://github.com/Anish-M-code/KpopAPI
- 作者 `Anish-M-code` 本人帳號確實存在，簡介自述為印度軟體工程師，興趣是電腦安全、AI 與軟體開發，程式經驗為 Python、C、C++、SQL。
  - 來源：https://github.com/Anish-M-code
- **易混淆專案（非目標，僅供對照）：** `chrischriscris/kpopapi` 據 DeepWiki 摘要，是 Go + Echo + PostgreSQL（PGX）+ Tailwind + HTMX 的偶像圖片瀏覽網站，背景用 Gocron 排程、Colly 抓取 KPopping.com 的圖片與 metadata，路由包括 `/`、`/idols/random`、`/idols`、`/admin`、`/fetch-new-images`。這是**圖片瀏覽器，不是藝人身份／團體成員資料 API**，且與 CHASING 需要的「身份識別＋團體／成員資料模型」不對口。
  - 來源：https://deepwiki.com/chrischriscris/kpopapi

## 2. 最近維護狀態

**目標專案查不到任何 commit、發版、issue 或 PR 紀錄，無法判斷是否活躍；作者帳號本身存在，但其置頂專案與 K-pop 無關。**

- 目標倉庫頁抓取失敗（not found），搜尋亦無 commit／release／issue 紀錄可引。
  - 來源：https://github.com/Anish-M-code/KpopAPI
- 作者主頁置頂 6 項全是安全／工具類專案：AntiCensorship Tool（C++）、URL 混淆工具（Python）、Secret sharing Tool（Python）、Metadata Remover（Python）、PQcrypt 等，**無任何 KpopAPI 置頂**。
  - 來源：https://github.com/Anish-M-code
- 易混淆專案 `chrischriscris/kpopapi` 的 DeepWiki 頁發佈於 2025-05-09，搜尋快取顯示最後更新約 572 天前，**不能據此推斷它至今仍活躍**，且同樣與目標無關。

## 3. License 及資料使用條款

**目標專案查不到，License 與資料條款均未知。**

- 無倉庫、無 LICENSE 檔、無條款頁可核查，故不能假設為 MIT／Apache／CC 等任何授權。
- 若日後有人提供該專案連結，必須先在倉庫內親見 LICENSE 檔與資料來源聲明，才能評估商用／再散佈；在此之前一律視為「授權不明，不可採用」。

## 4. API、資料欄位、費用及限流

**目標專案查不到，端點列表、欄位、是否需 key、費用、限流全部未知。**

- 無端點、無 OpenAPI／README、無託管服務位址可核查。
- 易混淆專案 `chrischriscris/kpopapi` 的已知路由（見第 1 點）是 HTMX 頁面端點而非 JSON 資料 API，且需自架 PostgreSQL，不可直接當作目標專案的端點清單。

## 5. K-pop 資料覆蓋與準確性

**目標專案查不到覆蓋數字，也無法以 IVE 實測；不要採信任何未附來源的團體／藝人數量。**

- 查核方法：精確搜尋目標倉庫＋作者主頁＋通用搜尋均無資料集或 API 回應可供查詢；無可呼叫的端點，故**無法執行 IVE 查詢**，結果為「未驗證」，不是「查得到」也不是「查不到 IVE」。
- 作為對照，IVE 本身在公開資料源中確實存在（例如 Kprofiles 列出 IVE 為 6 人女團，成員 An Yujin、Gaeul、Rei、Jang Wonyoung、Liz、Leeseo），但這只證明 IVE 資料在別處找得到，不證明目標專案有 IVE。
  - 來源：https://kprofiles.com/ive-members-profile/
- 另一個公開 K-pop 資料站 Kpopping 的偶像總覽頁亦列出 `An Yujin(IVE)`，同樣僅能作為替代源的覆蓋線索。
  - 來源：https://kpopping.com/idols

## 6. 與 CHASING 現有架構的相容性

**目標專案查不到，故無法確認能否在 GitHub Actions 呼叫、是否需自架伺服器。**

- CHASING 現況：靜態站＋GitHub Actions 自動抓取。若目標是「公開託管的 JSON API」，理論上 Actions 可在建置時呼叫並寫入靜態 JSON；若只是「需自架的原始碼」，則與靜態站架構不相容，需另架伺服器／資料庫，增加維護與成本。
- 但目標專案連「是託管 API 還是自架原始碼」都查不到，因此**相容性無法評估**，不能假設它能直接接進 Actions。
- 易混淆專案 `chrischriscris/kpopapi` 若作參考：它需 Go 伺服器＋PostgreSQL＋排程抓取，與 CHASING 靜態站＋Actions 模式**不相容**，需自架後端。

## 7. 可直接採用、參考或不建議使用的部分

- 可直接採用：無（查不到專案）。
- 可參考：無（連架構與資料模型都查不到；易混淆的 Go 圖片站架構亦與 CHASING 需求不對口，僅能作為「不要把圖片瀏覽器誤當身份資料 API」的反例）。
- 不建議使用：整個目標專案——在未提供可驗證的倉庫連結、README、LICENSE 與 IVE 實測回應之前，不應列入 Radar／How to Meet／Spots 的資料模型依賴。

## 8. 安全、法律及維護風險

**風險等級為最高的一類——「無法驗證的存在性風險」，其次才是授權與維護風險。**

- **存在性／供應鏈風險：** 連結打不開、搜尋零命中，若 CHASING 依此立項，隨時可能發現依賴根本不存在或已被刪除／改名。
- **授權風險：** License 與資料來源授權均未知；K-pop 偶像照片、簡介等資料多來自第三方抓取，若無明確授權，商用與再散佈皆有法律風險。
- **維護風險：** 無 commit／issue／作者維護證據；作者主頁顯示其主攻方向為安全工具而非 K-pop 資料，即使專案曾存在，也無證據顯示會長期維護。
- **準確性風險：** 無 IVE 實測、無更新頻率、無資料新舊可核查，不能用於需要正確身份識別的 Radar／How to Meet。

## 9. 是否存在更好的替代方案

**有，且均有可驗證的公開說明，簡述如下（均非目標專案）。**

- **Kpopping Developer Pack（最接近 CHASING 需求的結構化資料集）：** 2026-12 版為兩個 SQLite 資料庫，含 artists、groups、albums、tracks 及 2,031,261 個 Kpics 圖片 URL，每月發新版，每位藝人／團體／發行／曲目有永久公開 ID，可本地查詢、適合 Actions 在建置時下載快照後轉靜態 JSON。但**非開源／非 CC 授權**，需有效 Kpopping+ 會員才能下載與使用，Core 資料授權明確寫明「不是開源、CC 或公有領域」，使用前須接受其條款，費用即會員費（本頁未列出具體金額，查不到就不寫）。
  - 來源：https://kpopping.com/devs ；https://kpopping.com/help/kpopping-plus-data-license
- **Kuromi K-pop API（開放資料聚合的免費 JSON API）：** Base URL `https://api.kuromi.foo/api/kpop`，端點包括 `GET /group/:name`、`GET /idol/:idol`、`GET /photos/:artist`、`GET /discography/:artist`、`GET /album/:album`、`GET /cover/:album`、`GET /categories`、`GET /category/:id`、`GET /search?q=`、`GET /health`；資料來自 MusicBrainz＋Wikidata＋Wikimedia Commons，照片附授權與作者，全部回應允許任意來源 CORS。頁面說明 MusicBrainz 限速為每秒 1 次、未快取呼叫會刻意變慢，快取 1–24 小時不等；頁面**未提及需 key 或收費**，故此處不寫「免費保證」，只寫「頁面未提及 key／收費」。本次嘗試即時查詢 `/api/kpop/group/ive` 時抓取逾時，結果未知，未重試，故**IVE 在此 API 的實際回應仍未驗證**，需上層以可開瀏覽器的代理另行實測。
  - 來源：https://api.kuromi.foo/
- **Wikidata＋MusicBrainz（最穩的身份識別基底）：** Wikidata 為 CC0，MusicBrainz 核心資料為公有領域，可用 SPARQL（`https://query.wikidata.org/sparql`）與 MusicBrainz WS/2 查藝人、成員關係（Wikidata P527）、外部 ID（MusicBrainz P434），適合作為 CHASING 自建 `artist_id／group_id` 對照表的權威鍵，不適合直接當行程資料。注意 Wikidata 亦載明不保證第三方匯入資料的版權狀態。

## 總評

**不建議採用。** 理由：以 2026-12-03 公開可查的證據，`Anish-M-code/KpopAPI` 連是否存在都無法確認——倉庫頁抓取為 not found、多組精確搜尋零命中、作者主頁亦無此專案——因此其功能、License、端點、欄位、費用、覆蓋與維護狀態全部無從核實；CHASING 若以它作為 Radar／How to Meet／Spots 共用的身份資料基底，等於把核心模型押在一個無法驗證的依賴上。建議改走第 9 點的可驗證路線：先以 Wikidata＋MusicBrainz 建立 IVE 六人的穩定 ID 對照表，再評估 Kpopping Developer Pack（SQLite 快照，適合 Actions 建置時轉靜態 JSON，但需 Kpopping+ 會員與授權合規）或實測 Kuromi API 的 IVE 回應；目標專案只有在提供可開啟的倉庫、README、LICENSE 與 IVE 實測回應後，才值得重新核查。

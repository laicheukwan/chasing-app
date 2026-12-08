# R02-ERRATA — SRC-MULTI-ARTIST R02 四項補正

- 任務：CHASING-SRC-MULTI-ARTIST R02-ERRATA
- 任務 ID：CHASING-SRC-R02-ERRATA
- 研究日期：2026-12-09
- 狀態：RESEARCHED / PENDING REVIEW（本 Errata 自報完成，不等於 PM 驗收通過）
- 基線 Repo：`laicheukwan/chasing-app`，分支 `research/data-sources`
- R02 固定提交：`50b5dffded2a4753d4e83b9c4c97d26c010168a8`
- R02 父提交：`e84bb08944dadbcf7b5089245be4ae6f373dd4f0`
- R01 固定提交：`e84bb08944dadbcf7b5089245be4ae6f373dd4f0`

## 0. 說明與範圍

本文件為獨立 Errata，僅補正 R02 的四項內容（PM 獨立驗收 2026-12-09 00:16+08 判定：GitHub 交付 PASS；文件內容 PARTIAL；正式採集 NO-GO）。

- R01 四份原件及 R02 六份原件均為不可覆蓋的歷史固定版本；本文件不修改、不覆寫其中任何一檔，僅以獨立新增文件補充 supersede 其中已過期或錯誤的陳述。
- 本輪未新增研究來源、未發 API 請求、未使用 API key、未進行真實採集、未探測受限制端點、未觸發 GitHub Actions、未部署、未付費、未修改程式、Source Registry、Schema、Migration、正式採集器或 workflow。
- 未驗證事項一律標示 UNVERIFIED，不得以推論填補。

## 1. 補正一：JYP Schedule 事件級 ID 證據（R02-02）

### 1.1 R02 原陳述（需修正之處）

R02 SRC-A §3.3.1（固定提交 `50b5dffd` 內 `docs/research/2026-12-08-R02/SRC-A-官方來源.md` L282）寫道：

> 「Schedule 月份以圖片承載，無事件級 ID。……R02 另核查同一 JYP 模板的 Stray Kids Mobile Schedule（`https://straykids.jype.com/Mobile/Schedule`，2026-12-08）：文字提取僅得月曆骨架與圖例，無事件標題／時間／連結／ID，與 TWICE 頁一致；可觀察層無事件級穩定 ID。」

主回報（同目錄 `CHASING-多藝人活動來源研究-回報.md` L61／L122）亦沿用「Schedule 無事件級 ID」的絕對表述。

### 1.2 修正：證據分層

R02 的核查僅及於**可觀察頁面層**（文字提取／可讀輸出），未及於**底層 HTML／資料層**。兩層必須分開描述：

**（a）可觀察頁面層（已驗證，維持不變）**

- TWICE 官網 Schedule 頁（`https://twice.jype.com/schedule`）：可讀輸出僅呈現 2026 年 12 月月曆骨架（SUN–SAT）、圖例 T（ETC）／E（Event）／A（Anniversary）／R（Release）／S（Show）、月份切換、「14 THURSDAY」字樣、同一張行程圖片（`d1meds70430yck.cloudfront.net`，檔名含 2026/11/20 時間戳）。未提取到任何具體事件標題／時間／連結／ID。
- Stray Kids Mobile Schedule 頁（同一 JYP 模板，`https://straykids.jype.com/Mobile/Schedule`，2026-12-08 核查）：文字提取僅得月曆骨架與圖例，無事件標題／時間／連結／ID，與 TWICE 頁一致。
- Notice 頁：編號 1440／1441 可見，並已於 2026-12-08 以官方 Notice 列表頁（`twice.jype.com/notice?PgIndex=2`）獨立再驗一致（1441〈TWICE 11TH ANNIVERSARY POP-UP STORE〉2026-10-07；1440 同標題 2026-10-05）。Notice 的 `NoticeNumber` 為 Notice 公告的穩定編號，附穩定 URL slug（`notice/<slug>?NoticeNumber=<n>`），此點維持 VERIFIED。

**（b）底層 HTML／資料層（UNVERIFIED）**

- R02 未執行底層 HTML 原始碼或資料欄位核查：未檢視頁面原始碼、未檢查內嵌 JSON／資料欄位、未確認事件是否由 JS 或內部端點載入。
- 依既有記錄（SRC-A §3.3.1），`twice.jype.com` 的 robots.txt 明確禁止 `/api/` 與 `/_next/`；該等內部端點不得作為採集入口，本輪亦未探測。
- 因此，「Schedule 無事件級 ID」作為**底層不存在**的主張**撤回**。正確表述為：**可觀察層未顯示事件級 ID；底層原生事件 ID 是否存在，UNVERIFIED。**
- 「行程內容疑似由圖片或 JS 呈現」仍為**推論，未驗證**，維持原狀，不得升級為事實。

### 1.3 政策不變

- Schedule 的 `source_record_id` 在取得合規且可核實證據前**保持 null**（保守策略，維持不變）。
- 日期不得充當 `source_record_id`（維持不變）。
- 衍生去重指紋與原生來源 ID 必須分開描述，不得混為一欄（維持不變）。

## 2. 補正二：DECISIONS.md 引用（R02-04）

### 2.1 核對方法

以固定提交 `e84bb08944dadbcf7b5089245be4ae6f373dd4f0` 的原始 Blob 親自重讀（非照抄 PM 數字）：

- Blob SHA-1：`fa730d206009d3d763c9a7b7f6ad9d94506eebf6`
- SHA-256：`200847eac53fd4f7da8ea44f4a9bef40c1b24e7540d5a6076776e5ee0fbcc133`
- Byte size：53,175 bytes
- 行數：**493 行**（`wc -l`＝493、`awk NR`＝493、Python `splitlines`＝493，三種方法一致；檔案以單一換行符結尾，無 CRLF）
- 同一 Blob 在 R02 固定提交 `50b5dffd` 內亦為 `fa730d20`，未變動。

### 2.2 R02 錯誤引用對照表

| R02 原陳述 | 位置 | 判定 |
| --- | --- | --- |
| 全文 916 行 | R02-CHANGES.md L134／L157／L172／L385／L406；R02-MANIFEST.md L49；SRC-C L45／L385 | **錯誤**。實測 493 行。 |
| D84–D112 位於 L842–L916 | 同上 | **錯誤**。實測位於 L456–L491（見 §2.3）。 |
| D11 相關原文位於 L574／L597／L676／L913 | R02-CHANGES.md L138／L162／L388；R02-MANIFEST.md L49；SRC-C L47 | **錯誤**。該檔案實際僅 493 行，L574／L597／L676／L913 均**超出檔案總行數**，為無效引用。 |
| L597「HQ-PM-D11 繼續凍結，F-14 正式身份契約不得實作」 | R02-CHANGES.md L138 | 引文內容屬實，但行號錯誤。該句實際位於 **L311**（見 §2.4）。 |
| L676「HQ-PM-D11：V0.2 採 A 過渡……」 | R02-CHANGES.md L138 | 引文內容屬實，但行號錯誤。該句實際位於 **L358**。 |
| L913「D11 正式契約凍結」 | R02-CHANGES.md L138／L388 | 引文內容屬實，但行號錯誤。「D11 正式契約凍結」實際出現於 **L440、L453、L493**（三處）。 |
| L574「F-14 結構化欄位或前綴選擇（HQ-PM-D11）尚未批准」 | R02-CHANGES.md L138 | 引文內容屬實，但行號錯誤。該句實際位於 **L298**。 |

### 2.3 D84–D112 實際位置（親自核對）

- L456：標題 `## HQ-PM-D84 至 D103（2026-12-05，APPROVED）`
- L458–L477：HQ-PM-D84 至 D103 逐項（D84 L458、D85 L459、D86 L460、D87 L461、D88 L462、D89 L463、D90 L464、D91 L465、D92 L466、D93 L467、D94 L468、D95 L469、D96 L470、D97 L471、D98 L472、D99 L473、D100 L474、D101 L475、D102 L476、D103 L477）
- L478–L480：空行／分隔
- L481：標題 `## HQ-PM-D104 至 D112｜Foundation Sprint 01（2026-12-06，APPROVED）`
- L483–L491：HQ-PM-D104 至 D112 逐項（D104 L483、D105 L484、D106 L485、D107 L486、D108 L487、D109 L488、D110 L489、D111 L490、D112 L491）
- L492：空行；L493：結尾段落（含 D11 凍結重申，見 §2.4）
- **結論：D84–D112  spans L456–L491，此點與 PM 驗收一致。**

### 2.4 D11 全部引用逐項核對（親自核對）

下列為固定 Blob 內所有與 D11 相關的實質引用（不含 D110／D111／D112，其為不同決策編號）：

| 行號 | 內容要點 |
| --- | --- |
| L298 | F-14 結構化欄位或前綴選擇（HQ-PM-D11）尚未批准 |
| L311 | HQ-PM-D11 繼續凍結，F-14 正式身份契約不得實作 |
| L319 | D11 繼續凍結；D12 不變 |
| L332 | D11 及其他未批准參數繼續凍結，D12、D21 維持 |
| L347 | D11 及其他未批准參數凍結，D12 維持 |
| L350 | 標題：HQ-PM-D32 至 D37 及 D11 方向確認（2026-12-04，APPROVED） |
| L358 | HQ-PM-D11：V0.2 採 A 過渡，保留現有 evt:／standalone:；V0.3 以 C 結構化欄位為方向，正式契約另審 |
| L376 | 其他未批准參數及 D11 正式契約實作仍凍結 |
| L387 | D11 正式契約實作及其他未批准事項仍凍結 |
| L440 | D11 正式契約仍凍結 |
| L453 | D11 正式契約凍結 |
| L493 | D11 正式契約凍結，D26 不擴大 Berriz 存取 |

PM 驗收所指「D11 關鍵內容位於 L298、L311、L358、L493 等」，經本輪逐項核對**屬實**（L298、L311、L358、L493 皆為 D11 關鍵句所在行）。

### 2.5 行數 493 與 494 的差異（公開記錄）

- PM 驗收記載「全文實際為 494 行」。
- 本輪以三種獨立方法對固定 Blob（`fa730d20`，53,175 bytes）重算，結果皆為 **493 行**。
- 兩者相差 1 行，原因未明（可能為計數方法差異，例如檢視器將結尾空行計為一行）。本 Errata 採用親自驗證的 493 行，並將此 1 行差異**公開記錄為待 PM  reconciliation 的未決項**，不自行猜測或修補。
- 無論 493 或 494，R02 的「916 行」及「L842–L916」均為錯誤，修正結論不受此差異影響。

## 3. 補正三：GitHub 403 根因（R02-04／Berriz R02 A2）

### 3.1 觀察紀錄（保留，屬實）

- Berriz R02 A2 核查期間，未認證 GitHub API 四次嘗試皆返回 403 rate-limit；重置窗口後重試仍為 403；`gh` 未登入；連 runs 列表亦無法取回。該核查項本身標為 UNVERIFIED（U-A2-01～U-A2-06）。
- 403 回應本身**不能證明 repo 私有**。`laicheukwan/chasing-app` 為公開 repo，此點已由固定提交 `e84bb089` 的 DECISIONS.md 經 `raw.githubusercontent.com` 免登入直接讀取成功所證實。

### 3.2 R02 錯誤陳述（修正）

R02 多處將「共享 NAT IP 額度耗盡」寫成已證實的根因，例如：

- R02-CHANGES.md L135：「R01 所稱『未認證存取回 403』實為未認證 GitHub API 的限流回應（共享 NAT IP 額度耗盡，Berriz R02 A2 已證），不是 repo 私有信號。」
- R02-CHANGES.md L157：「403 真因（未認證 API 限流）」
- R02-CHANGES.md L385、SRC-C L45／L385：「403 實為未認證 API 限流，非私有信號」並以「共享 NAT IP 額度耗盡」作原因。

### 3.3 修正後表述

- **觀察層（VERIFIED）**：未認證 GitHub API 返回 403 rate-limit 回應（四次嘗試＋重置窗口後重試）。
- **假說層（UNVERIFIED）**：「共享 NAT IP 額度耗盡」僅為**未驗證假說**，不得寫成已證實根因。精確限流根因仍未獨立核實。
- **推論禁令**：403 回應本身不可用來推斷 repo 私有，亦不可用來推斷任何特定限流根因。

## 4. 補正四：Post-push 狀態補記（Supersede 原 Manifest）

### 4.1 R02 推送事實

- R02 已推送至 `research/data-sources`，固定提交：`50b5dffded2a4753d4e83b9c4c97d26c010168a8`
- 父提交：`e84bb08944dadbcf7b5089245be4ae6f373dd4f0`（R01 固定提交）
- 提交訊息：`docs: SRC-MULTI-ARTIST R02 — four corrections (Ticketmaster field mapping, JYP Schedule IDs, aespa postponement evidence, SRC-C U-1 access description)`
- Diff：6 檔新增、0 刪除，全部位於 `docs/research/2026-12-08-R02/`；R01 目錄 `docs/research/2026-12-08/` 未動
- 六檔讀回驗證 6/6 一致（PM 獨立讀回，逐檔重新計算 UTF-8 byte size 與 SHA-256，並比對 Git Blob SHA-1；InstaBox 推送後亦以 connector 逐檔讀回核對 6/6 一致）
- main HEAD 未變：`02356af32215b9d7fb4b1cf1408dc3fa7632033c`
- R01→R02 比較：1 commit ahead、0 behind；`research/data-sources` 與 main 保持隔離，不合併

### 4.2 六檔讀回驗證表（本輪自固定提交重算）

| 檔案 | Byte size | SHA-256 | Git Blob SHA-1 |
| --- | --- | --- | --- |
| CHASING-多藝人活動來源研究-回報.md | 25,723 | `4df96c76a3f328a23e6fe5481dc9ca3a3a4ac3a48034e591829e42d82eb2c1d2` | `227b2ac8b97a9f3bde81bb515990296c6b8136f8` |
| SRC-A-官方來源.md | 76,672 | `16e3cbd36539690b8c45391fab608415e342ada6016daa3f410fc8d4df2fa725` | `6a5cd2f756d12d23cf20d1566dfa2ec408d6c129` |
| SRC-B-聚合身份來源.md | 42,383 | `caf759c97e77d1545bac322cb71868784117c0968dbdafbe41dbd7f0324cca60` | `e98c382c5ab604e32b8e491fb9d67ca67ba7359b` |
| SRC-C-採集工具評估.md | 58,055 | `4192d27f6e022aeb6bcb80cb5ceab7250cb2ae0979e9c50e8f5ca3b720acf712` | `5b0bea7c8358440e5df545eff17917e067d23d26` |
| R02-CHANGES.md | 53,701 | `6d2920b3b16a6d413aa132332109334796c48f0d73fef2ea9e12a068623e6469` | `e39ee8454c643cb2fc7e82bac4073b9e70e220b6` |
| R02-MANIFEST.md | 6,194 | `ee56943be969e9b55a9f9951e8b31ac1e630360b40a86f4686b14c366c565515` | `c766f708d42f019be88685ff8e6412445d556c37` |

### 4.3 原 Manifest 狀態說明（Supersede，不修改原檔）

- 固定提交內 `R02-MANIFEST.md` L11「推送狀態：**未推送**」及 L71「待推送的 R02 目錄內容」，為**定版當時的推送前歷史狀態**（檔案凍結時尚未推送）。
- 現由本 Errata 補充 supersede：R02 **已推送**（見 §4.1）。原 Manifest 不修改、不覆寫，歷史狀態保留。

## 5. 本 Errata 文件資訊

- 路徑：`docs/research/2026-12-09-R02-ERRATA/R02-ERRATA.md`
- 固定分支／提交：待推送後補（見回報檔）
- 正式採集：NO-GO，維持不變
- Berriz D26 維持；Weverse／FANS 自動化限制維持；DATA-04 維持 BLOCKED

# CHASING｜SRC-VALIDATION R01-C 回報

- 任務 ID：CHASING-SRC-VALIDATION-R01-C
- 研究日期：2026-12-09
- 研究分支：research/data-sources
- 研究基線：`8af71842e0cfb033ae49a827c43d6631a139db35`（R01-A 固定提交）
- 狀態：RESEARCHED / PENDING REVIEW（自報完成，不等於 PM 驗收通過）
- 推送狀態：**未推送**（見 §6；4 檔已備妥於研究目錄 staging 區，待批准後以 push-files 路線推送）
- 授權：創始人已批准歷史證據核查；依 D72 既有認證唯讀授權執行

## 結論（先行）

| # | 核查問題 | 判定 |
|---|---|---|
| Q1 | auto-berriz-2884 是否實際被抓取並進入候選列表 | **VERIFIED** |
| Q2 | 是否因 tokenClash 合併至 ive-pubg-1202 | **SUPPORTED（強支持，非 100% 證明）** |
| Q3 | 是否存在來源未返回、抓取失敗或其他解釋 | **UNVERIFIED（決策性日誌無法取得）** |
| Q4 | SV-04-P01、SV-06-P01 的預期結果是否有充分證據支持 | **SUPPORTED（可作離線驗證使用；機制歸屬殘留一項 UNVERIFIED 替代假設，夾具已如實載明，無須修改夾具）** |

五個歷史提交全部遠端驗證存在，SHA／訊息／日期與既有研究一致；`92b852c`／`47a5a25` 的 `data/events.json` 及 `4b935be`／`92b852c` 的 `scripts/fetch-events.mjs` 內容以 SHA 定址物件重驗一致；R01-A 兩份關鍵夾具（SV-04、SV-06）自固定提交 `8af71842` 讀回重算 SHA-256，與 R01-A Manifest 一致。

決策性 Actions 日誌（run #19，Run ID `46482150222`）本輪無法取得：本機 `gh` 未登入、GitHub connector 工具目錄無 workflow／log 工具、未認證 REST API 核心額度耗盡（`remaining 0`）。依任務要求標記 UNVERIFIED，不繞過、不重試、不猜測。方法學界限：即使取得該日誌，其「Berriz 公告候選數量」行亦只能在候選數為 0 時證偽合併解釋；候選數 ≥1 時仍無法證明 2884 本人在候選內（日誌無逐筆標題）。

**重要糾正**：`47a5a25` 對應的運行是 run #19（`46482150222`），不是 run #20。runs 表的 head SHA 是運行開始時分支的 head；產出提交見於下一 run 的 head SHA。見 §2。

## 1. 五個歷史提交核查

全部五個提交均以 GitHub connector `list_commits`（sha 篩選）遠端驗證，SHA／訊息／日期與既有研究一致；其中四個另以本機 SHA 定址 git 物件覆核內容（見 §4）。

| # | 短 SHA | 完整 SHA | 日期（UTC） | 訊息 | 角色 |
|---|---|---|---|---|---|
| 1 | `92b852c` | `92b852c0a61f0447d81df507760da406c9e8fdbb` | 2026-11-30T16:08:28Z | `chore: 更新共享行程 2026-11-30T16:08:28Z` | 合併前資料（`4b935be` 的父提交） |
| 2 | `4b935be` | `4b935be9c9719c68c247ebf0a2fbf63ba71216c2` | 2026-11-30T17:55:06Z | `Berriz 日历接入自动抓取（第 7 个来源，KST 日期换算）` | tokenClash 引入版本 |
| 3 | `47a5a25` | `47a5a25ae519456ed50f6e60eb09086c66a998aa` | 2026-11-30T18:14:59Z | `chore: 更新共享行程 2026-11-30T18:14:59Z` | 合併後資料 |
| 4 | `8af71842` | `8af71842e0cfb033ae49a827c43d6631a139db35` | 2026-12-08T17:35:54Z | `docs: SRC-VALIDATION R01-A — offline validation fixtures SV-01..SV-06 + expected matrix [skip ci]` | R01-A 固定測試夾具；本輪研究基線，亦為遠端 `research/data-sources` 現 HEAD |
| 5 | `f060a572` | `f060a5729a21463e0cccd4eef8bce9eed018d639` | 2026-12-06T12:20:58Z | `research: deliver the verified DATA-03 candidate [skip ci]` | DATA-03 工程基線 |

補充核對：

- `4b935be` 的父提交確為 `92b852c0a61f0447d81df507760da406c9e8fdbb`（本機 `git log` 覆核）。
- `8af71842` 的父提交確為 `381431421be29d197f67ab52f4860266209ce39b`（R02-ERRATA 固定提交；遠端 `list_commits` 祖先鏈覆核，鏈上另含 `50b5dffd`、`e84bb089`、`f060a572`，與既有紀錄一致）。
- `f060a572` 的父提交為 `98d0391f2b583810cb76a33904a9bda47447ba85`（D84–D112 同步提交）；該提交共 16 檔、871 行新增，內容為 DATA-02／03 離線交付（`scripts/data03/` fixture-adapters、git-publisher、offline-delivery 等）及 `docs/research/2026-12-05/DATA-02-R02-DATA-03-offline.md`。本機 `git show --stat` 覆核。
- 時區說明：`4b935be` 遠端日期為 `2026-11-30T17:55:06Z`，即 R-BERRIZ-02 所載 `2026-12-01 01:55:06 +0800`；`92b852c` 為 `2026-11-30T16:08:28Z`，即 `2026-12-01 00:08:28 +0800`。一致。

## 2. 提交 ↔ Actions 運行對應（R01 運行表轉載＋時序覆核）

來源：R-BERRIZ-01 §2 運行總表（2026-12-04 約 11:01 UTC 以未認證 REST API 取回，29 次運行）。**本輪未能重新取回 runs 列表（見 §5），故下表為 R01 歷史證據轉載，非本輪重新核實**；但提交時間戳與運行開始時間的時序關係本輪已獨立覆核（見下表末欄），無矛盾。

| 提交 | 產生運行 | Run ID | 開始（UTC） | 觸發 | 結論 | 時序覆核 |
|---|---|---|---|---|---|---|
| `92b852c` | run #18 | `46458362083` | 2026-11-30T16:08:17Z | workflow_dispatch | success | 提交時間 16:08:28Z = 運行開始後 11 秒，符合中位數約 16 秒運行耗時 |
| `47a5a25` | run #19 | `46482150222` | 2026-11-30T18:14:46Z | workflow_dispatch | success | 提交時間 18:14:59Z = 運行開始後 13 秒 |
| （下一提交 `fa7465d`） | run #20 | `46482251946` | 2026-11-30T18:15:18Z | workflow_dispatch | success | 其 head SHA 為 `47a5a25`，即 run #19 的產出提交 |

**糾正說明**：runs 表的 head SHA 是運行開始時分支的 head，不是該運行產出的提交。`47a5a25` 是 run #19 的產出提交（run #19 開始於 18:14:46Z，提交產生於 18:14:59Z），而 run #20 的 head SHA 恰為 `47a5a25`。因此決策性日誌是 **run #19（`46482150222`）** 的日誌，不是 run #20。先前 R-BERRIZ-02 §5 item 4 所稱「查 `47a5a25` 對應的 Actions 運行日誌」，即指 run #19。

run #19 日誌中須找的關鍵行（`fetch-events.mjs` 的輸出格式，見 R-BERRIZ-02 §8.1 item 9）：

- `Berriz 公告：最新 N 條公告中新增 M 條候選。`
- `Berriz 日曆：新增 N 條候選。`

判定邏輯（見 §3 Q3）：公告候選數 M=0 ⇒ 合併解釋證偽，改判「公告源未返回」；M≥1 ⇒ 合併解釋加強，但仍不能證明 2884 本人在候選內。

## 3. 四項核查問題判定

### Q1｜auto-berriz-2884 是否實際被抓取並進入候選列表——VERIFIED

證據（本輪重驗，見 `R01-C-EVIDENCE.md` E-1）：

- `92b852c:data/events.json`（blob `0f60a69c0bf65906f61d9c7a1387d3f9fcd81401`，135,617 bytes）含 147 筆事件，其中唯一 Berriz 自動事件即 `auto-berriz-2884`（標題 `THE SQUAD | IVE 음원 발매 기념 리스닝 파티 및 팝업스토어 운영 안내`，日期 2026-12-02，`ticket_url` 為 `https://berriz.in/en/IVE/notice/`）。
- 該提交由 run #18 產生；run #18 的 head 為 `918d5d6`（Berriz 公告來源接入提交，`fetchBerrizNotices()`：取最新 10 條公告，標題／正文有明確行程日期才收，id 規則 `auto-berriz-<communityNoticeId>`）。
- 一筆自動事件能寫入 `data/events.json`，必要條件是它先被抓取、通過日期篩選進入候選列表、再通過 `dedupe()` 存活。日誌只能佐證，不能推翻此結論。

### Q2｜是否因 tokenClash 合併至 ive-pubg-1202——SUPPORTED（強支持，非 100% 證明）

支持證據（本輪重驗，見 `R01-C-EVIDENCE.md` E-2／E-3）：

1. **時點吻合**：`auto-berriz-2884` 在合併前最後一版 `92b852c` 仍在，於合併後首次版本 `47a5a25`（run #19 產出）消失；`4b935be`（tokenClash 引入）恰在兩者之間，且為其父提交。
2. **原版程式實測為 true**：R-BERRIZ-02 §6 以 `4b935be` 原版 `tokenClash` 程式碼直接執行，`tokenClash(ive-pubg-1202, auto-berriz-2884) = true`（公告 token 集僅 `{squad}`，交集佔較小一方 100%；類型詞組有交集 `{listening, popup}`）。本輪重驗引入事實：`4b935be:scripts/fetch-events.mjs` 含 `tokenClash` 定義（行 766）及 `dedupe()` 呼叫（行 804）；`92b852c` 版同檔含 0 次 `tokenClash`。
3. **倖存方兩版間未變**：`ive-pubg-1202`（標題 `PUBG THE SQUAD × IVE —〈Renegade〉听歌会 + 快闪店`，`ticket_url` 為 `https://www.seoulvibes.net/ive-the-squad-pubg-renegade/`）在 `92b852c` 與 `47a5a25` 兩版皆存在，本輪重驗標題與連結一致。
4. **同 run 對照組**：同一 run #19 產出的 `47a5a25` 中，日曆孿生條 `auto-berriz-cal-6b07a23690ffb213e402bf5d` 首次出現並存活（R-BERRIZ-02 實測其 `tokenClash` 為 false，類型詞組僅 `{release}` 無交集）。去重邏輯在該 run 確實運作，且按標題類型詞組區分命運——與合併解釋一致。

保留（為何不是 100% 證明）：不能排除 Q3 的替代假設（run #19 時公告源未返回 2884），須 run #19 日誌證偽，見 §5。該替代假設不影響 Q1（2884 曾被抓取）及 Q4 的輸出層面判定。

### Q3｜是否存在來源未返回、抓取失敗或其他解釋——UNVERIFIED

- **決策性證據缺失**：run #19（`46482150222`）的 job 日誌本輪無法取得（見 §5）。無該日誌，無法區分「公告源返回 2884 但被合併」與「公告源未返回 2884」。
- **無抓取失敗的跡象**：run #19 結論為 success；`fetchBerrizNotices()` 失敗時只記 `warn` 後跳過，不會導致 job 失敗（R-BERRIZ-02 §8.1／R01 §6.1 方法學限制沿用）。因此「job 成功」不能證明「Berriz 公告來源成功」，反之亦不能證明其失敗。抓取失敗假設無任何正面證據，亦無法排除。
- **其他解釋**：除上述兩種外，無其他已知的消失機制（`47a5a25` 與 `92b852c` 之間 `data/events.json` 的差異僅為自動事件層；人工條目未變）。「滑出最新 10 條」是「來源未返回」的具體子情形：2884 於 16:08Z 仍在最新 10 條內，至 18:14Z 是否滑出，須當期公告列表或日誌方能確認，兩者皆無。
- **方法學界限**：即使日後取得 run #19 日誌，判定亦有上限——日誌只記錄候選數量（`最新 N 條公告中新增 M 條候選`），不記錄被攔截候選的標題。M=0 可證偽合併解釋；M≥1 只能加強合併解釋，不能證明 2884 本人在候選內。完整逐筆還原另須當期 Berriz 公告原始內容（部分舊公告可能已無法取得），見 R-BERRIZ-02 §5。

### Q4｜SV-04-P01、SV-06-P01 的預期結果是否有充分證據支持——SUPPORTED

兩份夾具均自固定提交 `8af71842` 讀回重算 SHA-256，與 R01-A Manifest 一致（見 `R01-C-EVIDENCE.md` E-4／E-5）：

| 夾具 | 檔案 | 位元組 | SHA-256（讀回重算） | Blob SHA-1 |
|---|---|---|---|---|
| SV-04 | `sv-04-berriz-fixtures.json` | 7,229 | `2a256984ba061abb21d469ab39b371faaf94f640cc7b110d5efc50c4ed60a038` | `eeab249851ff5568d59c0d6e731e41aa513de14f` |
| SV-06 | `sv-06-event-fixtures.json` | 8,326 | `a59871ee8277ebdfe66d705625d1611bcbedaffd3b22574e3bf4bc4a204f3f6f` | `9f4dd0183a52df8e617cc2a61219197bffd5e74d` |

逐案判定：

- **SV-04-P01**（`auto-berriz-2884` 被 tokenClash 合併移除，歷史保留原 ID，倖存條不改標 Berriz 來源；預期 `disposition: merged_removed`，`merged_into: ive-pubg-1202`）：**SUPPORTED**。預期處置的三個可核查條件——合併移除（`47a5a25` 無此 id）、歷史保留原 ID（`92b852c` 含此 id）、倖存條非 Berriz 來源（`ticket_url` 為 seoulvibes.net，不得刪除）——皆有 git 產物為證。機制歸屬（合併 vs 來源未返回）殘留一項 UNVERIFIED 替代假設，但夾具本身已在 `expected.alternative_hypothesis` 明載該假設為 UNVERIFIED，誠實且完整，**無須修改夾具**。
- **SV-06-P01**（去重合併實例：`auto-berriz-2884` 併入 `ive-pubg-1202`，歷史保留舊 ID、不物理刪除）：**SUPPORTED**。四個預期條件——倖存方保留事件（兩版皆有 `ive-pubg-1202`）、被吸收 ID 保留於歷史／`merged_from`（git 歷史 `92b852c` 保留）、不物理刪除（歷史未改寫）、倖存方不改標 Berriz——皆可由 git 產物驗證。機制歸屬與 SV-04-P01 共用同一項 UNVERIFIED 替代假設，夾具 `source_evidence.note` 已註明「同 SV-04-P01」，**無須修改夾具**。
- 兩案皆可作 Codex Local 離線驗證使用；驗收時須理解：夾具驗證的是**處置輸出**（合併移除、歷史保留、不改標來源），不是**機制歸屬的 100% 證明**。若 PM 要求機制歸屬亦須結清，則須先取得 run #19 日誌（見 §5 待決策）。

## 4. 交付清單

推送內容位於研究目錄 `staging-R01-C/docs/research/2026-12-09-SRC-VALIDATION-R01-C/`：

| 檔案 | 說明 |
|---|---|
| `CHASING-SRC-VALIDATION-R01-C-回報.md`（本檔） | 主回報：結論、提交核查、運行對應、四項判定、交付與限制 |
| `R01-C-核查結果.md` | 判定明細：逐項證據鏈、判定理由、殘留缺口 |
| `R01-C-EVIDENCE.md` | 原始證據：指令輸出原文、API 回應、Blob SHA、Run ID |
| `R01-C-MANIFEST.md` | 檔案清單、位元組數、SHA-256 |

檔案大小與 SHA-256 見 `R01-C-MANIFEST.md`（主回報不列入 manifest——主回報含 manifest 的 SHA，自指故除外；與 R01-A 同一做法）。

## 5. 限制與未決項

### 5.1 Actions 日誌未能取得（本輪核心限制）

依 D72 既有認證唯讀授權嘗試，本環境三條途徑皆不可用；依任務要求標記 UNVERIFIED，不繞過、不重試、不猜測：

| # | 途徑 | 嘗試結果（2026-12-09 02:30–02:35 UTC） |
|---|---|---|
| L-1 | 本機 `gh` CLI | `gh auth status`：`You are not logged into any GitHub hosts. To log in, run: gh auth login`——未登入，無授權。未執行 `gh auth login`（須使用者互動登入；D72 批准的是「認證唯讀核查」，未授權本子任務自行建立登入；R02-A2 同一結論沿用） |
| L-2 | GitHub connector（MCP，已連接、已認證） | 工具目錄共 46 個工具，無任何 workflow／run／job／log 工具（唯一含 `run` 字樣者為寫入類 `run_secret_scanning`）。`get_commit` 不在唯讀核准清單內，改用已核准的 `list_commits`／`get_file_contents` 完成提交核查。**connector 無法取回 Actions 日誌** |
| L-3 | 未認證 REST API | `GET /rate_limit`：core `remaining 0`，`reset 2026-12-08T18:52:05Z`（檢查時為 18:32Z，重置在約 20 分鐘後）。任何資料請求現皆會回 403。本輪未發起資料請求（`rate_limit` 本身不受限流），僅以此一次讀數確認額度狀態，未重試風暴。另：即使重置後取回 jobs 列表，亦只能得步驟名稱／結論，**日誌本文須認證**（`GET /actions/jobs/{job_id}/logs` 未認證回 404），故等待重置亦不能回答 Q3，不等待 |

補充：公開 Actions 網頁版亦無法提供步驟日誌本文（日誌下載須認證）；R02-A2 已裁定不以公開頁面推測填補，本輪沿用，未嘗試。

### 5.2 未重新核實項目（沿用既有證據，明確標示）

- R01 的 29 次運行總表（27 成功／2 失敗、排程 12／12 成功、最後成功 run #29）本輪**未能重新核實**——runs 列表端點同受限流影響。§2 轉載內容標為 R01 歷史證據；其後（2026-12-04 11:01 UTC 之後）是否有新運行，本輪無法確認。
- R-BERRIZ-02 的 `tokenClash` 實測結果（`tokenClash(ive-pubg-1202, auto-berriz-2884) = true`）本輪未重跑實測；本輪重驗的是引入事實（`4b935be` 含 `tokenClash`，`92b852c` 不含）及兩版事件內容，實測結論沿用 R-BERRIZ-02 §6。

### 5.3 待決策（提請 PM）

- **D-R01C-01**：是否授權以認證方式重新執行 run #19（`46482150222`）日誌核查——須使用者或 PM 提供認證途徑（例如在有權限的環境登入 `gh` 後執行 `gh run view 46482150222 --log`，或 Actions 頁面查看）。本子任務不自行建立登入。
- **D-R01C-02**：若不取日誌，是否接受 Q2／Q4 以「SUPPORTED＋一項 UNVERIFIED 替代假設」結案，夾具不修改。
- 沿用：D-SRC-01～D-SRC-07、Berriz D-B-01～D-B-04、D11 凍結、D26、DATA-04 BLOCKED、正式採集 NO-GO 均維持；行數 493／494 差異仍待 PM reconciliation（本輪未引用 R02-04 的行號主張）。

### 5.4 任務頁歸檔說明

- 任務頁 https://chatgpt.com/space/page_717b62ce6f648191a1e9305560ab855a 為 ChatGPT Space 頁面，本環境無法直接寫入；R01-A 以 `browser.open` 讀取亦僅見登入牆，無法讀取任務頁內容。本輪沿用同一結論，不重複嘗試。
- 改以提供固定提交連結、檔案清單及 SHA 供歸檔：基線固定提交 `8af71842e0cfb033ae49a827c43d6631a139db35`；待推送目錄 `docs/research/2026-12-09-SRC-VALIDATION-R01-C/`（research/data-sources 分支）；檔案清單及 SHA 見本回報 §4 及 `R01-C-MANIFEST.md`。歸檔寫入請 PM／Codex Local 於審議後執行。

## 6. 推送待批准與限制遵守聲明

- 推送前須重新確認遠端 research/data-sources HEAD 仍為 `8af71842e0cfb033ae49a827c43d6631a139db35`（若已推進，停止並回報）；核對 staging 區 4 檔 SHA-256 與 `R01-C-MANIFEST.md` 一致；以 push-files 路線一次推送 `docs/research/2026-12-09-SRC-VALIDATION-R01-C/` 4 檔至 research/data-sources（新提交只允許進該分支；不得合併 main、rebase、force push 或修改正式分支；推送授權卡片超時則保留成果、不反覆重試，等重新批准）。
- 推送後以 connector 逐檔讀回新提交的 blob SHA，與本地 SHA-256 核對一致（以讀回內容重算 SHA-256 為準）。
- 僅準備核查結果及證據；未修改工程實作、正式採集器、Actions、前端、正式資料庫、migration、Supabase；未合併 main、部署、遠端 migration、付費、申請 API Key、觸發 Actions；未進行真實採集、未發起新 API 請求（除唯讀的 `GET /rate_limit` 額度檢查一次外）、未探測受限制端點（含 JYP robots.txt 禁止的 `/api/`、`/_next/`）、未探測 Berriz 新端點；未新增研究來源。R01／R02／R01-A 原有檔案未修改。InstaBox 自報完成不等於 PM 驗收通過；核查結果、證據、SHA 及固定提交均須由 PM 獨立核查。完成後停止，等待 PM 指令。

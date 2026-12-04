# R-BERRIZ-02 — tokenClash 合併前 Berriz 來源溯源

- 任務 ID：CHASING-BERRIZ-COMPLIANCE-B
- 父任務基線：research/data-sources `251288befe3539c089db911806de8da8cb001ae9`
- 比對基準：`origin/main` = `21fc59a255c227e25b87bcf6309c1b48e8a6d543`（2026-12-04 09:30:54Z）
- 溯源日期：2026-12-04
- 倉庫：laicheukwan/chasing-app（唯讀 clone：`~/workspace/research/chasing-res-001-004/chasing-app/`）
- 決策狀態：D26 維持現況、D28 先唯讀溯源（保留原始備份，不批量刪除）。本報告只溯源、不刪除、不改正式檔案。
- 完整受影響事件清單：另存 `R-BERRIZ-02-事件清單.csv`（107 筆，程式自 git 歷史逐筆生成，非手抄）；本文內附分層統計與自動來源全表。

## 摘要（結論先行）

1. **tokenClash 與 Berriz 日曆來源是同一批引入**：提交 `4b935be`（2026-12-01 01:55:06 +0800，`Berriz 日历接入自动抓取（第 7 个来源，KST 日期换算）`），`scripts/fetch-events.mjs` +166/−7。它同時做了兩件事——新增 Berriz 日曆自動抓取，以及在 `dedupe()` 加入跨語言 `tokenClash` 去重。Berriz 公告來源則早約 2 小時引入（`918d5d6`，2026-12-01 00:02:18 +0800）。
2. **合併前最後一個版本是 `92b852c`**（2026-11-30 16:08:28Z，`4b935be` 的父提交）。該版 `data/events.json` 147 筆中，**只有 1 筆帶 Berriz 自動 id**：`auto-berriz-2884`（2026-12-02，THE SQUAD 聽歌會＋快閃店公告）。Berriz 日曆來源當時尚未上線，故合併前不存在任何 `auto-berriz-cal-*` 事件。
3. **合併後首次版本 `47a5a25`**（2026-11-30 18:14:59Z，`4b935be..47a5a25` 區間內唯一一個 `data/events.json` 提交）：`auto-berriz-2884` 消失，`auto-berriz-cal-6b07a23690ffb213e402bf5d` 首次出現並存活至今。以 `4b935be` 原版程式碼實測，`tokenClash(ive-pubg-1202, auto-berriz-2884) = true`，即該公告被判定與人工條目 `ive-pubg-1202`（PUBG THE SQUAD × IVE 聽歌會＋快閃店）為同一行程而丟棄。
4. **只看自動 id 會嚴重低估 Berriz 佔比**。現行 `origin/main`（148 筆）中僅 1 筆保留 `auto-berriz-*` id，但另有 **105 筆人工條目以 Berriz 日曆頁為 `ticket_url`**：其中 35 筆為提交訊息明指「Berriz 補錄」的 Batch 1（`a285711`，VERIFIED），70 筆為 Batch 2 新增時即帶通用 Berriz 連結的條目（`cebf7bf`，逐筆來源 UNVERIFIED）。連同 1 筆自動日曆事件與 1 筆已被合併移除的公告事件，**受影響事件共 107 筆**（VERIFIED 37 筆、UNVERIFIED 70 筆）。
5. **無法從 git 歷史還原的部分**：每小時運行中被 `tokenClash` 攔截、從未寫入 `events.json` 的 Berriz 候選（日曆與公告皆然），其逐筆標題在 git 歷史中不存在；`dedupe()` 丟棄時不寫日誌，Actions 日誌亦只記錄候選數量。須以 Actions 執行日誌＋當期 Berriz 內容逐筆對照才能還原（見 §5、§8）。

## 1. 方法與範圍

- **唯讀溯源**：全程只讀 git 歷史（`git log -S/-G`、`git show`、`git diff`）與現行檔案；未修改正式採集器、Actions、前端、資料庫及任何正式檔案；未刪除資料；未探測 Berriz 新端點。
- **掃描範圍**：`origin/main` 上全部 29 個觸及 `data/events.json` 的提交，逐版抽取 `auto-berriz*` id 集合；`data/curated-events.json` 全部提交，逐版比對 Berriz 連結條目的增減；`scripts/fetch-events.mjs` 全部提交，定位去重邏輯變更。
- **實測驗證**：抽取 `4b935be` 原版 `tokenClash`／`titleTokens`／`titleTypeGroups`／`matchPlatform` 程式碼，以 Node.js 直接執行判定（非重寫邏輯），結果見 §6。
- **未做的事**：未登入 GitHub（本機 `gh` 未授權），故未拉取 Actions 執行日誌；未呼叫 Berriz API（不在本任務授權範圍內）；未推論任何未在 git 歷史中出現的候選標題。

## 2. tokenClash 引入的時間點與提交

### 2.1 時間線

| 時間（註明時區） | 提交 | 事件 |
|---|---|---|
| 2026-11-29 18:13:46 +0800 | `a285711` | 人工「Berriz 補錄 Batch 1」：新增 35 條（含 33 場簽售會），刪錯誤的 AAA Day 1 條目。**此時尚無任何自動 Berriz 來源**，補錄是人工對照 Berriz 日曆做的。 |
| 2026-11-29 18:43:02 +0800 | `cebf7bf` | 人工「Replace curated events with Batch 2」：全檔取代為 145 條，新增 71 條，其中 70 條帶通用 Berriz 日曆頁連結。 |
| 2026-12-01 00:02:18 +0800 | `918d5d6` | **Berriz 公告接入自動抓取（第 6 個來源）**。`fetchBerrizNotices()`：取最新 10 條公告，標題／正文有明確行程日期才收；id 規則 `auto-berriz-<communityNoticeId>`。 |
| 2026-11-30 16:08:28Z（= 12-01 00:08:28 +0800） | `92b852c` | 首次含 Berriz 公告來源的 `data/events.json` 提交；**合併前最後一個版本**。147 筆，僅 `auto-berriz-2884` 一筆 Berriz 自動事件。 |
| 2026-12-01 01:55:06 +0800 | **`4b935be`** | **tokenClash 引入提交**（同時引入 Berriz 日曆第 7 來源）。父提交即 `92b852c`。`scripts/fetch-events.mjs` 唯一變更檔案，+166/−7。 |
| 2026-12-01 02:11:35 +0800 | `b4432bb` | 人工修正 7 個早一天的日期（KGMA、NOL、5 場簽售會）——KST 換算修正，見 §4.3。 |
| 2026-11-30 18:14:59Z（= 12-01 02:14:59 +0800） | `47a5a25` | **合併後首次 `data/events.json` 提交**。147 筆，`auto-berriz-2884` 消失，`auto-berriz-cal-6b07a23690ffb213e402bf5d` 首次出現。 |

> 時區說明：提交時間戳混用 +0800 與 Z；上表已按 `git show` 原始時間戳列出，換算關係：2026-11-30 16:08:28Z = 2026-12-01 00:08:28 +0800；2026-11-30 18:14:59Z = 2026-12-01 02:14:59 +0800。

### 2.2 引入前後的 id 命名規則變化

| 時期 | 自動事件 id 命名 | 來源函數 |
|---|---|---|
| 引入前（≤ `92b852c`） | `auto-berriz-<communityNoticeId>`，十進位公告編號，如 `auto-berriz-2884` | `fetchBerrizNotices()`（`918d5d6`） |
| 引入後（≥ `47a5a25`） | 新增 `auto-berriz-cal-<Berriz 日曆 entry id>`，32 位十六進位，如 `auto-berriz-cal-6b07a23690ffb213e402bf5d`（`e.id` 為 Berriz 日曆條目本身的 id，原樣拼接，非本站雜湊） | `fetchBerrizCalendar()`（`4b935be`） |
| 引入後 | 公告 id 規則不變，但自 `47a5a25` 起，`data/events.json` 再未出現任何 `auto-berriz-<數字>` id | — |
| 不變 | 人工條目一律 `ive-*`；其他自動來源的 id 規則本輪未核查 | — |

### 2.3 引入前後的去重邏輯變化

`dedupe(curated, auto)` 在兩個版本皆為：先全數放入人工條目，再按來源順序放入自動條目，先到先得；差異只在自動條目的比對規則。

**引入前（`92b852c` 版）**，自動條目被丟棄只在兩種情況：

1. 同 id 已存在（人工優先）；
2. 同日且標題歸一化（去標點、取前 12 字）相同。

韓文標題與中文標題歸一化後不同，故 `auto-berriz-2884`（韓文標題）在 `92b852c` 存活。

**引入後（`4b935be` 版）**，在上述兩條之外新增第三條（`fetch-events.mjs` 行 803–804）：

```js
// 跨語言 token 比對：韓文標題 vs 中文標題的同一行程（如打歌舞台、頒獎禮、簽售會）。
if (result.some((c) => tokenClash(c, ev))) continue;
```

`tokenClash(a, b)`（行 766 起）判定同一條的條件，缺一不可：

- 日期相差 ≤ 1 天；
- 標題拉丁／數字 token（≥3 字元，排除 `ive/ep/live/show/tour/music/the/and/feat/for/2026/2027/...` 等停用詞）交集 ≥ 較小一方 token 集的一半；
- 相差 1 天時，交集須含非電視台 token（`sbs/mbc/kbs/kbs2/mnet/ena/mbn/jtbc/tvn` 排除）；
- 兩標題的類型詞組（fansign／fanmeeting／concert／showcase／awards／festival／release／listening／popup）若雙方皆有，須有交集；
- 雙方皆為簽售會且平台不同時，不視為同一條。

**優先順序（為何 Berriz 最容易被合併）**：`main()` 中自動來源的固定順序為 X、IVE 官網、Starship 官網公告、YouTube、Instagram、Berriz 公告、Berriz 日曆。Berriz 兩源排最後，且 `tokenClash` 是拿候選條目去比對「全部已入選者」（人工＋先入選的自動條目）。因此 Berriz 內容只要與人工條目或任一更早的自動來源撞題，就會被靜默丟棄，且丟棄時不寫日誌、不留記錄。這正是 RES-008 指出的「失去來源標記」機制。

**附帶說明**：`4b935be` 同批還放寬了 `makeAutoEvent`（支援真實時間與 `extraTags`）、新增 9 個簽售平台關鍵字（YIZHIYU、Hello Live、Beatroad、XINGQIANJU、KMStation、JINGDONG、YETIMALL、K-MONSTAR、IDOLSHOP、NY MUSIC），以及 Berriz 日曆的篩選規則（跳過生日／紀念日、45 天前的舊行程不收）。這些與溯源無直接關係，僅列出以完整記錄該提交的範圍。

## 3. 合併前 Berriz 事件清單（以 `92b852c` 為準）

對 `origin/main` 全部 29 個 `data/events.json` 提交逐版掃描，Berriz 自動 id 集合只有 3 種狀態：0 筆（`92b852c` 之前）、`{auto-berriz-2884}`（僅 `92b852c` 一版）、`{auto-berriz-cal-6b07a23690ffb213e402bf5d}`（`47a5a25` 起至今）。**合併前窗口只有一次 Actions 運行**（公告來源上線 00:02、tokenClash 上線 01:55，同一天凌晨），故合併前清單只有 1 筆：

| 合併前 Berriz id | 標題 | 日期 | 時間 | 來源 | 現行狀態 |
|---|---|---|---|---|---|
| `auto-berriz-2884` | THE SQUAD \| IVE 음원 발매 기념 리스닝 파티 및 팝업스토어 운영 안내 | 2026-12-02 | 未公布 | Berriz 公告（公告編號 2884），`ticket_url` 為 `https://berriz.in/en/IVE/notice/` | **已被合併移除**；最後在列版本即 `92b852c` |

原始備份見 `backup/berriz-pre-tokenclash/`：

- `events.json`、`curated-events.json`（`92b852c` 原文；blob SHA 見 `MANIFEST.md`）
- 對照用：`events-first-post-merge-47a5a25.json`、`curated-events-first-post-merge-47a5a25.json`（`47a5a25` 原文）
- 程式碼證據：`fetch-events-4b935be-tokenclash-intro.mjs`、`fetch-events-92b852c-pre-tokenclash.mjs`
- 清單與核對方法：`MANIFEST.md`（以 `git hash-object`／`git rev-parse` 核對 blob SHA）

> 注意：`92b852c` 版 `curated-events.json`（146 筆）中已有 105 筆帶 Berriz 日曆頁連結的條目（Batch 1＋Batch 2），但那是**人工補錄**，不是自動抓取；自動 id 清單與人工補錄清單是兩個不同的集合，分別見 §3（自動）與 §4（人工）。

## 4. 受影響事件表

### 4.1 分層統計（現行 `origin/main` `21fc59a`，`data/events.json` 148 筆）

| 層級 | 筆數 | 判定 | 說明 |
|---|---|---|---|
| A. 自動抓取・Berriz 日曆・現存 | 1 | VERIFIED | `auto-berriz-cal-6b07a23690ffb213e402bf5d`，2026-12-02，見 §4.2 |
| B. 自動抓取・Berriz 公告・已被合併移除 | 1 | VERIFIED | `auto-berriz-2884`，見 §3、§6 |
| C. 人工補錄 Batch 1（`a285711`） | 35 | VERIFIED | 提交訊息明指「Berriz 補錄」，見 §4.3 |
| D. 人工補錄 Batch 2（`cebf7bf`） | 70 | UNVERIFIED（逐筆） | 新增時即帶通用 Berriz 日曆頁連結，但提交訊息未明指來源，見 §4.4 |
| **合計** | **107** | **VERIFIED 37／UNVERIFIED 70** | 完整逐筆清單見 `R-BERRIZ-02-事件清單.csv` |
| 對照：現行 events.json 中 `ticket_url` 含 `berriz` 者 | 106 | — | = A 1 筆 ＋ C＋D 105 筆；其餘 42 筆人工條目為 Instagram 等其他連結 |

### 4.2 A＋B：自動來源事件全表

| 現行 id | 合併前 Berriz id | 標題 | 日期 | 現行狀態 | 判定 |
|---|---|---|---|---|---|
| `auto-berriz-cal-6b07a23690ffb213e402bf5d` | （本身即 Berriz 日曆自動事件；合併前尚不存在） | THE SQUAD - Renegade (feat. IVE) RELEASE | 2026-12-02 | 已發布（自動抓取，`time` 18:00 KST；`desc` 明載「自動抓取（Berriz 日曆）」） | VERIFIED |
| （已無現行 id；原 `auto-berriz-2884`） | `auto-berriz-2884` | THE SQUAD \| IVE 음원 발매 기념 리스닝 파티 및 팝업스토어 운영 안내 | 2026-12-02 | 已被合併移除（現行無此 id） | VERIFIED |

關於 `auto-berriz-cal-6b07a23690ffb213e402bf5d` 的兩點補充（已驗證事實）：

- 它在 `47a5a25` 首次出現時標題為 `THE SQUAD - Reneagde (feat. IVE) RELEASE`（含 Berriz 原文拼寫錯誤 `Reneagde`），`time` 已是 `18:00 KST`；至 `5d79f1e`（2026-12-01 10:13:17Z）運行起標題變為 `Renegade`。標題逐字取自 Berriz 日曆回應（技術推論：拼寫由上游修正，見 §8）。
- 它能存活至今，正是因為 `tokenClash` 判定它與人工條目**不是**同一條（實測 false，見 §6）：它的類型詞組只有 `release`，而人工條目 `ive-pubg-1202` 是 `listening`＋`popup`，無交集，故不去重。同一個 Berriz 日曆條目若標題類型不同，命運完全不同——去重結果取決於標題用詞，而非來源。

**合併存續方（本身非 Berriz 來源，另表列出）**：

| 現行 id | 標題 | 日期 | 與 Berriz 的關係 |
|---|---|---|---|
| `ive-pubg-1202` | PUBG THE SQUAD × IVE —〈Renegade〉听歌会 + 快闪店 | 2026-12-02 | 人工條目，`ticket_url` 為 `https://www.seoulvibes.net/ive-the-squad-pubg-renegade/`，在 `92b852c` 已存在且兩版間未變；它是 `tokenClash` 判定中「吸收」了 `auto-berriz-2884` 的一方。該公告的資訊（聽歌會＋快閃店）現僅以此人工條目的形式留在站上，公告本身已不在站上。處置時**不應**將此條視為 Berriz 來源事件刪除。 |

### 4.3 C：人工補錄 Batch 1（35 筆，VERIFIED）

- 提交 `a285711`（2026-11-29 18:13:46 +0800）：「Berriz 补录 Batch 1：新增 33 场签售会 + 出道五周年直播等 35 条；删除错误的 AAA Day 1（元英不主持）条目」。
- 以 `git diff` 逐筆核對：該提交新增 35 筆、刪除 1 筆（`ive-aaa-1205`）；新增前 `curated-events.json` 的 Berriz 連結條目為 **0 筆**，新增後為 35 筆——34 筆的 `ticket_url` 為通用 Berriz 日曆頁 `https://berriz.in/en/IVE/calendar/`，1 筆（`ive-debut5-live-1201`，IVE 出道五周年直播）為 Berriz 公告專屬連結 `https://link.berriz.in/web/main/ive/notice/2878/`。
- 35 筆 = 33 場簽售會 ＋ `ive-ena-1129`（秋天出演 ENA 劇集）＋ `ive-debut5-live-1201`。
- 其中 5 筆簽售會（Makestar-1025、Music Korea-1101、YIZHIYU-1123、Hello Live-1128、XINGQIANJU-1203，皆為改名後現行 id）後於 `b4432bb` 被修正日期（UTC 日期誤讀，KST ＋1 天），與 Berriz 日曆數據特徵一致，為旁證。
- 判定 VERIFIED 的依據是**提交訊息本身明指來源為 Berriz**，加上連結與新增動作同時發生，非事後推測。

### 4.4 D：人工補錄 Batch 2（70 筆，UNVERIFIED——逐筆）

- 提交 `cebf7bf`（2026-11-29 18:43:02 +0800）：「Replace curated events with Batch 2 (145 events)」，全檔取代；相對 Batch 1 新增 71 筆，其中 70 筆帶通用 Berriz 日曆頁連結，1 筆（`ive-asea-0516`）帶 ASEA 官網連結。
- 關鍵核查：Batch 1 已有的 74 筆中，**沒有任何一筆在 Batch 2 因此獲得 Berriz 連結**（`git diff` 逐筆比對 `ticket_url`，新增連結者為 0）。也就是說，Berriz 連結是 Batch 2 新增條目「出生時」就帶的，不是事後批量貼上的。
- 為何仍判 UNVERIFIED：提交訊息未說明這 70 筆的來源；通用日曆頁連結無法證明「逐筆內容取自 Berriz」（它也可以是整批回填時貼的預設連結）。支援「確實取自 Berriz」的間接佐證有兩項，但皆非逐筆證明：
  1. 其中 2 筆（`ive-kgma-1108`、`ive-nol-1018`，改名後現行 id）後於 `b4432bb` 被修正日期（KST ＋1 天）；且 `fetch-events.mjs` 的 `kstDate` 註釋明列 KGMA、NOL 為「已核實」的 Berriz 日曆 UTC→KST 換算實例。
  2. 70 筆的日期橫跨 2026-01-09 至 2026-11-22，超出自動日曆抓取「當月＋下月」的窗口，符合「人工逐月翻閱日曆頁回填」的行為，不符合自動抓取。
- 因此 Batch 2 在 CSV 中逐筆標 UNVERIFIED，並在備註欄註明上述間接佐證；**不得以「Berriz 來源」為由對這 70 筆批量處置**，須逐筆覆核（見 §7）。

## 5. 無法確認來源的事件表

以下四類皆標 UNVERIFIED，並說明原因與還原方法。本任務未執行還原，僅列出缺口。

| # | 類別 | 規模 | 無法確認的原因 | 還原方法（待批准後執行） |
|---|---|---|---|---|
| 1 | 每小時運行中被 `tokenClash` 攔截、從未寫入 `events.json` 的 **Berriz 日曆候選** | 未知。僅知每版最終只存活 1 筆（`auto-berriz-cal-6b07…`）；攔截量 = 當次候選數 − 存活數，候選數只在 Actions 日誌中 | `dedupe()` 丟棄時不寫任何日誌；被丟棄的候選不寫入 `events.json`，git 歷史無記錄；韓文標題與中文策展標題事後無法可靠配對，須當期 API 回應原文 | 取 Actions 日誌「Berriz 日曆：新增 N 條候選。」（逐次運行），再重查當期 Berriz 日曆內容逐筆對照（重查即時 API 須另行批准；日曆僅覆蓋當月＋下月，舊月份須翻頁查詢） |
| 2 | 同上，**Berriz 公告候選** | 未知。`92b852c` 單次運行僅 1 筆通過「須有明確行程日期」篩選；之後每 run 最新 10 條公告中有幾筆通過篩選，git 無記錄 | 同上；另公告源只取最新 10 條，舊公告滑出窗口後無法從列表取回，只能憑公告編號逐條查詳情 | 取 Actions 日誌「Berriz 公告：最新 N 條公告中新增 M 條候選。」；編號已知的公告（如 2884）可以備份檔為準，不須重查 |
| 3 | 人工補錄 Batch 2 的 70 筆（§4.4） | 70 筆（CSV 逐筆列出） | 通用日曆頁連結無法證明逐筆內容取自 Berriz；提交訊息未明指來源 | 逐筆以其他官方來源覆核（巡演／打歌／頒獎等多有平行官方來源）；能找到替代來源者改標來源，不能者維持 UNVERIFIED，不得預設為 Berriz 來源 |
| 4 | `auto-berriz-2884` 消失的另一假設 | 1 筆（不影響總數） | 不能 100% 排除「`47a5a25` 運行時公告源未返回 2884（滑出最新 10 條）」的可能，僅憑 git 歷史無法證偽 | 查 `47a5a25` 對應的 Actions 運行日誌：若「Berriz 公告」候選數 ≥1 且含 2884，則合併解釋成立；若候選數為 0，則須改判為「公告源未返回」。本機 `gh` 未授權，未能拉取 |

補充說明：Actions 日誌即使取到，也只能提供**候選數量**，不提供被攔截候選的標題——`fetch-events.mjs` 在 `dedupe()` 前只記錄 `Berriz 公告：最新 N 條公告中新增 M 條候選。`與 `Berriz 日曆：新增 N 條候選。`兩行數量日誌，丟棄分支（`if (clash) continue;`／`if (result.some((c) => tokenClash(c, ev))) continue;`）皆無日誌。因此「完整逐筆還原」除了日誌外，還須當期 Berriz 公告／日曆的原始內容；若該內容已無法取得，則該筆將永久停留在 UNVERIFIED。

## 6. 實測驗證：以 `4b935be` 原版程式碼執行 `tokenClash`

方法：自 `4b935be:scripts/fetch-events.mjs` 原文抽取 `TOKEN_STOPLIST`、`BROADCASTER_TOKENS`、`KNOWN_PLATFORMS`、`matchPlatform`、`titleTokens`、`TYPE_WORD_GROUPS`、`titleTypeGroups`、`tokenClash`，以 Node.js 直接執行（非重寫邏輯）。

| 比對組 | 判定 | 關鍵計算 |
|---|---|---|
| 人工 `ive-pubg-1202` vs 公告 `auto-berriz-2884` | **true（同一條→丟棄）** | 公告 token 集僅 `{squad}`，交集 `{squad}` 佔較小一方 100%；類型詞組：公告 `{release, listening, popup}`、人工 `{listening, popup}`，有交集 |
| 人工 `ive-pubg-1202` vs 日曆 `auto-berriz-cal-6b07…`（當時標題 `Reneagde`） | false（不同→保留） | 日曆類型詞組僅 `{release}`，與人工的 `{listening, popup}` 無交集 |
| 公告 `auto-berriz-2884` vs 日曆 `auto-berriz-cal-6b07…` | true（同一條） | 共享 token `{squad}`；類型詞組皆含 `release`。但實務上公告先被人工條目攔截，日曆比對時公告已不在入選清單，故日曆存活——**順序決定結果** |
| 人工 `ive-fansign-xingqianju-1202` vs 日曆 `auto-berriz-cal-6b07…` | false | 無共享 token |
| 人工 `ive-fansign-xingqianju-1202` vs 公告 `auto-berriz-2884` | false | 無共享 token；類型詞組：簽售 vs `{release, listening, popup}` 無交集 |

token 集（實測輸出）：公告 2884 `{squad}`；人工 PUBG `{pubg, squad, renegade}`；日曆 `{squad, reneagde, release}`。可見判定高度依賴「squad」這一個 token：公告標題的拉丁 token 只有 `squad` 一個，任何同日含 `squad` 且類型詞組有交集的標題都會與它撞上。

## 7. 若日後停用 Berriz 採集，須如何處置這些事件（僅建議，不執行刪除）

以下為處置建議，本任務未執行任何刪除或改寫；正式執行須另行批准（D-B-02 等待決策）。

### 7.1 前置條件

1. **先完成 Actions 日誌還原**（§5 第 1、2、4 類），否則不得宣稱「已完整移除 Berriz 內容」——未寫入的候選本來就不在站上，但若對外承諾「已下架全部 Berriz 來源事件」，須有日誌為證。
2. **保留原始備份**：`backup/berriz-pre-tokenclash/`（合併前版）與現行版 `data/events.json`／`data/curated-events.json` 在處置前各存一份快照；依 D28，不批量刪除。
3. **區分兩種刪除路徑**：自動事件由 Actions 每小時重寫 `data/events.json`，停用來源後下次運行即自動消失；人工條目存在 `curated-events.json`，須人工逐筆處理，停用來源不會自動清除。

### 7.2 按層級的處置建議

| 層級 | 建議處置 |
|---|---|
| A. 自動日曆事件 `auto-berriz-cal-6b07…`（1 筆） | 停用 `fetchBerrizCalendar`（或整個 Berriz 兩源）後，下次 Actions 運行即自動移除，無須手動刪。注意：若之後有人手動把它加回 `curated-events.json`，等於重新引入，須避免。 |
| B. 已移除的 `auto-berriz-2884`（1 筆） | 已不在站上，無須處置。它的資訊現以人工條目 `ive-pubg-1202` 的形式存在，而該條目本身非 Berriz 來源（`ticket_url` 為 seoulvibes.net），**不應刪除**。 |
| C. 人工補錄 Batch 1（35 筆，VERIFIED） | 三選一，待 PM 決策：(a) **保留條目、換來源**：逐筆把 `ticket_url` 換成非 Berriz 官方來源連結並補來源標註——多數簽售會的承辦平台本身就是替代來源，工作量最小；(b) **下架 35 筆**：網站將失去 33 場簽售會中的多數（35 筆 = 33 場簽售會 ＋ ENA ＋ 出道直播），對內容完整性影響最大；(c) **僅去連結、留事實**：移除 Berriz 連結，保留日期／標題等事實性行程資訊，是否足夠須合規決策判斷。 |
| D. 人工補錄 Batch 2（70 筆，UNVERIFIED） | **不得以「Berriz 來源」為由批量下架**。先逐筆覆核替代來源（巡演／打歌／頒獎等多有平行官方來源）；能找到替代來源者改標來源，不能者維持 UNVERIFIED 並另行決策。 |
| 未寫入的候選（§5 第 1、2 類） | 不在站上，無須處置；但若合規決策要求「不得展示 Berriz 內容」，須確認這些候選的資訊未以其他形式（人工條目）重複出現在站上——即逐筆檢查人工條目是否與當期 Berriz 候選重疊，此為 §5 還原工作的延伸。 |

### 7.3 其他提醒

- `ticket_url` 指向 Berriz 日曆頁**不等於內容複製自 Berriz**：105 筆人工條目中多數只有連結是 Berriz，標題／日期／場館等內容為人工撰寫。處置決策應區分「連結」與「內容來源」，避免把通用連結誤讀為內容來源。
- 停用採集後，`data/state.json` 不含 Berriz 狀態（Berriz 兩源無狀態檔），無殘留狀態須清理。
- 若日後恢復 Berriz 採集，應先補上來源標記（事件欄位目前無 `source`／`sourceLabel`，`makeAutoEvent` 的 `sourceLabel` 只進 `desc` 文字），否則同一溯源缺口會重演。此為 RES-006／RES-008 已提出的 Event Registry／Source Registry 方向，不在本任務範圍內。

## 8. 已驗證事實／技術推論／待確認事項

### 8.1 已驗證事實（有 git 提交、檔案內容或程式實測為證）

1. `tokenClash` 由 `4b935be`（2026-12-01 01:55:06 +0800）引入，與 Berriz 日曆來源同批；`git log -S tokenClash` 全倉庫僅此一提交。
2. `92b852c` 為合併前最後一個 `data/events.json` 版本（`4b935be` 的父提交）；`47a5a25` 為合併後首次版本（`4b935be..47a5a25` 區間內唯一 `data/events.json` 提交）。
3. 合併前 Berriz 自動事件僅 `auto-berriz-2884` 一筆；`origin/main` 29 個 `data/events.json` 提交中 Berriz 自動 id 集合僅 3 種狀態。
4. `auto-berriz-2884` 在 `47a5a25` 消失，`auto-berriz-cal-6b07a23690ffb213e402bf5d` 同版首次出現並存活至現行 `21fc59a`。
5. 以 `4b935be` 原版程式碼實測：`tokenClash(ive-pubg-1202, auto-berriz-2884) = true`；`tokenClash(ive-pubg-1202, cal-6b07) = false`；`ive-pubg-1202` 在 `92b852c` 與 `47a5a25` 兩版間未變。
6. Batch 1（`a285711`）新增 35 筆皆帶 Berriz 連結，新增前 Berriz 連結為 0 筆；Batch 2（`cebf7bf`）新增 71 筆，其中 70 筆帶通用 Berriz 日曆頁連結；Batch 1 既有條目無一筆在 Batch 2 獲得 Berriz 連結。
7. `b4432bb` 修正 7 筆日期（KGMA、NOL、5 場簽售會），皆為 Berriz 補錄條目。
8. 現行 `21fc59a`：`data/events.json` 148 筆；`ticket_url` 含 `berriz` 者 106 筆；僅 1 筆保留 `auto-berriz-*` id。
9. `dedupe()` 的 `tokenClash` 丟棄分支無日誌；Actions 日誌僅有兩行候選數量記錄（`Berriz 公告：最新 N 條公告中新增 M 條候選。`／`Berriz 日曆：新增 N 條候選。`）。

### 8.2 技術推論（合理但無直接證據，須與事實區分）

1. `auto-berriz-2884` 的消失**主因是 `tokenClash`**：時間點吻合（首個合併後運行即消失）、實測判定為 true、對照條目在兩版間未變。不能 100% 排除公告源未返回的可能（見 §5 第 4 類）。
2. 日曆標題 `Reneagde`→`Renegade` 的修正來自 Berriz 上游：標題逐字取自日曆回應，本站無改寫標題的邏輯（`makeAutoEvent` 僅截斷超長標題）；但未保存當期 API 回應，無法直接證實。
3. Batch 2 的 70 筆「高度可能」取自 Berriz 日曆：整批回填時統一使用日曆頁連結、日期橫跨 10 個月（超出自動抓取窗口，符合人工翻閱）、其中 2 筆的 KST 日期修正與 `kstDate` 註釋的核實實例重合。但逐筆仍列 UNVERIFIED。
4. 每小時運行中被攔截的 Berriz 日曆候選「數量可觀」：日曆每月取當月＋下月，候選涵蓋未來約兩個月的日曆條目，而每版最終僅 1 筆存活；但具體攔截數未經日誌證實，不得引用為數字。

### 8.3 待確認事項

1. Actions 執行日誌：`47a5a25` 前後各次運行的 Berriz 公告／日曆候選數（須 GitHub 授權拉取；本機 `gh` 未登入）。
2. 被攔截候選的逐筆標題：須當期 Berriz 公告／日曆原始內容對照；部分舊月份內容可能已無法取得。
3. Batch 2 70 筆的逐筆來源覆核（須人工逐筆查替代來源）。
4. 合規決策 D-B-02（Berriz 來源事件處置）與 D-08-03-05（是否先以 Actions 日誌還原）尚未決策，本報告不預設答案。

## 9. 待決策事項（提請 PM）

1. **D-08-03-05**：是否批准以 Actions 執行日誌＋當期 Berriz 內容逐筆還原被攔截候選（§5 第 1、2、4 類）？若批准，須授權拉取 Actions 日誌（`gh run list --workflow update-events.yml` 或 Actions 頁面）及重查當期 Berriz 日曆（是否屬「探測」須先界定）。
2. **D-B-02**：若停用 Berriz 採集，Batch 1 的 35 筆採 §7.2 選項 (a) 換來源保留、(b) 下架，抑或 (c) 僅去連結？
3. **Batch 2 的 70 筆**：是否啟動逐筆替代來源覆核？覆核後仍無替代來源者如何處置？
4. **來源標記缺口**：事件欄位至今無 `source`／`sourceLabel`，是否於日後採集器改版時補上（RES-006 Source Registry 方向），以免溯源缺口重演？

## 附錄 A — 檔案清單

| 檔案 | 說明 |
|---|---|
| `R-BERRIZ-02-溯源.md`（本文） | 溯源主報告 |
| `R-BERRIZ-02-事件清單.csv` | 受影響事件 107 筆（VERIFIED 37／UNVERIFIED 70），程式自 git 歷史逐筆生成，依日期排序 |
| `backup/berriz-pre-tokenclash/events.json` | 合併前 `92b852c` 版 `data/events.json` 原文 |
| `backup/berriz-pre-tokenclash/curated-events.json` | 合併前 `92b852c` 版 `data/curated-events.json` 原文 |
| `backup/berriz-pre-tokenclash/events-first-post-merge-47a5a25.json` | 合併後首次 `47a5a25` 版 `data/events.json` 原文（對照用） |
| `backup/berriz-pre-tokenclash/curated-events-first-post-merge-47a5a25.json` | 合併後首次 `47a5a25` 版 `data/curated-events.json` 原文（對照用） |
| `backup/berriz-pre-tokenclash/fetch-events-4b935be-tokenclash-intro.mjs` | `tokenClash` 引入版採集器原文 |
| `backup/berriz-pre-tokenclash/fetch-events-92b852c-pre-tokenclash.mjs` | `tokenClash` 引入前版採集器原文 |
| `backup/berriz-pre-tokenclash/MANIFEST.md` | 備份清單、Git blob SHA、SHA-256 與核對方法 |

## 附錄 B — Actions 日誌檢索方法（供後續還原使用）

- Workflow：`.github/workflows/update-events.yml`，每小時整點執行（`cron: '0 * * * *'`），亦可手動觸發。
- 關鍵日誌行（`node scripts/fetch-events.mjs` 的輸出）：`Berriz 公告：最新 N 條公告中新增 M 條候選。`、`Berriz 日曆：新增 N 條候選。`
- 檢索方式：GitHub 倉庫 → Actions →「更新共享行程」→ 選取 2026-11-30 18:00 UTC 前後及之後的運行記錄；或已授權的 `gh run list --workflow update-events.yml --limit N`＋`gh run view <id> --log`。
- 限制：日誌僅記錄候選數量，不記錄被 `tokenClash` 丟棄的逐筆標題；GitHub 日誌有保留期限，逾期未取則無法補救。

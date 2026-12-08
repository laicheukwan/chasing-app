# R01-C — 原始證據

- 任務 ID：CHASING-SRC-VALIDATION-R01-C
- 核查時間：2026-12-09 02:30–02:40 UTC（10:30–10:40 CST）
- Repo：`laicheukwan/chasing-app`（公開）
- Workflow：`update-events.yml`（workflow id 433341068）
- 本檔收錄本輪親自執行的指令輸出原文；轉載的既有證據另行標示來源，不冒充本輪重驗。

## E-1｜`92b852c`／`47a5a25` 的 `data/events.json` 內容（本輪重驗）

方法：本機 SHA 定址 git 物件（`git show <sha>:data/events.json`），內容由 SHA 保證不可竄改。

```
$ git show 92b852c:data/events.json | grep -c "auto-berriz-2884"
1
$ git show 92b852c:data/events.json | python3 ... # 解析
92b852c events: 147
['auto-berriz-2884']
$ git show 47a5a25:data/events.json | python3 ... # 解析
47a5a25 events: 147
['auto-berriz-cal-6b07a23690ffb213e402bf5d']
2884 present: False
$ git show 92b852c:data/events.json | wc -c   # 原始位元組
135617
```

Blob SHA（`git rev-parse <sha>:data/events.json`）：

| 版本 | Blob SHA-1 |
|---|---|
| `92b852c:data/events.json` | `0f60a69c0bf65906f61d9c7a1387d3f9fcd81401` |
| `47a5a25:data/events.json` | `14d07a9e2a82990fe28b67b04234fd2a1259b819` |

`ive-pubg-1202` 兩版比對（本輪重驗）：

```
92b852c ive-pubg-1202 found: 1 | title: PUBG THE SQUAD × IVE —〈Renegade〉听歌会 + 快闪店 | ticket_url: https://www.seoulvibes.net/ive-the-squad-pubg-renegade/
47a5a25 ive-pubg-1202 found: 1 | title: PUBG THE SQUAD × IVE —〈Renegade〉听歌会 + 快闪店 | ticket_url: https://www.seoulvibes.net/ive-the-squad-pubg-renegade/
```

## E-2｜`4b935be` 引入 `tokenClash`（本輪重驗）

```
$ git log -1 --format='parent: %P' 4b935be
parent: 92b852c0a61f0447d81df507760da406c9e8fdbb
$ git show 4b935be:scripts/fetch-events.mjs | grep -n "tokenClash"
766:function tokenClash(a, b) {
804:    if (result.some((c) => tokenClash(c, ev))) continue;
$ git show 92b852c:scripts/fetch-events.mjs | grep -c "tokenClash"
0
```

Blob SHA（`git rev-parse <sha>:scripts/fetch-events.mjs`）：

| 版本 | Blob SHA-1 |
|---|---|
| `4b935be:scripts/fetch-events.mjs` | `77412ffcd3f9abc7be2e994b82fe7ada4cd95ac9` |
| `92b852c:scripts/fetch-events.mjs` | `d9894654acb027836f99919838bf3da119e46026` |

`tokenClash` 實測結果（`tokenClash(ive-pubg-1202, auto-berriz-2884) = true`）為 R-BERRIZ-02 §6 既有證據轉載，本輪未重跑實測；本輪重驗的是引入事實本身。

## E-3｜五個提交遠端驗證（本輪，GitHub connector `list_commits`）

Connector 狀態：`auth_status: connected`，`authenticated: true`，endpoint `https://api.githubcopilot.com/mcp/`。

```
92b852c0a61f0447d81df507760da406c9e8fdbb | 2026-11-30T16:08:28Z | chore: 更新共享行程 2026-11-30T16:08:28Z
4b935be9c9719c68c247ebf0a2fbf63ba71216c2 | 2026-11-30T17:55:06Z | Berriz 日历接入自动抓取（第 7 个来源，KST 日期换算）
47a5a25ae519456ed50f6e60eb09086c66a998aa | 2026-11-30T18:14:59Z | chore: 更新共享行程 2026-11-30T18:14:59Z
8af71842e0cfb033ae49a827c43d6631a139db35 | 2026-12-08T17:35:54Z | docs: SRC-VALIDATION R01-A — offline validation fixtures SV-01..SV-06 + expected matrix [skip ci]
f060a5729a21463e0cccd4eef8bce9eed018d639 | 2026-12-06T12:20:58Z | research: deliver the verified DATA-03 candidate [skip ci]
```

`8af71842` 祖先鏈（遠端 `list_commits`，本輪）：

```
8af71842e0cfb033ae49a827c43d6631a139db35 | 2026-12-08T17:35:54Z | docs: SRC-VALIDATION R01-A ...
381431421be29d197f67ab52f4860266209ce39b | 2026-12-08T16:35:33Z | docs: SRC-MULTI-ARTIST R02-ERRATA ...
50b5dffded2a4753d4e83b9c4c97d26c010168a8 | 2026-12-08T16:02:35Z | docs: SRC-MULTI-ARTIST R02 ...
e84bb08944dadbcf7b5089245be4ae6f373dd4f0 | 2026-12-08T12:54:18Z | research: deliver multi-artist event source study ...
f060a5729a21463e0cccd4eef8bce9eed018d639 | 2026-12-06T12:20:58Z | research: deliver the verified DATA-03 candidate ...
```

遠端分支 HEAD（`git ls-remote origin`，本輪）：

```
02356af32215b9d7fb4b1cf1408dc3fa7632033c  refs/heads/main
8af71842e0cfb033ae49a827c43d6631a139db35  refs/heads/research/data-sources
```

`f060a572` 內容（本機 `git show --stat`，本輪）：父提交 `98d0391f2b583810cb76a33904a9bda47447ba85`；16 檔、871 行新增，含 `scripts/data03/`（fixture-adapters、git-publisher、offline-delivery）、`scripts/data02/pipeline.mjs`、`pm-tests/pm-probes.test.mjs`、`docs/research/2026-12-05/DATA-02-R02-DATA-03-offline.md`。

## E-4／E-5｜SV-04／SV-06 夾具讀回重算（本輪，connector `get_file_contents`，ref=`8af71842`）

```
sv-04 sha256: 2a256984ba061abb21d469ab39b371faaf94f640cc7b110d5efc50c4ed60a038
expected      : 2a256984ba061abb21d469ab39b371faaf94f640cc7b110d5efc50c4ed60a038
bytes: 7229
blob: successfully downloaded text file (SHA: eeab249851ff5568d59c0d6e731e41aa513de14f)

sv-06 sha256: a59871ee8277ebdfe66d705625d1611bcbedaffd3b22574e3bf4bc4a204f3f6f
expected      : a59871ee8277ebdfe66d705625d1611bcbedaffd3b22574e3bf4bc4a204f3f6f
bytes: 8326
blob: successfully downloaded text file (SHA: 9f4dd0183a52df8e617cc2a61219197bffd5e74d)
```

兩檔 SHA-256 皆與 R01-A Manifest 一致。

## E-6｜Actions 日誌未能取得的嘗試記錄（本輪）

| # | 時間（UTC） | 嘗試 | 結果原文 |
|---|---|---|---|
| T-1 | 2026-12-09 約 02:30 | `gh auth status` | `You are not logged into any GitHub hosts. To log in, run: gh auth login` |
| T-2 | 2026-12-09 約 02:31 | GitHub connector `list-tools` | 共 46 個工具；無 workflow／run／job／log 工具（唯一含 `run` 字樣者為寫入類 `run_secret_scanning`）；唯讀工具僅 `get_file_contents`、`get_me`、`issue_read`、`list_commits`、`list_issues`、`list_pull_requests`、`pull_request_read`、`search_code`、`search_issues`、`search_repositories`、`search_users` |
| T-3 | 2026-12-09 約 02:32 | 未認證 REST API `GET /rate_limit` | core `remaining 0`，`reset 1796755925`（= 2026-12-08T18:52:05Z；檢查時為 18:32Z） |
| — | — | 未發起資料請求 | `rate_limit` 本身不受限流；未重試風暴，未等待重置（見主回報 §5.1：即使重置後取回 jobs 列表，亦只能得步驟名稱／結論，日誌本文須認證） |

未嘗試的事（依任務限制）：未執行 `gh auth login`；未使用任何 token、未借用他人憑據；未繞過限流；未以公開 Actions 網頁版推測填補日誌內容；**未觸發任何新的 Actions 運行**。

## E-7｜運行總表轉載來源（非本輪重驗）

§2 運行對應表轉載自 `R-BERRIZ-01-actions-核查.md` §2（核查時間 2026-12-04 11:01–11:37 UTC，未認證 REST API `GET /repos/laicheukwan/chasing-app/actions/workflows/433341068/runs?per_page=50`，`total_count: 29`，run #1–#29 連續）。關鍵行：

| # | Run ID | 觸發 | 開始（UTC） | 結論 | Head SHA |
|---|---|---|---|---|---|
| 18 | 46458362083 | workflow_dispatch | 2026-11-30T16:08:17Z | success | 918d5d6 |
| 19 | 46482150222 | workflow_dispatch | 2026-11-30T18:14:46Z | success | b4432bb |
| 20 | 46482251946 | workflow_dispatch | 2026-11-30T18:15:18Z | success | 47a5a25 |
| 29 | 47307193127 | schedule | 2026-12-04T09:30:42Z | success | fc47335 |

本輪時序覆核：`92b852c`（16:08:28Z）= run #18 開始後 11 秒；`47a5a25`（18:14:59Z）= run #19 開始後 13 秒；皆符合中位數約 16 秒運行耗時（R01 §4）。run #29 的 jobs 明細為 R01 唯一取回明細的一次（`GET /repos/laicheukwan/chasing-app/actions/runs/47307193127/jobs`，2026-12-04 11:35 UTC）。

## E-8｜本輪未重新核實的既有證據清單

| 項目 | 來源 | 本輪處理 |
|---|---|---|
| 29 次運行總表（27 成功／2 失敗） | R-BERRIZ-01 §2 | 轉載，未重驗（runs 列表端點受限流影響） |
| `tokenClash` 實測 `= true`／`false` 對照組 | R-BERRIZ-02 §6 | 轉載，未重跑；引入事實本輪重驗（E-2） |
| Berriz 公告／日曆候選數量日誌格式 | R-BERRIZ-02 §5／§8.1 | 轉載（程式碼行為描述，非日誌本文） |
| 107 筆受影響事件清單（Batch 1／Batch 2） | R-BERRIZ-02 §4、`R-BERRIZ-02-事件清單.csv` | 未重驗；本輪僅核查與 2884 直接相關的 A／B 層 |

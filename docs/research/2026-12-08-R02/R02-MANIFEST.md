# CHASING｜SRC-MULTI-ARTIST R02 Manifest

- 任務 ID：CHASING-SRC-MULTI-ARTIST-R02
- 研究日期：2026-12-08
- 倉庫：laicheukwan/chasing-app（公開 repo）
- 研究分支：research/data-sources
- R01 固定提交：`e84bb08944dadbcf7b5089245be4ae6f373dd4f0`
- R01 父提交：`f060a5729a21463e0cccd4eef8bce9eed018d639`
- R02 目錄：`docs/research/2026-12-08-R02/`
- 狀態：RESEARCHED / PENDING REVIEW（未批准，僅供 PM 獨立核查）
- 推送狀態：**未推送**（見主回報 §4 阻斷事項；待用戶／PM 批准後再推送至 research/data-sources）

## R01 原文（固定提交 e84bb089，永久保留於 docs/research/2026-12-08/）

| 檔案 | 位元組 | 行數 | SHA-256 | Git blob SHA-1（固定提交讀回） |
|---|---|---|---|---|
| CHASING-多藝人活動來源研究-回報.md | 24,337 | 203 | a362f7d4810cb8bfd5fda1b9eba266db79e9bce2b334d942374418b1efa0995e | 7464986b61b4a4204351641474aee9e89851e65e |
| SRC-A-官方來源.md | 73,539 | 611 | ed5791cf28f252235d60b4ef19a390e10dba95ee19008056ed9c43cc8d8aeeb9 | 7289660479b37526a85149a6ccebf36241d7752a |
| SRC-B-聚合身份來源.md | 40,638 | 347 | 839426e4511fccec95c8435e4c05a7dc06bceaef632bd7f8195999c8c3834129 | e6de5a4850311b6784f39d893604960a2c4b8e6e |
| SRC-C-採集工具評估.md | 56,571 | 452 | 88b2756ab077d8aa8d2541436e88c1fd243ab63b7c259ebdcefd2ddccdbfaf12 | d5323c306a725e3d0ceb4fd3999c4c2611f4c7a6 |

核對方式：研究目錄內本地 R01 副本的 git blob SHA-1 與 GitHub connector 在固定提交 `e84bb089` 以 `get_file_contents` 讀回的 blob SHA 逐檔一致（4/4）；位元組數與 R01 交付記錄一致。本地副本僅作 R02 修訂底本，未修改。

## R02 修訂後檔案（docs/research/2026-12-08-R02/）

| 檔案 | 位元組 | 行數 | SHA-256 |
|---|---|---|---|
| CHASING-多藝人活動來源研究-回報.md | 25,723 | 205 | 4df96c76a3f328a23e6fe5481dc9ca3a3a4ac3a48034e591829e42d82eb2c1d2 |
| SRC-A-官方來源.md | 76,672 | 616 | 16e3cbd36539690b8c45391fab608415e342ada6016daa3f410fc8d4df2fa725 |
| SRC-B-聚合身份來源.md | 42,383 | 351 | caf759c97e77d1545bac322cb71868784117c0968dbdafbe41dbd7f0324cca60 |
| SRC-C-採集工具評估.md | 58,055 | 454 | 4192d27f6e022aeb6bcb80cb5ceab7250cb2ae0979e9c50e8f5ca3b720acf712 |

## R02 輔助檔案（同目錄）

| 檔案 | 位元組 | 行數 | SHA-256 |
|---|---|---|---|
| R02-CHANGES.md | 53,701 | 414 | 6d2920b3b16a6d413aa132332109334796c48f0d73fef2ea9e12a068623e6469 |
| R02-MANIFEST.md | 本文件（定版後 SHA-256 與位元組數見主回報 §2） | 72 | 見主回報 §2 |

## 固定提交逐檔讀回結果（GitHub connector，2026-12-08）

| 核查項 | 方法 | 結果 |
|---|---|---|
| 分支 research/data-sources HEAD | `list_commits`（sha=research/data-sources） | 首筆即 `e84bb08944dadbcf7b5089245be4ae6f373dd4f0`，訊息「research: deliver multi-artist event source study (SRC-A/B/C) [skip ci]」，2026-12-08T12:54:18Z，作者 laicheukwan；父提交 `f060a57` |
| 主回報 blob | `get_file_contents`（ref=e84bb089） | SHA 7464986b61b4a4204351641474aee9e89851e65e，與本地副本一致 |
| SRC-A blob | `get_file_contents`（ref=e84bb089） | SHA 7289660479b37526a85149a6ccebf36241d7752a，與本地副本一致 |
| SRC-B blob | `get_file_contents`（ref=e84bb089） | SHA e6de5a4850311b6784f39d893604960a2c4b8e6e，與本地副本一致 |
| SRC-C blob | `get_file_contents`（ref=e84bb089） | SHA d5323c306a725e3d0ceb4fd3999c4c2611f4c7a6，與本地副本一致 |
| DECISIONS.md（固定提交） | `raw.githubusercontent.com` 免登入直接讀取 | 全文 916 行；D84–D112 位於 L842–916，已讀回；D11 相關原文位於 L574／L597／L676／L913，已讀回 |
| DECISIONS.md（固定提交） | 同上 | 證明 chasing-app 為公開 repo（免登入可讀），與 R01「私人 repo」之說相反 |

## 官方來源 URL 及核查日期（R02 新增核查）

| 來源 | URL | 核查日期 | 用途 |
|---|---|---|---|
| Ticketmaster Discovery API v2 官方文件 | https://developer.ticketmaster.com/products-and-docs/apis/discovery-api/v2/ | 2026-12-08 | R02-01：`sales`／`presales` 欄位定義原文及範例回應 |
| Stray Kids Mobile Schedule（JYP 官網） | https://straykids.jype.com/Mobile/Schedule | 2026-12-08 | R02-02：同模板 Schedule 頁無事件級 ID |
| TWICE Schedule 頁（JYP 官網） | https://twice.jype.com/schedule | 2026-12-08（R01 重核一致） | R02-02：月曆骨架，無事件內容 |
| TWICE Notice 列表頁（JYP 官網） | https://twice.jype.com/notice?PgIndex=2 | 2026-12-08 | R02-02：NoticeNumber 1440／1441 獨立再驗 |
| aespa 見面會公告 40306（Weverse） | https://weverse.io/aespa/notice/40306 | 2026-12-08（全文重讀） | R02-03：線下場次，無延期內容 |
| aespa 售票公告 40307（Weverse） | https://weverse.io/aespa/notice/40307 | 2026-12-08（全文重讀） | R02-03：入場及售票，Melon prodId=214159 |
| aespa 延播公告 15201（Weverse Shop） | https://shop.weverse.io/en/shop/JPY/artists/133/notices/15201 | 2026-12-08（全文重讀） | R02-03：僅線上延遲串流改期 12/1→12/5 |
| DECISIONS.md（固定提交 e84bb089） | https://raw.githubusercontent.com/laicheukwan/chasing-app/e84bb08944dadbcf7b5089245be4ae6f373dd4f0/DECISIONS.md | 2026-12-08 | R02-04：D84–D112 及 D11 原文讀回 |
| R01 四檔（固定提交 e84bb089） | https://raw.githubusercontent.com/laicheukwan/chasing-app/e84bb08944dadbcf7b5089245be4ae6f373dd4f0/docs/research/2026-12-08/（各檔） | 2026-12-08 | R01 原文逐檔讀回 |

## 研究目錄對照

| 位置 | 內容 |
|---|---|
| `~/workspace/research/chasing-res-001-004/CHASING-SRC-MULTI-ARTIST-R02-回報.md` | R02 主回報（本輪報告） |
| `~/workspace/research/chasing-res-001-004/staging-R02/docs/research/2026-12-08-R02/` | 待推送的 R02 目錄內容（四份修訂檔＋R02-CHANGES.md＋R02-MANIFEST.md），另含 `apply-r02-edits.py`（修訂腳本，逐字比對斷言，可重跑驗證） |
| `~/workspace/research/chasing-res-001-004/`（CHASING-多藝人活動來源研究-回報.md、SRC-A／B／C） | R01 本地副本（未修改；blob SHA 與固定提交一致） |

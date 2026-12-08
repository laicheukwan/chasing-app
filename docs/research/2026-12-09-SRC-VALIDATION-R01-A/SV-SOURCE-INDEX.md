# SV-SOURCE-INDEX — CHASING-SRC-VALIDATION-R01-A 來源索引

- 任務：CHASING-SRC-VALIDATION-R01-A（離線資料驗證）
- 研究日期：2026-12-09
- 基線：`381431421be29d197f67ab52f4860266209ce39b`（research/data-sources，R02-ERRATA 固定提交）
- 說明：逐案列出來源 URL、核查日期、所引既有報告及章節。`checked_date` 為該事實在所引報告中被核實的日期（非本輪重新採集——本輪為離線驗證，未發起新請求）；合成樣本無外部來源，標 `n/a (synthetic)`。

## SV-01 — Ticketmaster field mapping（sv-01-ticketmaster-fixtures.json）

| 案 ID | 來源 URL | 核查日期 | 所引報告 | 章節 |
| --- | --- | --- | --- | --- |
| SV-01-P01 | https://www.ticketmaster.com/twice-tickets/artist/2548848 | 2026-12-08 | SRC-A-官方來源.md（R02 修訂版，固定提交 50b5dffd） | §3.3.4／§7 |
| SV-01-P02 | https://www.ticketmaster.com/aespa-tickets/artist/2887549 | 2026-12-08 | SRC-A-官方來源.md（R02 修訂版，固定提交 50b5dffd） | §3.2.1／§7 |
| SV-01-N01 | —（合成樣本，無外部來源） | n/a (synthetic — no external check) | CHASING-SRC-MULTI-ARTIST-R02-回報.md | §1 R02-01 |
| SV-01-N02 | —（合成樣本，無外部來源） | n/a (synthetic — no external check) | CHASING-SRC-MULTI-ARTIST-R02-回報.md | §1 R02-01 |

## SV-02 — JYP Schedule identity（sv-02-jyp-fixtures.json）

| 案 ID | 來源 URL | 核查日期 | 所引報告 | 章節 |
| --- | --- | --- | --- | --- |
| SV-02-P01 | https://twice.jype.com/notice?PgIndex=2 | 2026-12-08 | SRC-A-官方來源.md（R02 修訂版，固定提交 50b5dffd） | §3.3.1／§3.3.6 |
| SV-02-P02 | https://twice.jype.com/notice?PgIndex=2 | 2026-12-08 | SRC-A-官方來源.md（R02 修訂版，固定提交 50b5dffd） | §3.3.1／§3.3.6 |
| SV-02-P03 | https://straykids.jype.com/Mobile/Schedule | 2026-12-08 | CHASING-SRC-MULTI-ARTIST-R02-回報.md | §1 R02-02 |
| SV-02-N01 | —（合成樣本，無外部來源） | n/a (synthetic — no external check) | CHASING-SRC-MULTI-ARTIST-R02-回報.md | §1 R02-02 |
| SV-02-N02 | —（合成樣本，無外部來源） | n/a (synthetic — no external check) | R02-ERRATA.md（staging-R02-ERRATA/docs/research/2026-12-09-R02-ERRATA/R02-ERRATA.md） | §1 補正一 |

## SV-03 — aespa postponement evidence（sv-03-aespa-fixtures.json）

| 案 ID | 來源 URL | 核查日期 | 所引報告 | 章節 |
| --- | --- | --- | --- | --- |
| SV-03-P01 | https://weverse.io/aespa/notice/40306 | 2026-12-08 | CHASING-SRC-MULTI-ARTIST-R02-回報.md | §1 R02-03 |
| SV-03-P02 | https://weverse.io/aespa/notice/40307 | 2026-12-08 | CHASING-SRC-MULTI-ARTIST-R02-回報.md | §1 R02-03 |
| SV-03-P03 | https://shop.weverse.io/en/shop/JPY/artists/133/notices/15201 | 2026-12-08 | CHASING-SRC-MULTI-ARTIST-R02-回報.md | §1 R02-03 |
| SV-03-N01 | https://shop.weverse.io/en/shop/JPY/artists/133/notices/15201 | 2026-12-08 | CHASING-SRC-MULTI-ARTIST-R02-回報.md | §1 R02-03 |

## SV-04 — Berriz attribution compliance（sv-04-berriz-fixtures.json）

| 案 ID | 來源 URL | 核查日期 | 所引報告 | 章節 |
| --- | --- | --- | --- | --- |
| SV-04-P01 | https://berriz.in/en/IVE/notice/ | 2026-12-04 | R-BERRIZ-02-溯源.md | §1／§3／§6 |
| SV-04-P02 | https://berriz.in/IVE/calendar | 2026-12-04 | R-BERRIZ-02-溯源.md | §3／§6 |
| SV-04-P03 | —（合成樣本，無外部來源） | 2026-12-04 | R-BERRIZ-02-溯源.md | §4.3 |
| SV-04-N01 | —（合成樣本，無外部來源） | 2026-12-04 | R-BERRIZ-02-溯源.md | §4.4／§7 |
| SV-04-N02 | —（合成樣本，無外部來源） | n/a (synthetic — no external check) | R-BERRIZ-02-溯源.md | §4.4／§7 |

## SV-05 — Artist identity mapping（sv-05-artist-fixtures.json）

| 案 ID | 來源 URL | 核查日期 | 所引報告 | 章節 |
| --- | --- | --- | --- | --- |
| SV-05-P01 | https://musicbrainz.org/ws/2/artist/b2f2216a-d7a9-4ce0-8b8f-f494d9a8c196?inc=artist-rels+url-rels+aliases+tags&fmt=json<br>https://www.wikidata.org/w/api.php?action=wbgetentities&ids=Q109375061&props=claims&format=json | 2026-12-03 | RES-002-musicbrainz.md／RES-003-wikidata.md／SRC-B-聚合身份來源.md | RES-002 §5／RES-003 §5／SRC-B §1.6／prototype/artists-v4.json |
| SV-05-P02 | —（合成樣本，無外部來源） | 2026-12-03 | R07-03-identity-contract.md | §3 C-UUID-2R-6／§6.1 C-MERGE-2 |
| SV-05-P03 | —（合成樣本，無外部來源） | 2026-12-03 | R07-03-identity-contract.md | §3 C-ART-3 |
| SV-05-P04 | https://www.wikidata.org/w/api.php?action=wbgetentities&ids=Q109375061&props=claims&format=json | 2026-12-03 | RES-003-wikidata.md | §5 補充 |
| SV-05-N01 | —（合成樣本，無外部來源） | 2026-12-03 | R07-03-identity-contract.md | §3 C-ART-3／§6.1 C-MERGE-4 |
| SV-05-N02 | —（合成樣本，無外部來源） | 2026-12-03 | R07-03-identity-contract.md | §3 C-ART-3 |

## SV-06 — Event dedup merge cancel postpone（sv-06-event-fixtures.json）

| 案 ID | 來源 URL | 核查日期 | 所引報告 | 章節 |
| --- | --- | --- | --- | --- |
| SV-06-P01 | —（合成樣本，無外部來源） | 2026-12-04 | R-BERRIZ-02-溯源.md | §1／§6 |
| SV-06-P02 | —（合成樣本，無外部來源） | 2026-12-04 | R07-03-identity-contract.md／prototype/events-v2.json | R07-03 §4 C-EVT／events-v2 M2 |
| SV-06-P03 | —（合成樣本，無外部來源） | 2026-12-04 | prototype/events-v2.json | migration M6 |
| SV-06-P04 | —（合成樣本，無外部來源） | 2026-12-03 | R06-05-Event-Registry.md | §1.4 |
| SV-06-N01 | —（合成樣本，無外部來源） | 2026-12-03 | R06-05-Event-Registry.md | §1.2 item 5 |
| SV-06-N02 | —（合成樣本，無外部來源） | 2026-12-03 | UI-DATA-CONTRACT-v3.md | §2A／UI 規則 |

## 既有報告存放位置（研究目錄 `~/workspace/research/chasing-res-001-004/`）

- `SRC-A-官方來源.md`／`SRC-B-聚合身份來源.md`：R01 原文（根目錄）；R02 修訂版見 `staging-R02/docs/research/2026-12-08-R02/`。
- `CHASING-SRC-MULTI-ARTIST-R02-回報.md`：R02 主回報（根目錄）。
- `R02-ERRATA.md`：`staging-R02-ERRATA/docs/research/2026-12-09-R02-ERRATA/R02-ERRATA.md`。
- `R-BERRIZ-02-溯源.md`、`R-BERRIZ-02-事件清單.csv`：Berriz 溯源（根目錄）。
- `RES-002-musicbrainz.md`、`RES-003-wikidata.md`、`R06-05-Event-Registry.md`、`R07-03-identity-contract.md`、`UI-DATA-CONTRACT-v3.md`：根目錄。
- `prototype/artists-v4.json`、`prototype/events-v2.json`：原型（根目錄 `prototype/`）。

## 注意：R02-04 的引用錯誤不得沿用

- R02 主回報 §1 R02-04 關於 DECISIONS.md「全文 916 行」「D84–D112 位於 L842–916」「D11 於 L574／L597／L676／L913」的說法，已由 R02-ERRATA 證偽（固定 Blob 親自重算為 493 行，D84–D112 位於 L456–L491）。本輪不引用 R02-04 的行號主張；SV-02 僅引用 ERRATA 的證據分層結論。

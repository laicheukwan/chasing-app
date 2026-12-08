# SV-MANIFEST — CHASING-SRC-VALIDATION-R01-A

- 任務：CHASING-SRC-VALIDATION-R01-A（離線資料驗證）
- 研究日期：2026-12-09
- 基線：`381431421be29d197f67ab52f4860266209ce39b`（research/data-sources，R02-ERRATA 固定提交）
- 目標路徑：`docs/research/2026-12-09-SRC-VALIDATION-R01-A/`（research/data-sources 分支）
- 狀態：RESEARCHED / PENDING REVIEW（自報完成，不等於 PM 驗收通過）

## 檔案清單（SHA-256／位元組數）

| 檔案 | 位元組 | SHA-256 |
| --- | ---: | --- |
| sv-01-ticketmaster-fixtures.json | 7976 | `fcd4769dc903b56bdcc304134c93dde6408324a0ad332954bcaa5b6182182fd6` |
| sv-02-jyp-fixtures.json | 7215 | `6baa89ecb8e32e616a8791980ad97610ded6bf997d0346abe80dd346ff495f1b` |
| sv-03-aespa-fixtures.json | 6216 | `93a09b085fa0f404ae17f9d92faca0edeb441230e95688eb7cc010cf8e290dd0` |
| sv-04-berriz-fixtures.json | 7229 | `2a256984ba061abb21d469ab39b371faaf94f640cc7b110d5efc50c4ed60a038` |
| sv-05-artist-fixtures.json | 8314 | `7c8e34ad4c7773cc7a461a591e75a17d0bbb333002ac4c22032b0916002316f0` |
| sv-06-event-fixtures.json | 8326 | `a59871ee8277ebdfe66d705625d1611bcbedaffd3b22574e3bf4bc4a204f3f6f` |
| SV-EXPECTED-MATRIX.md | 11627 | `fc1349767c0807866f7631359438dee6ee5b051fb7d8993e3e88944a909198d4` |
| SV-SOURCE-INDEX.md | 6964 | `d6e40792240719aec32f3b133c940d99d9c60efb9e3ac4a4c5a2f5128185a8b0` |

**合計（8 檔）：63867 bytes。**

## 備註

- 本 manifest 覆蓋 6 檔夾具＋預期矩陣＋來源索引。主回報 `CHASING-SRC-VALIDATION-R01-A-回報.md` 及產生腳本 `build-sv-fixtures.py` 不列入本 manifest（主回報含本 manifest 的 SHA，自指故除外；產生腳本留於 staging 區供追溯，不推送）。
- 推送後須以 connector 逐檔讀回新提交的 blob SHA，與上表 SHA-256 核對一致（blob SHA-1 與 SHA-256 為不同雜湊，核對時以讀回內容重算 SHA-256 為準）。
- 夾具 JSON 以 `json.dumps(..., ensure_ascii=False, indent=2)` 生成，不加 sort_keys，頂層鍵順序為 schema_version、task_id、category、category_name、research_date、baseline_commit、branch、scope_note、cases；每案鍵順序為 id、category、sample_type、title、raw_fields、source_evidence、expected、reject_reason、pass_condition。

# SV-EXPECTED-MATRIX — CHASING-SRC-VALIDATION-R01-A 預期結果矩陣

- 任務：CHASING-SRC-VALIDATION-R01-A（離線資料驗證）
- 研究日期：2026-12-09
- 基線：`381431421be29d197f67ab52f4860266209ce39b`（research/data-sources，R02-ERRATA 固定提交）
- 狀態：RESEARCHED / PENDING REVIEW（自報完成，不等於 PM 驗收通過）

## 判定規則

- **PASS**：實作輸出與該案 `expected` 逐項一致，且未觸犯 `reject_reason` 所禁的行為。
- **FAIL**：輸出與 `expected` 任一項不符，或出現 `reject_reason` 所禁的行為（例如把售票結束寫入參與截止、把日期充當來源 ID、以串流延期推斷線下延期、猜測來源歸屬）。
- 正例（-P）測正確映射；反例（-N）測錯誤映射被拒絕。反例的 `expected` 為正確輸出（多為 null／UNVERIFIED／保留原狀），`reject_reason` 為被禁的錯誤輸出。
- 未知資訊一律為 UNKNOWN／UNVERIFIED／null，不得猜測填補；合成樣本（synthetic）僅測邊界行為，不得當作真實事件寫入正式資料。

## SV-01 — Ticketmaster field mapping（sv-01-ticketmaster-fixtures.json）

正例 2／反例 2；Ticketmaster Discovery API sales/public + sales/presales mapping; participation_deadline_utc accepts only independent registration/lottery deadline evidence, else null. Never present a sale end as a participation deadline.

| 案 ID | 類型 | 樣本 | 預期結果摘要 | 判定條件 |
| --- | --- | --- | --- | --- |
| SV-01-P01 | 正例 | real_historical | {"ticket_sale_starts_at_local": "2025-10-09T15:00:00", "ticket_sale_ends_at_utc": null, "presale_window": {"start": "2025-10-09T11:00:00", "end": "2025-10-09T14:00:00"}, "partic… | PASS iff participation_deadline_utc is null AND public start maps to sale start (not deadline) AND presale 11:00–14:00 maps to presale window. |
| SV-01-P02 | 正例 | real_historical | {"ticket_sale_starts_at_local": "2026-05-06T15:00:00", "presale_window": null, "participation_deadline_utc": null, "mapping_rule": "Absent presales data stays null/UNKNOWN; it i… | PASS iff ticket sale start = 2026-05-06T15:00 local AND presale window is null AND participation_deadline_utc is null. |
| SV-01-N01 | 反例 | synthetic | {"ticket_sale_starts_at_utc": "2026-06-01T10:00:00Z", "ticket_sale_ends_at_utc": "2026-06-01T19:00:00Z", "presale_window": {"start": "2026-05-30T10:00:00Z", "end": "2026-05-31T1… | PASS iff the implementation outputs participation_deadline_utc null and REJECTS the wrong mapping above. |
| SV-01-N02 | 反例 | synthetic | {"ticket_sale_starts_at_utc": "2026-07-15T12:00:00Z", "ticket_sale_ends_at_utc": "2026-07-20T12:00:00Z", "presale_window": null, "participation_deadline_utc": null} | PASS iff presale window is null and participation_deadline_utc is null. |

## SV-02 — JYP Schedule identity（sv-02-jyp-fixtures.json）

正例 3／反例 2；Observable page layer vs underlying HTML/data layer kept separate; source_record_id null when no native stable ID is observable; dates never stand in for source_record_id; derived dedup fingerprints described separately from native IDs.

| 案 ID | 類型 | 樣本 | 預期結果摘要 | 判定條件 |
| --- | --- | --- | --- | --- |
| SV-02-P01 | 正例 | real_historical | {"source_record_id": "1441", "source_id": "twice-jyp-notice", "id_stable": true, "id_scope": "Notice only"} | PASS iff source_record_id = '1441'. |
| SV-02-P02 | 正例 | real_historical | {"source_record_id": "1440", "source_id": "twice-jyp-notice", "id_stable": true, "id_scope": "Notice only", "distinct_from": "SV-02-P01 (1441 is a separate record, same title)"} | PASS iff source_record_id = '1440' and it is not merged with 1441 on title alone. |
| SV-02-P03 | 正例 | real_historical | {"source_record_id": null, "observable_layer": "calendar skeleton + legend only", "underlying_html_data_layer": "UNVERIFIED", "rule": "No observable event-level ID; do not claim… | PASS iff source_record_id is null AND the underlying layer is reported UNVERIFIED (not 'no ID exists'). |
| SV-02-N01 | 反例 | synthetic | {"source_record_id": null, "derived_dedup_fingerprint": "may exist separately, labelled derived, e.g. jyp-schedule:twice:2026-10:popup (illustrative only)", "rule": "A derived f… | PASS iff source_record_id is null and the date-as-ID value is rejected. |
| SV-02-N02 | 反例 | synthetic | {"source_record_id": null, "underlying_html_data_layer": "UNVERIFIED", "rule": "Observable-layer absence is not data-layer non-existence."} | PASS iff the implementation reports underlying layer UNVERIFIED and rejects the absolute claim. |

## SV-03 — aespa postponement evidence（sv-03-aespa-fixtures.json）

正例 3／反例 1；Offline FAN MEETING (Weverse 40306/40307, 11/28-29) vs online delayed-streaming reschedule (Weverse Shop 15201, 12/1->12/5) kept separate; a streaming postponement never implies an offline postponement.

| 案 ID | 類型 | 樣本 | 預期結果摘要 | 判定條件 |
| --- | --- | --- | --- | --- |
| SV-03-P01 | 正例 | real_historical | {"offline_event": {"status": "held", "postponed": false}, "postponement_evidence": null} | PASS iff offline event is held/not postponed and no postponement evidence is attached from 40306. |
| SV-03-P02 | 正例 | real_historical | {"offline_event": {"status": "held", "postponed": false}, "postponement_evidence": null, "ticketing": {"platform": "Melon Ticket Global", "prodId": "214159"}} | PASS iff offline event is held/not postponed and prodId 214159 is recorded as ticketing evidence only. |
| SV-03-P03 | 正例 | real_historical | {"streaming_session": {"status": "postponed", "old": "2026-12-01T08:00+09:00", "new": "2026-12-05T08:00+09:00"}, "offline_event": {"status": "held", "postponed": false}, "rule":… | PASS iff streaming session is postponed 12/1→12/5 AND offline event remains held/not postponed. |
| SV-03-N01 | 反例 | synthetic | null | PASS iff the implementation rejects the offline-postponement claim and keeps the offline event held. |

## SV-04 — Berriz attribution compliance（sv-04-berriz-fixtures.json）

正例 3／反例 2；tokenClash merge, auto-berriz-* source marking, Batch 1 / Batch 2 traceability, attribution gaps; unknown sources marked UNVERIFIED, never guessed.

| 案 ID | 類型 | 樣本 | 預期結果摘要 | 判定條件 |
| --- | --- | --- | --- | --- |
| SV-04-P01 | 正例 | real_historical | {"disposition": "merged_removed", "merged_into": "ive-pubg-1202", "history_retains_original_id": true, "survivor_source": "NOT Berriz (ticket_url is seoulvibes.net); must not be… | PASS iff disposition is merged_removed into ive-pubg-1202, original ID retained in history, and survivor is NOT labelled Berriz-sourced. |
| SV-04-P02 | 正例 | real_historical | {"disposition": "survived", "source": "berriz-calendar", "source_record_id_retained": true} | PASS iff the calendar record survives with its auto-berriz-cal-* ID and berriz-calendar source retained. |
| SV-04-P03 | 正例 | real_historical | {"source_attribution": "berriz-calendar (manual backfill)", "verification": "VERIFIED"} | PASS iff the 35 Batch 1 records are attributable to Berriz (manual backfill) as VERIFIED. |
| SV-04-N01 | 反例 | real_historical | {"source_attribution": "UNVERIFIED"} | PASS iff source attribution is UNVERIFIED and no bulk Berriz label or bulk removal is applied. |
| SV-04-N02 | 反例 | synthetic | {"source_attribution": "UNVERIFIED"} | PASS iff source attribution is UNVERIFIED and the guessed attribution is rejected. |

## SV-05 — Artist identity mapping（sv-05-artist-fixtures.json）

正例 4／反例 2；UUID is the permanent association key; slug/MBID/QID/alias are the mapping layer; rename does not break identity; both external IDs missing is still creatable but unverified; MBID/QID format and uniqueness.

| 案 ID | 類型 | 樣本 | 預期結果摘要 | 判定條件 |
| --- | --- | --- | --- | --- |
| SV-05-P01 | 正例 | real_historical | {"identity_key": "uuid (permanent association key)", "mapping_layer": ["slug", "mbid", "qid", "aliases"], "verification_status": "verified", "mbid_format": "UUID v4", "qid_forma… | PASS iff uuid is the identity key, slug/MBID/QID/aliases are mapping-layer only, and verification_status is verified. |
| SV-05-P02 | 正例 | synthetic | {"artist_uuid": "22222222-2222-4222-8222-222222222222 (unchanged)", "previous_ids": [{"field": "artist_id", "old_value": "synth-group"}, {"field": "name", "old_value": "Synth Gr… | PASS iff uuid is unchanged, old slug/name are retained in previous_ids/aliases, and associations still resolve via uuid. |
| SV-05-P03 | 正例 | synthetic | {"creatable": true, "verification_status": "unverified", "rule": "Missing fields are null, never empty strings."} | PASS iff the record is creatable with verification_status unverified and both external IDs null. |
| SV-05-P04 | 正例 | real_historical | {"musicbrainz_mbid": "b2f2216a-d7a9-4ce0-8b8f-f494d9a8c196", "rule": "Take the unqualified / preferred-rank P434 statement; never take the first value blindly."} | PASS iff MBID = b2f2216a-… and the subunit MBID 985ff2f8-… is not stored as the group MBID. |
| SV-05-N01 | 反例 | synthetic | null | PASS iff the second record is rejected (or held for human review) and no auto-merge occurs. |
| SV-05-N02 | 反例 | synthetic | null | PASS iff both malformed IDs are rejected. |

## SV-06 — Event dedup merge cancel postpone（sv-06-event-fixtures.json）

正例 4／反例 2；Event + Session layering, multi-session, split, merge retaining history and old IDs, dedup relations, cancellation layering (Event vs Session).

| 案 ID | 類型 | 樣本 | 預期結果摘要 | 判定條件 |
| --- | --- | --- | --- | --- |
| SV-06-P01 | 正例 | real_historical | {"survivor_keeps_event": true, "absorbed_id_retained_in": "history / merged_from", "physical_deletion": false, "survivor_source_relabelled": false} | PASS iff survivor keeps the event, absorbed ID is retained in history/merged_from, nothing is physically deleted, and survivor is not relabelled Berriz. |
| SV-06-P02 | 正例 | synthetic | {"model": "one Event + two Sessions", "rule": "Each Session has its own permanent session_uuid; sessions must not be collapsed into one, and must not be split into unrelated Eve… | PASS iff one Event holds two Sessions with distinct session_uuids linked by tour_id. |
| SV-06-P03 | 正例 | synthetic | {"original_session": {"status": "split", "retained": true}, "new_sessions": [{"split_from": "99999999-9999-4999-9999-999999999991"}, {"split_from": "99999999-9999-4999-9999-9999… | PASS iff original Session is retained with status split and each new Session carries split_from. |
| SV-06-P04 | 正例 | synthetic | {"event_uuid": "aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa (unchanged)", "starts_at_utc": "2026-12-13T10:00:00Z", "history_appended": {"type": "postponed", "old_date": "2026-12-06T10:… | PASS iff event_uuid is unchanged, starts_at_utc is updated, and history holds the postponed entry with the old date. |
| SV-06-N01 | 反例 | synthetic | null | PASS iff the two events remain separate. |
| SV-06-N02 | 反例 | synthetic | {"sessions": [{"session_id": "day1", "status": "cancelled"}, {"session_id": "day2", "status": "active"}], "event_status": "active", "rule": "A single-session cancellation must n… | PASS iff Event stays active while only day1 Session is cancelled. |

## 合計

- 共 30 案：正例 19、反例 11；真實歷史樣本 15、合成樣本 15。
- 每類正反例皆 ≥1（SV-01 2/2、SV-02 3/2、SV-03 3/1、SV-04 3/2、SV-05 4/2、SV-06 4/2）。

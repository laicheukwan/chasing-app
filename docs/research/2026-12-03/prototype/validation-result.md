# artists.json 原型驗證結果

- 任務 ID：CHASING-RES-005
- 研究日期：2026-12-03
- 驗證腳本：validate_artists.py
- 驗證對象：artists.json（schema_version res-005-prototype-1）
- 結果：116 項檢查，全部通過，失敗 0 項。

```
PASS  record_count_is_7 — 共 7 筆
PASS  schema_version — res-005-prototype-1
PASS  task_id — CHASING-RES-005
PASS  status_not_approved — RESEARCHED / PENDING REVIEW
PASS  artist_id_unique — ive,anyujin,gaeul,wonyoung,liz,rei,leeseo
PASS  artist_id_slug_format — ive,anyujin,gaeul,wonyoung,liz,rei,leeseo
PASS  uuid_unique
PASS  uuid_format
PASS  uuid_differs_from_slug
PASS  mbid_unique_nonnull — 7 個非空 MBID
PASS  mbid_format
PASS  qid_unique_nonnull — 7 個非空 QID
PASS  qid_format
PASS  all_7_have_mbid_and_qid — MBID 7/7，QID 7/7
PASS  type_values — {'person', 'group'}
PASS  exactly_1_group_6_persons — 團體 1、成員 6
PASS  group_members_match_persons — 團體 members=['anyujin', 'gaeul', 'wonyoung', 'liz', 'rei', 'leeseo']
PASS  person_member_of_consistent
PASS  group_member_of_empty
PASS  names_en_ko_present[ive]
PASS  verification_status_enum[ive]
PASS  verified_at_present[ive]
PASS  sources_present[ive]
PASS  external_id_not_empty_string[ive.apple_music_artist_id]
PASS  external_id_not_empty_string[ive.instagram_handle]
PASS  external_id_not_empty_string[ive.instagram_handle_note]
PASS  external_id_not_empty_string[ive.melon_artist_id]
PASS  external_id_not_empty_string[ive.musicbrainz_mbid]
PASS  external_id_not_empty_string[ive.spotify_artist_id]
PASS  external_id_not_empty_string[ive.wikidata_qid]
PASS  external_id_not_empty_string[ive.x_handle]
PASS  external_id_not_empty_string[ive.youtube_channel_id]
PASS  names_en_ko_present[anyujin]
PASS  verification_status_enum[anyujin]
PASS  verified_at_present[anyujin]
PASS  sources_present[anyujin]
PASS  dob_iso_format[anyujin] — 2003-09-01
PASS  external_id_not_empty_string[anyujin.apple_music_artist_id]
PASS  external_id_not_empty_string[anyujin.instagram_handle]
PASS  external_id_not_empty_string[anyujin.melon_artist_id]
PASS  external_id_not_empty_string[anyujin.musicbrainz_mbid]
PASS  external_id_not_empty_string[anyujin.spotify_artist_id]
PASS  external_id_not_empty_string[anyujin.wikidata_qid]
PASS  external_id_not_empty_string[anyujin.x_handle]
PASS  external_id_not_empty_string[anyujin.youtube_channel_id]
PASS  names_en_ko_present[gaeul]
PASS  verification_status_enum[gaeul]
PASS  verified_at_present[gaeul]
PASS  sources_present[gaeul]
PASS  dob_iso_format[gaeul] — 2002-09-24
PASS  external_id_not_empty_string[gaeul.apple_music_artist_id]
PASS  external_id_not_empty_string[gaeul.instagram_handle]
PASS  external_id_not_empty_string[gaeul.melon_artist_id]
PASS  external_id_not_empty_string[gaeul.musicbrainz_mbid]
PASS  external_id_not_empty_string[gaeul.spotify_artist_id]
PASS  external_id_not_empty_string[gaeul.wikidata_qid]
PASS  external_id_not_empty_string[gaeul.x_handle]
PASS  external_id_not_empty_string[gaeul.youtube_channel_id]
PASS  names_en_ko_present[wonyoung]
PASS  verification_status_enum[wonyoung]
PASS  verified_at_present[wonyoung]
PASS  sources_present[wonyoung]
PASS  dob_iso_format[wonyoung] — 2004-08-31
PASS  external_id_not_empty_string[wonyoung.apple_music_artist_id]
PASS  external_id_not_empty_string[wonyoung.instagram_handle]
PASS  external_id_not_empty_string[wonyoung.melon_artist_id]
PASS  external_id_not_empty_string[wonyoung.musicbrainz_mbid]
PASS  external_id_not_empty_string[wonyoung.spotify_artist_id]
PASS  external_id_not_empty_string[wonyoung.wikidata_qid]
PASS  external_id_not_empty_string[wonyoung.x_handle]
PASS  external_id_not_empty_string[wonyoung.youtube_channel_id]
PASS  names_en_ko_present[liz]
PASS  verification_status_enum[liz]
PASS  verified_at_present[liz]
PASS  sources_present[liz]
PASS  dob_iso_format[liz] — 2004-11-21
PASS  external_id_not_empty_string[liz.apple_music_artist_id]
PASS  external_id_not_empty_string[liz.instagram_handle]
PASS  external_id_not_empty_string[liz.melon_artist_id]
PASS  external_id_not_empty_string[liz.musicbrainz_mbid]
PASS  external_id_not_empty_string[liz.spotify_artist_id]
PASS  external_id_not_empty_string[liz.wikidata_qid]
PASS  external_id_not_empty_string[liz.x_handle]
PASS  external_id_not_empty_string[liz.youtube_channel_id]
PASS  names_en_ko_present[rei]
PASS  verification_status_enum[rei]
PASS  verified_at_present[rei]
PASS  sources_present[rei]
PASS  dob_iso_format[rei] — 2004-02-03
PASS  external_id_not_empty_string[rei.apple_music_artist_id]
PASS  external_id_not_empty_string[rei.instagram_handle]
PASS  external_id_not_empty_string[rei.melon_artist_id]
PASS  external_id_not_empty_string[rei.musicbrainz_mbid]
PASS  external_id_not_empty_string[rei.spotify_artist_id]
PASS  external_id_not_empty_string[rei.wikidata_qid]
PASS  external_id_not_empty_string[rei.x_handle]
PASS  external_id_not_empty_string[rei.youtube_channel_id]
PASS  names_en_ko_present[leeseo]
PASS  verification_status_enum[leeseo]
PASS  verified_at_present[leeseo]
PASS  sources_present[leeseo]
PASS  dob_iso_format[leeseo] — 2007-02-21
PASS  external_id_not_empty_string[leeseo.apple_music_artist_id]
PASS  external_id_not_empty_string[leeseo.instagram_handle]
PASS  external_id_not_empty_string[leeseo.melon_artist_id]
PASS  external_id_not_empty_string[leeseo.musicbrainz_mbid]
PASS  external_id_not_empty_string[leeseo.spotify_artist_id]
PASS  external_id_not_empty_string[leeseo.wikidata_qid]
PASS  external_id_not_empty_string[leeseo.x_handle]
PASS  external_id_not_empty_string[leeseo.youtube_channel_id]
PASS  legacy_ids_unique — s1,s2,s3,s4,s5,s6,s7,s8,s9,s10
PASS  legacy_s1_maps_to_ive
PASS  members_have_no_legacy_id
PASS  external_id_missing_still_allowed — 原型中存在 null 的外部 ID，仍可建檔
PASS  mbid_matches_res002_verified_values
PASS  qid_matches_e1_verified_values

共 116 項檢查，通過 116 項，失敗 0 項。
```

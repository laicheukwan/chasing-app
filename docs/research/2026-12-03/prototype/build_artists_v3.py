#!/usr/bin/env python3
"""CHASING-RES-007-A：由 artists-v2.json 生成 artists-v3.json。

規則（R07-01）：
- 七個 UUID 由 v2 逐字繼承，不得重新分配、不得手打：全程以程式對照 slug->uuid。
- 關聯鍵改為 uuid：members / member_of 由 slug 改填 uuid。
- slug（artist_id）、MBID、QID、alias 改為映射層：artist_id 欄位保留作人類可讀代碼；
  legacy_mapping 每條補 uuid（已驗證者填入，s2-s10 未驗證者為 null，不得編造）。
- redirects 形狀改為 v3：merged_from / redirect_to（slug，顯示層）＋
  merged_from_uuid / redirect_to_uuid（關聯鍵）；v3 原型七筆皆無 redirects 內容，僅定義形狀。
- 其餘已驗證事實值（MBID、QID、出生日期、姓名、aliases、sources 等）逐字保留。
- 只寫 research 目錄內的 prototype/artists-v3.json，不碰正式檔案。
用法：python3 build_artists_v3.py
"""
import json
from pathlib import Path

HERE = Path(__file__).parent
SRC = HERE / "artists-v2.json"
DST = HERE / "artists-v3.json"

v2 = json.loads(SRC.read_text(encoding="utf-8"))
slug_to_uuid = {a["artist_id"]: a["uuid"] for a in v2["artists"]}
assert len(slug_to_uuid) == 7, "v2 應為 7 筆"
# 七個 UUID 必須與 v2 逐字相同（此處由程式讀取，不手打）
EXPECTED = {
    "ive": "6a5d3421-d604-446d-9d8b-e2d5de08166a",
    "anyujin": "aedcfac7-7016-4e6b-a1f3-67cdd6784bba",
    "gaeul": "a407dc12-5774-441d-8e92-d43190abed2c",
    "wonyoung": "525d91b9-6238-44d9-a597-26125237356b",
    "liz": "ee1de04d-5064-4017-8663-9ccc9a66b048",
    "rei": "e861d2ce-a42e-47ca-b99d-efe3f5a62efa",
    "leeseo": "80ca3b72-1148-4f79-9839-a4e16260fa8e",
}
assert slug_to_uuid == EXPECTED, f"v2 UUID 與預期不符：{slug_to_uuid}"

artists = []
for a in v2["artists"]:
    b = dict(a)  # 淺拷貝後逐欄改寫
    # 關聯鍵改為 uuid（members / member_of 由 slug 對照轉換）
    b["members"] = [slug_to_uuid[s] for s in a["members"]]
    b["member_of"] = [slug_to_uuid[s] for s in a["member_of"]]
    # identity_checks：slug 關聯檢查改為 uuid 關聯檢查
    ic = dict(a["identity_checks"])
    ic.pop("members_use_artist_id", None)
    ic.pop("member_of_use_artist_id", None)
    ic["members_use_uuid"] = True
    ic["member_of_use_uuid"] = True
    ic["slug_mapping_consistent"] = True
    b["identity_checks"] = ic
    artists.append(b)

# legacy_mapping：補 uuid，已驗證者填入，未驗證 s2-s10 為 null（不得編造）
legacy = []
for m in v2["legacy_mapping"]["mapping"]:
    entry = dict(m)
    entry["uuid"] = slug_to_uuid.get(m["artist_id"])
    if entry["uuid"] is None:
        entry["uuid_note"] = "未驗證佔位：該團尚未實查 MBID／QID，未分配 uuid，不得寫入正式 data/artists.json。"
    legacy.append(entry)

v3 = dict(v2)
v3["artists"] = artists
v3["schema_version"] = "res-007-r07-01-prototype-3"
v3["task_id"] = "CHASING-RES-007-A"
v3["based_on_schema_version"] = "res-006-r06-01-prototype-2"
v3["based_on_task_id"] = "CHASING-RES-006-R06-01"
v3["research_date"] = "2026-12-04"
v3["status"] = "RESEARCHED / PENDING REVIEW"
v3["branch"] = "research/data-sources"
v3["baseline_commit"] = "868162299feda772205f27cf99b6023d06241bda"
v3["benchmark_commit"] = "c39e861b9d6b555f653cf67d61e9cf6e1e8b474e"
v3["scope"] = ("IVE 團體＋六名成員，共七筆。獨立靜態 JSON 原型，僅供研究與 UI 原型使用；"
               "未修改正式 data/artists.json（該檔案尚未建立），未修改任何正式 schema。")
v3["association_rule"] = (
    "關聯一律用 uuid（UUID v4 永久關聯鍵）。members、member_of、subunit 的 part_of、"
    "Event.artist_ids、legacy_mapping 的 uuid 及 user_follows / posts 的 star_id 值域皆為 uuid；"
    "artist_id slug、MBID、QID、alias 為映射層，只作人類可讀代碼與外部對照，不得作關聯值。"
    "（v3 變更：v2 的關聯鍵為 artist_id slug；改為 uuid 的決定見 R07-01 §2，"
    "正式採用前須 PM 定案，v3 僅為研究原型。）"
)
v3["uuid_role"] = (
    "uuid 為永久關聯鍵：每筆必填、UUID v4、全域唯一、與藝人一一對應；一經分配永久不變，"
    "改名、合併、外部 ID 變更皆不改 uuid。所有機器關聯（members／member_of／Event.artist_ids／"
    "legacy_mapping／user_follows／posts）皆以 uuid 為值。顯示層仍用 artist_id slug 與姓名，"
    "uuid 不對外顯示為身份，但關聯欄位內不再隱藏。"
)
v3["slug_role"] = (
    "artist_id slug 為映射層人類可讀代碼：小寫 ASCII，一經分配原則上永久不變（改名不改 slug）；"
    "僅在 slug 化規則定案後須更正時才可變更，舊 slug 移入 redirects（附 redirect_to_uuid），"
    "uuid 不變。slug 出現在顯示、除錯、日誌與人工書寫的參照中，機器關聯一律解析為 uuid。"
)
v3["mapping_layer"] = {
    "artist_id_slug": "映射層：人類可讀代碼，顯示／除錯用；機器關聯須解析為 uuid。",
    "musicbrainz_mbid": "映射層：外部對照，可變更（社群合併／拆分時更新，舊值移入 previous_ids），不得作關聯值。",
    "wikidata_qid": "映射層：外部對照，同上。",
    "aliases": "映射層：別名／舊名，搜尋用，不得作識別碼。",
    "legacy_star_id": "映射層：舊前端 s1-s10 序號，遷移期對照鍵，不得反向用作藝人身份。",
}
v3["legacy_mapping"] = dict(v2["legacy_mapping"])
v3["legacy_mapping"]["mapping"] = legacy
v3["legacy_mapping"]["r07_01_note"] = (
    "R07-01 補正：legacy_mapping 每條補 uuid 欄位（已驗證者填入，s2-s10 未驗證者為 null）；"
    "artist_id 欄位保留為 slug 顯示標籤，值域仍為 slug；遷移時以 uuid 為準，"
    "legacy_star_id 只作遷移期對照鍵。"
)
v3["merge_and_redirect_policy"] = dict(v2["merge_and_redirect_policy"])
v3["merge_and_redirect_policy"]["r07_01_note"] = (
    "R07-01 補正：redirects 每項須含 redirect_to_uuid（關聯鍵）與 redirect_to（slug，顯示標籤），"
    "兩者須指向同一筆；merged_from 亦同（merged_from_uuid＋merged_from）。被合併筆的 uuid 永久保留、"
    "不重新分配、不刪除；其 MBID／QID 須清空並移入 previous_ids；重定向鏈終點須為現存 active 紀錄。"
)
v3["r07_01_changes"] = [
    "關聯鍵由 artist_id slug 改為 uuid：members／member_of 由 slug 改填 uuid（程式對照轉換）。",
    "七個 UUID 由 v2 逐字繼承，未重新分配（程式斷言核對，非手打）。",
    "新增 slug_role 與 mapping_layer：slug、MBID、QID、alias、legacy_star_id 明確為映射層。",
    "legacy_mapping 每條補 uuid 欄位：ive 填入 6a5d3421-d604-446d-9d8b-e2d5de08166a，s2-s10 未驗證者為 null。",
    "merge_and_redirect_policy 新增 r07_01_note：redirects 須同時含 uuid 與 slug，兩者須指向同一筆。",
    "identity_checks：members_use_artist_id／member_of_use_artist_id 改為 members_use_uuid／member_of_use_uuid，新增 slug_mapping_consistent。",
    "schema_version 升級為 res-007-r07-01-prototype-3，task_id 改為 CHASING-RES-007-A，新增 benchmark_commit。",
    "未改動任何已驗證事實值：七筆的 artist_id、uuid、MBID、QID、出生日期、姓名、aliases、sources、license_notes、debut_date_candidates 皆與 v2 逐字相同。",
    "v2 的 association_rule 原文見 R07-01 §2 對照表（已被取代，僅供追溯）。",
]
v3["pending_items"] = list(v2.get("pending_items", [])) + [
    "UUID 作永久關聯鍵的正式採用待 PM 定案（v3 僅為研究原型；正式切換涉及 user_follows／posts／Event.artist_ids 的遷移，見 R07-01 §5）。",
    "既有 14 個夾具的 expected_failed_rules 為 v2 規則編號（檔案凍結未改）；v3 下 FX-10／FX-11／FX-12 的觸發規則已變更，verdict 不變，見 R07-04 §2。",
    "D05／D06「永久 UUID 契約」的定義在分支 DECISIONS.md、R02 報告、RES-006 文件中查無（SEC-09 前置關卡同一發現）；v3 的 UUID 關聯鍵規則以本任務書為依據，非已驗證 PM 決策，見 R07-01 §2。",
]
# 保留 v2 的 r06_01_changes 供追溯，v3 不刪除歷史
DST.write_text(json.dumps(v3, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
print(f"wrote {DST}")
for a in artists:
    print(f"{a['artist_id']:10s} uuid={a['uuid']} members={a['members']} member_of={a['member_of']}")

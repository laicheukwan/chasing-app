#!/usr/bin/env python3
"""CHASING-RES-005：藝人身份原型 artists.json 格式及身份校驗腳本。

用法：python3 validate_artists.py [artists.json 路徑]
只做唯讀校驗，不寫入、不改檔。退出碼 0 為全部通過，1 為有失敗。
"""
import json
import re
import sys
from pathlib import Path

UUID_RE = re.compile(r"^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$")
MBID_RE = UUID_RE
QID_RE = re.compile(r"^Q\d+$")
SLUG_RE = re.compile(r"^[a-z0-9]+(-[a-z0-9]+)*$")
ISO_DATE_RE = re.compile(r"^\d{4}-\d{2}-\d{2}$")

CHECKS = []  # (name, ok, detail)


def check(name, ok, detail=""):
    CHECKS.append((name, bool(ok), detail))
    return bool(ok)


def main():
    path = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).parent / "artists.json"
    data = json.loads(path.read_text(encoding="utf-8"))
    artists = data["artists"]

    check("record_count_is_7", len(artists) == 7, f"共 {len(artists)} 筆")
    check("schema_version", data.get("schema_version") == "res-005-prototype-1", str(data.get("schema_version")))
    check("task_id", data.get("task_id") == "CHASING-RES-005", str(data.get("task_id")))
    check("status_not_approved", data.get("status") == "RESEARCHED / PENDING REVIEW", str(data.get("status")))

    ids = [a["artist_id"] for a in artists]
    check("artist_id_unique", len(ids) == len(set(ids)), ",".join(ids))
    check("artist_id_slug_format", all(SLUG_RE.match(i) for i in ids), ",".join(ids))

    uuids = [a["uuid"] for a in artists]
    check("uuid_unique", len(uuids) == len(set(uuids)))
    check("uuid_format", all(UUID_RE.match(u) for u in uuids))
    check("uuid_differs_from_slug", all(a["uuid"] != a["artist_id"] for a in artists))

    mbids = [a["external_ids"]["musicbrainz_mbid"] for a in artists if a["external_ids"].get("musicbrainz_mbid")]
    check("mbid_unique_nonnull", len(mbids) == len(set(mbids)), f"{len(mbids)} 個非空 MBID")
    check("mbid_format", all(MBID_RE.match(m) for m in mbids))

    qids = [a["external_ids"]["wikidata_qid"] for a in artists if a["external_ids"].get("wikidata_qid")]
    check("qid_unique_nonnull", len(qids) == len(set(qids)), f"{len(qids)} 個非空 QID")
    check("qid_format", all(QID_RE.match(q) for q in qids))
    check("all_7_have_mbid_and_qid", len(mbids) == 7 and len(qids) == 7, f"MBID {len(mbids)}/7，QID {len(qids)}/7")

    types = {a["artist_id"]: a["type"] for a in artists}
    check("type_values", set(types.values()) <= {"group", "person", "subunit"}, str(set(types.values())))
    group = next(a for a in artists if a["type"] == "group")
    persons = [a for a in artists if a["type"] == "person"]
    check("exactly_1_group_6_persons", len(persons) == 6, f"團體 1、成員 {len(persons)}")
    check("group_members_match_persons",
          sorted(group["members"]) == sorted(p["artist_id"] for p in persons),
          f"團體 members={group['members']}")
    check("person_member_of_consistent",
          all(p["member_of"] == ["ive"] for p in persons))
    check("group_member_of_empty", group["member_of"] == [])

    for a in artists:
        check(f"names_en_ko_present[{a['artist_id']}]",
              bool(a["names"].get("en")) and bool(a["names"].get("ko")))
        check(f"verification_status_enum[{a['artist_id']}]",
              a["verification_status"] in {"verified", "partial", "unverified"})
        check(f"verified_at_present[{a['artist_id']}]", bool(a.get("verified_at")))
        check(f"sources_present[{a['artist_id']}]", len(a.get("sources", [])) >= 1)
        dob = a.get("date_of_birth")
        if dob is not None:
            check(f"dob_iso_format[{a['artist_id']}]", bool(ISO_DATE_RE.match(dob)), str(dob))
        # 不確定資料必須留空（null），不得用空字串假裝有值
        for key, val in a["external_ids"].items():
            check(f"external_id_not_empty_string[{a['artist_id']}.{key}]", val != "")

    legacy = data["legacy_mapping"]["mapping"]
    legacy_ids = [m["legacy_star_id"] for m in legacy]
    check("legacy_ids_unique", len(legacy_ids) == len(set(legacy_ids)), ",".join(legacy_ids))
    check("legacy_s1_maps_to_ive",
          any(m["legacy_star_id"] == "s1" and m["artist_id"] == "ive" for m in legacy))
    check("members_have_no_legacy_id", data["legacy_mapping"]["members_have_no_legacy_id"] is True)
    check("external_id_missing_still_allowed",
          any(v is None for a in artists for v in a["external_ids"].values()),
          "原型中存在 null 的外部 ID，仍可建檔")

    # 團體與成員關聯一致：成員的 MBID 須與團體 artist-rels 實查值一致（RES-002）
    expected_mbids = {
        "ive": "b2f2216a-d7a9-4ce0-8b8f-f494d9a8c196",
        "anyujin": "d66ad998-f9a5-4a41-a16a-85f14370bf6d",
        "gaeul": "eda711be-0f0f-4573-8af0-8f1458c92efe",
        "wonyoung": "0391efc7-0105-4c87-a0ac-4665e1119ba8",
        "liz": "0cce4ad9-35d3-486e-b325-98b7afc2bce9",
        "rei": "68c84656-b9c8-4e10-985e-e02e26da7f01",
        "leeseo": "751ec284-78ff-4913-9ff4-720925feb231",
    }
    by_id = {a["artist_id"]: a for a in artists}
    check("mbid_matches_res002_verified_values",
          all(by_id[k]["external_ids"]["musicbrainz_mbid"] == v for k, v in expected_mbids.items()))
    expected_qids = {
        "ive": "Q109375061", "anyujin": "Q55694622", "gaeul": "Q109420011",
        "wonyoung": "Q56476186", "liz": "Q109420139", "rei": "Q109571132",
        "leeseo": "Q109572155",
    }
    check("qid_matches_e1_verified_values",
          all(by_id[k]["external_ids"]["wikidata_qid"] == v for k, v in expected_qids.items()))

    failed = [c for c in CHECKS if not c[1]]
    for name, ok, detail in CHECKS:
        print(f"{'PASS' if ok else 'FAIL'}  {name}" + (f" — {detail}" if detail else ""))
    print(f"\n共 {len(CHECKS)} 項檢查，通過 {len(CHECKS) - len(failed)} 項，失敗 {len(failed)} 項。")
    if failed:
        print("失敗項目：" + ", ".join(n for n, _, _ in failed))
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())

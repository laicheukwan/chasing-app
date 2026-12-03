#!/usr/bin/env python3
"""CHASING-RES-008-W1 任務 1：生成 prototype/fixtures/fixtures-v2.json（新版身份夾具）。

依據：HQ-PM-D16（建立新版測試夾具，保留舊版及規則映射）、D18；RES-007 報告 A-3
（FX-11 語義反轉）及 R07-04 §2.2。

規則：
- 舊版 prototype/fixtures/fixtures.json 一律不動（凍結）；本腳本只讀取它，
  並先驗 SHA-256（R07-04 §7.1 實測值），不符即中止，不寫檔。
- FX-01～FX-14 的 dataset 與舊版逐字相同（驗證見 validate-res008-fx11.py 的
  dataset-identity 檢查）；只改 title／purpose／reason 文字（v2→v3 語義）與
  expected_failed_rules（v2 編號→v3 編號，見 R08-01-fx11-規則映射.md）。
- FX-11 改寫（A-3 補正）：dataset 不變，語義改為「members 內 uuid 必須已登錄，
  否則 FAIL（懸空參照）」；預期規則只剩 R-assoc-target-exists（該值為合法 UUID v4，
  故不觸發 R-assoc-uses-uuid）。
- 新增 FX-15（R07-04 §2.2 建議）：members 填入 artist_id slug 即 FAIL——v3 下
  slug 不得作關聯值；新增 FX-16（正向對照）：members 填入已登錄 uuid 且雙向一致
  即 PASS，證明 uuid 為 v3 的正確關聯值。
- 全部人名、團名皆為虛構，與真實藝人無關；sources 一律為
  https://example.invalid/fixture-source 佔位符。

用法：python3 build_fixtures_v2.py（冪等：輸出由舊版夾具＋下方修訂表決定）。
"""
import copy
import hashlib
import json
from pathlib import Path

HERE = Path(__file__).parent
SRC = HERE / "fixtures" / "fixtures.json"
DST = HERE / "fixtures" / "fixtures-v2.json"

V1_SHA256 = "83e028e23305be84b317fcaf7b790777f3f86612f41b1f0bd4cf314c74cd84cb"
PLACEHOLDER_SOURCE = "https://example.invalid/fixture-source"

# --- v3 預期觸發規則（基礎編號，不含 [..] 後綴；排序後寫入）---
V3_RULES = {
    "FX-01": [],
    "FX-02": [],
    "FX-03": ["R-mbid-unique"],
    "FX-04": [],
    "FX-05": [],
    "FX-06": ["R-uuid-v4"],
    "FX-07": ["R-uuid-artist-id-1to1", "R-uuid-unique"],
    "FX-08": ["R-assoc-target-exists", "R-assoc-uses-uuid"],
    "FX-09": ["R-date-valid"],
    "FX-10": ["R-assoc-target-exists", "R-assoc-uses-uuid", "R-members-bidirectional"],
    "FX-11": ["R-assoc-target-exists"],
    "FX-12": ["R-event-artist-ids-uses-uuid"],
    "FX-13": ["R-merge", "R-merge-previous-ids-complete",
              "R-redirect-chain-terminates", "R-redirect-no-self-loop"],
    "FX-14": ["R-mbid-format", "R-no-empty-string"],
}

# --- v2→v3 文字修訂（僅 title／purpose／reason；dataset 不動）---
TEXT_REVISIONS = {
    "FX-08": {
        "title": "member_of 填入未登錄的 slug（類型錯誤＋懸空參照）",
        "purpose": "v3 下關聯欄位須填已登錄藝人 uuid；slug 既非 UUID 格式、亦不在登錄表內，"
                   "兩條規則同時觸發。",
        "reason": "member_of 含 ghost-group：非 UUID v4 格式（R-assoc-uses-uuid），且不在 "
                  "artists 的 uuid 值域內（R-assoc-target-exists）。dataset 與 v1 相同，僅 "
                  "title／purpose／reason 與 expected_failed_rules 改為 v3 文字。",
    },
    "FX-10": {
        "title": "members 填 slug 且與 member_of 不一致（v3：三重違規）",
        "purpose": "v3 下 members 須填已登錄藝人 uuid；填 slug 同時違反類型規則、目標存在規則，"
                   "且以 uuid 比對時雙向亦不一致。",
        "reason": "團體 members 列出 duo-member（slug）：非 UUID（R-assoc-uses-uuid）、不在 "
                  "uuid 值域內（R-assoc-target-exists）；且以 uuid 比對雙向時，成員 uuid 不在"
                  "團體 members 內（R-members-bidirectional）。dataset 與 v1 相同，僅文字與"
                  "預期規則改為 v3。",
    },
    "FX-11": {
        "title": "members 內 uuid 未登錄（懸空參照）",
        "purpose": "v3 下關聯欄位須填 uuid；但該 uuid 必須是已登錄藝人的 uuid，未登錄即懸空參照，"
                   "須攔下。本案改寫自 v2 FX-11：dataset 不變（members 內仍為 "
                   "78787878-7878-4787-8787-878787878787），語義由「誤用 uuid」改為「uuid 未登錄」。",
        "reason": "members 內的 uuid（78787878-7878-4787-8787-878787878787）格式為合法 UUID v4，"
                  "故不觸發 R-assoc-uses-uuid；但該 dataset 唯一登錄藝人的 uuid 為 "
                  "13131313-...，該值不在登錄表內，故觸發 R-assoc-target-exists（懸空參照）。"
                  "verdict FAIL 保留，理由由 v2 的「類型錯誤」改為 v3 的「目標不存在」。"
                  "見 RES-007 報告 A-3、R07-04 §2.2。",
    },
    "FX-12": {
        "title": "Event.artist_ids 誤用 MBID 而非藝人 uuid",
        "purpose": "行程的 artist_ids 亦一律填已登錄藝人 uuid；MBID／QID／slug 皆不得作行程關聯值。",
        "reason": "events[0].artist_ids 填入 MBID（99999999-9999-4999-8999-999999999999）："
                  "外形雖為 UUID v4，但不是已登錄藝人的 uuid，故觸發 "
                  "R-event-artist-ids-uses-uuid。UUID 形狀正確 ≠ 身份正確，須以登錄表比對。"
                  "dataset 與 v1 相同，僅文字與預期規則改為 v3。",
    },
}


def artist(artist_id, uuid_, *, type_="group", names_en, names_ko, members=None,
           member_of=None, date_of_birth=None):
    return {
        "aliases": [], "artist_id": artist_id, "date_of_birth": date_of_birth,
        "external_ids": {"musicbrainz_mbid": None, "wikidata_qid": None},
        "member_of": member_of or [], "members": members or [],
        "names": {"en": names_en, "ko": names_ko},
        "previous_ids": [], "redirects": [],
        "sources": [PLACEHOLDER_SOURCE], "status": "active", "type": type_,
        "uuid": uuid_, "verification_status": "unverified", "verified_at": None,
    }


def main():
    raw = SRC.read_bytes()
    digest = hashlib.sha256(raw).hexdigest()
    assert digest == V1_SHA256, f"fixtures.json SHA 不符：{digest}（預期 {V1_SHA256}），中止"
    v1 = json.loads(raw.decode("utf-8"))
    assert len(v1["cases"]) == 14, f"舊版應為 14 案，實為 {len(v1['cases'])}"

    cases = []
    for case in v1["cases"]:
        c = copy.deepcopy(case)
        cid = c["case_id"]
        c["expected_failed_rules"] = sorted(V3_RULES[cid])
        if cid in TEXT_REVISIONS:
            c.update(TEXT_REVISIONS[cid])
        cases.append(c)

    # FX-15（新增，R07-04 §2.2 建議）：關聯欄位填入 slug 即 FAIL
    cases.append({
        "case_id": "FX-15",
        "title": "關聯欄位填入 artist_id slug 即 FAIL（v3：關聯須填 uuid）",
        "purpose": "v3 下 members／member_of 一律填已登錄藝人 uuid；slug 是映射層，"
                   "不得作關聯值。本案與 FX-11 成對：FX-11 是「uuid 格式正確但未登錄」，"
                   "FX-15 是「值已登錄但用了 slug」——兩種錯誤以不同規則區分。",
        "reason": "團體 members 列出 trio-member（slug）：非 UUID v4 格式"
                  "（R-assoc-uses-uuid），且不在 uuid 值域內（R-assoc-target-exists）；"
                  "以 uuid 比對雙向時，成員 uuid 亦不在團體 members 內"
                  "（R-members-bidirectional）。三條規則指向同一缺陷的不同面向。",
        "dataset": {"artists": [
            artist("trio", "20202020-2020-4202-8202-020202020202",
                   names_en="TRIO", names_ko="트리오", members=["trio-member"]),
            artist("trio-member", "21212121-2121-4212-8212-121212121212",
                   type_="person", names_en="TRIO MEMBER", names_ko="트리오멤버",
                   member_of=["20202020-2020-4202-8202-020202020202"],
                   date_of_birth="2001-01-01"),
        ]},
        "expected": "FAIL",
        "expected_failed_rules": ["R-assoc-target-exists", "R-assoc-uses-uuid",
                                  "R-members-bidirectional"],
    })

    # FX-16（新增，正向對照）：關聯欄位填入已登錄 uuid 且雙向一致即 PASS
    cases.append({
        "case_id": "FX-16",
        "title": "關聯欄位填入已登錄的 uuid 且雙向一致（v3 正確寫法）",
        "purpose": "v3 正確寫法的正向對照：members 填成員 uuid、member_of 填團體 uuid，"
                   "雙向一致即 PASS。與 FX-11／FX-15 成對，證明 uuid 為 v3 的正確關聯值、"
                   "且「已登錄」是關鍵——格式正確＋已登錄＋雙向一致，三者缺一即 FAIL。",
        "reason": "團體 members 列出成員 uuid（23232323-...），成員 member_of 指回團體 "
                  "uuid（22222222-...）；兩值皆為合法 UUID v4、皆在登錄表內、雙向一致，"
                  "不觸發任何規則。",
        "dataset": {"artists": [
            artist("quartet", "22222222-2222-4222-8222-222222222222",
                   names_en="QUARTET", names_ko="쿼텟",
                   members=["23232323-2323-4232-8232-323232323232"]),
            artist("quartet-member", "23232323-2323-4232-8232-323232323232",
                   type_="person", names_en="QUARTET MEMBER", names_ko="쿼텟멤버",
                   member_of=["22222222-2222-4222-8222-222222222222"],
                   date_of_birth="2000-05-05"),
        ]},
        "expected": "PASS",
        "expected_failed_rules": [],
    })

    doc = {
        "fixtures_version": "r08-01-fixtures-v2",
        "description": "CHASING-RES-008-R08-01 新版身份夾具：v3 規則下撰寫，16 案。FX-01～FX-14 "
                       "的 dataset 與舊版 fixtures.json（r06-01-fixtures-1，凍結）逐字相同，"
                       "僅 title／purpose／reason 與 expected_failed_rules 改為 v3；FX-11 "
                       "依 RES-007 A-3 改寫語義；FX-15／FX-16 為新增（slug 即 FAIL／已登錄 "
                       "uuid 即 PASS 的成對案例）。所有人名、團名皆為虛構，與真實藝人無關。",
        "based_on": "prototype/fixtures/fixtures.json（r06-01-fixtures-1，凍結未改）",
        "based_on_sha256": V1_SHA256,
        "note": "每個 case 為一個小型獨立 dataset（artists 陣列，必要時附 legacy_mapping／"
                "events）。expected 為該 dataset 依 v3 驗證規則的預期整體 verdict；"
                "expected_failed_rules 列出預期觸發的 v3 規則基礎編號（驗證腳本以字面比對，"
                "實跑規則的 [..] 後綴只作定位用）。預期 FAIL 者為負向測試，實跑 FAIL 即為通過。"
                "夾具內 sources 一律為 https://example.invalid/fixture-source（夾具專用佔位符，"
                "非真實來源）；verified 筆的 verified_at 一律為夾具日期 2026-12-03（非真實核實日期），"
                "unverified 筆為 null。",
        "expected_summary": {"pass": 5, "fail": 11, "total": 16},
        "cases": cases,
    }
    DST.write_text(json.dumps(doc, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"wrote {DST}: {len(cases)} cases "
          f"(pass {doc['expected_summary']['pass']}, fail {doc['expected_summary']['fail']})")
    for c in cases:
        print(f"{c['case_id']} {c['expected']:4s} {c['title']}")


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""CHASING-RES-008-W2 任務 2 驗證腳本：驗證 prototype/artists-v4.json。

檢查層（皆為靜態檢查，可離線執行；不連外部 API）：
 A. 既有七個 IVE UUID 與 v3 逐字相同；v3 已驗證事實值（MBID／QID／出生日期／
    姓名／aliases／sources／members／member_of）未被改寫。
 B. 格式：22 筆 UUID v4 全域唯一；slug 小寫 ASCII 全域唯一；MBID／QID 格式合法
    且全域唯一；出生日期／出道候選為真實日期；external_ids 無空字串；
    Spotify 22 字、Apple／Melon 純數字、YouTube UC＋22 字、handle 字元合法。
 C. 與證據檔 res008-evidence.json 交叉核對：15 筆新紀錄的 MBID／QID／出生日期
    與證據值逐字相同；Layer 2 四欄與證據值相同（TWICE YouTube／Instagram 主次
    覆寫、aespa X 大小寫、ANYUJIN x_handle 排除、WINTER 第二 IG 排除，皆為
    build 腳本註明的人工覆寫，驗證腳本逐項斷言）。
 D. 關聯一致性：members／member_of 以 UUID 互相一致；團體成員數（IVE 6／
    aespa 4／TWICE 9）；legacy_mapping 僅 aespa／twice 補 uuid。
 E. layer_verification 一致性：verified_count 與實際非空欄數相符；status 與
    計數相符（4/4 verified、1–3/4 partial、0/4 unverified）；Layer 3 團體筆
    與成員筆狀態正確。
 F. 統計：每團每層 VERIFIED／UNVERIFIED／NOT RUN 數（Layer 3 以「適用平台」
    計：團體 1 個主平台；成員為 not_applicable，另計）。
用法：python3 validate-res008-artists.py；結束碼 0 為全部通過。
"""
import json
import re
import sys
from datetime import date
from pathlib import Path

HERE = Path(__file__).parent
V3 = HERE / "artists-v3.json"
V4 = HERE / "artists-v4.json"
EV = HERE / "res008-evidence.json"

fails, passes = [], []

def check(name, cond, detail=""):
    (passes if cond else fails).append(name + (f" — {detail}" if detail and not cond else ""))
    print(("PASS " if cond else "FAIL ") + name + (f" — {detail}" if not cond else ""))

v3 = json.loads(V3.read_text(encoding="utf-8"))
v4 = json.loads(V4.read_text(encoding="utf-8"))
ev = json.loads(EV.read_text(encoding="utf-8"))
arts = {a["artist_id"]: a for a in v4["artists"]}
v3arts = {a["artist_id"]: a for a in v3["artists"]}

UUID_RE = re.compile(r"^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$")
MBID_RE = re.compile(r"^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$")
QID_RE = re.compile(r"^Q\d+$")
SLUG_RE = re.compile(r"^[a-z0-9-]+$")
SPOTIFY_RE = re.compile(r"^[A-Za-z0-9]{22}$")
YT_RE = re.compile(r"^UC[\w-]{22}$")
HANDLE_RE = re.compile(r"^[A-Za-z0-9._]+$")

def valid_date(s):
    try:
        date.fromisoformat(s)
        return True
    except (ValueError, TypeError):
        return False

# ---- A. v3 繼承 ----
check("A1 總筆數 22（7 IVE＋15 新增）", len(v4["artists"]) == 22, f"got {len(v4['artists'])}")
EXPECTED_V3 = {
    "ive": "6a5d3421-d604-446d-9d8b-e2d5de08166a",
    "anyujin": "aedcfac7-7016-4e6b-a1f3-67cdd6784bba",
    "gaeul": "a407dc12-5774-441d-8e92-d43190abed2c",
    "wonyoung": "525d91b9-6238-44d9-a597-26125237356b",
    "liz": "ee1de04d-5064-4017-8663-9ccc9a66b048",
    "rei": "e861d2ce-a42e-47ca-b99d-efe3f5a62efa",
    "leeseo": "80ca3b72-1148-4f79-9839-a4e16260fa8e",
}
for slug, u in EXPECTED_V3.items():
    check(f"A2 {slug} UUID 與 v3 相同", arts[slug]["uuid"] == u)
    old, new = v3arts[slug], arts[slug]
    for f in ("musicbrainz_mbid", "wikidata_qid"):
        check(f"A3 {slug} {f} 與 v3 相同",
              new["external_ids"][f] == old["external_ids"][f])
    check(f"A3 {slug} 出生日期與 v3 相同", new.get("date_of_birth") == old.get("date_of_birth"))
    check(f"A3 {slug} 姓名／aliases 與 v3 相同",
          new["names"] == old["names"] and new["aliases"] == old["aliases"])
    check(f"A3 {slug} sources 與 v3 相同", new["sources"] == old["sources"])
    check(f"A3 {slug} members／member_of 與 v3 相同",
          new["members"] == old["members"] and new["member_of"] == old["member_of"])

# ---- B. 格式 ----
uuids = [a["uuid"] for a in v4["artists"]]
check("B1 全部 UUID 為 v4 格式", all(UUID_RE.match(u) for u in uuids))
check("B2 UUID 全域唯一", len(set(uuids)) == len(uuids))
check("B3 slug 小寫 ASCII 且唯一",
      all(SLUG_RE.match(a["artist_id"]) for a in v4["artists"])
      and len({a["artist_id"] for a in v4["artists"]}) == 22)
mbids = [a["external_ids"]["musicbrainz_mbid"] for a in v4["artists"]]
qids = [a["external_ids"]["wikidata_qid"] for a in v4["artists"]]
check("B4 MBID 格式合法且全域唯一",
      all(m and MBID_RE.match(m) for m in mbids) and len(set(mbids)) == 22)
check("B5 QID 格式合法且全域唯一",
      all(q and QID_RE.match(q) for q in qids) and len(set(qids)) == 22)
bad_empty = [a["artist_id"] for a in v4["artists"]
             for v in a["external_ids"].values() if v == ""]
check("B6 external_ids 無空字串", not bad_empty, str(bad_empty))
bad_fmt = []
for a in v4["artists"]:
    e = a["external_ids"]
    if e.get("spotify_artist_id") and not SPOTIFY_RE.match(e["spotify_artist_id"]):
        bad_fmt.append((a["artist_id"], "spotify"))
    if e.get("apple_music_artist_id") and not e["apple_music_artist_id"].isdigit():
        bad_fmt.append((a["artist_id"], "apple"))
    if e.get("youtube_channel_id") and not YT_RE.match(e["youtube_channel_id"]):
        bad_fmt.append((a["artist_id"], "youtube"))
    if e.get("melon_artist_id") and not e["melon_artist_id"].isdigit():
        bad_fmt.append((a["artist_id"], "melon"))
    for h in ("instagram_handle", "x_handle"):
        if e.get(h) and not HANDLE_RE.match(e[h]):
            bad_fmt.append((a["artist_id"], h))
check("B7 Layer 2 ID 格式合法", not bad_fmt, str(bad_fmt))
bad_dob = [a["artist_id"] for a in v4["artists"]
           if a.get("date_of_birth") and not valid_date(a["date_of_birth"])]
check("B8 出生日期皆為真實日期", not bad_dob, str(bad_dob))
bad_dc = [(a["artist_id"], c) for a in v4["artists"]
          for c in (a.get("debut_date_candidates") or []) if not valid_date(c)]
check("B9 出道候選皆為真實日期", not bad_dc, str(bad_dc))

# ---- C. 證據交叉核對 ----
L2 = ["spotify_artist_id", "apple_music_artist_id", "youtube_channel_id", "melon_artist_id"]
# 15 筆新紀錄 Layer 1
for slug in ["aespa", "twice"]:
    ge = ev["groups"][slug]
    check(f"C1 {slug} MBID＝證據", arts[slug]["external_ids"]["musicbrainz_mbid"] == ge["mbid"])
    check(f"C1 {slug} QID＝證據", arts[slug]["external_ids"]["wikidata_qid"] == ge["qid"])
    check(f"C1 {slug} P434 MBID 與 MB 一致", ge["wd_p434_mbid"] == [ge["mbid"]])
for slug in ["karina", "giselle", "winter", "ningning", "nayeon", "jeongyeon",
             "momo", "sana", "jihyo", "mina", "dahyun", "chaeyoung", "tzuyu"]:
    me = ev["members"][slug]
    check(f"C2 {slug} MBID＝證據", arts[slug]["external_ids"]["musicbrainz_mbid"] == me["mbid"])
    check(f"C2 {slug} QID＝證據", arts[slug]["external_ids"]["wikidata_qid"] == me["qid"])
    check(f"C2 {slug} DOB＝證據", arts[slug].get("date_of_birth") == me["dob"])
    check(f"C2 {slug} P434 MBID 與 MB 一致", me["wd_p434_mbid"] == [me["mbid"]])
# Layer 2：與證據比對（套用註明的人工覆寫）
def expect_l2(slug, ev_l2, overrides=None):
    exp = {f: ev_l2.get(f) for f in L2}
    if overrides:
        exp.update(overrides)
    got = {f: arts[slug]["external_ids"].get(f) for f in L2}
    check(f"C3 {slug} Layer 2 四欄＝證據（覆寫後）", got == exp, f"got={got} exp={exp}")
    return exp
expect_l2("ive", ev["groups"]["ive"]["layer2"])
expect_l2("aespa", ev["groups"]["aespa"]["layer2"])
expect_l2("twice", ev["groups"]["twice"]["layer2"],
          {"youtube_channel_id": "UCzgxx_DM2Dcb9Y1spb9mUJA"})
for slug in ["anyujin", "gaeul", "wonyoung", "liz", "rei", "leeseo"]:
    expect_l2(slug, ev["members"][slug]["layer2"])
for slug in ["karina", "giselle", "winter", "ningning", "nayeon", "jeongyeon",
             "momo", "sana", "jihyo", "mina", "dahyun", "chaeyoung", "tzuyu"]:
    expect_l2(slug, ev["members"][slug]["layer2"])
# 人工覆寫斷言
check("C4 TWICE YouTube 主頻道為 @TWICE",
      arts["twice"]["external_ids"]["youtube_channel_id"] == "UCzgxx_DM2Dcb9Y1spb9mUJA")
check("C4 TWICE 日本頻道未被誤作主頻道",
      arts["twice"]["external_ids"]["youtube_channel_id"] != "UCCRb6nYKaT8tzLA8CwDdUtw")
check("C4 TWICE Instagram 主帳號為 twicetagram",
      arts["twice"]["external_ids"]["instagram_handle"] == "twicetagram")
check("C4 TWICE Apple 未填入重複條目 1718467619",
      arts["twice"]["external_ids"]["apple_music_artist_id"] == "1203816887")
check("C4 ANYUJIN x_handle 留空（團體帳號已排除）",
      arts["anyujin"]["external_ids"]["x_handle"] is None)
check("C4 WINTER 僅填 imwinter（第二 IG 未填）",
      arts["winter"]["external_ids"]["instagram_handle"] == "imwinter")
check("C4 IVE 團體 Instagram 本輪已驗證",
      arts["ive"]["external_ids"]["instagram_handle"] == "IVEstarship")
check("C4 aespa X handle 為 aespa_official",
      arts["aespa"]["external_ids"]["x_handle"] == "aespa_official")

# ---- D. 關聯一致性 ----
uuid_to_slug = {a["uuid"]: a["artist_id"] for a in v4["artists"]}
for slug, want in [("ive", 6), ("aespa", 4), ("twice", 9)]:
    got = [uuid_to_slug[u] for u in arts[slug]["members"]]
    check(f"D1 {slug} 成員數 {want}", len(got) == want, str(got))
    for m in got:
        check(f"D1 {m} member_of 指回 {slug}",
              arts[m]["member_of"] == [arts[slug]["uuid"]])
check("D2 個人筆 members 皆空", all(not a["members"] for a in v4["artists"] if a["type"] == "person"))
legacy = {e["artist_id"]: e for e in v4["legacy_mapping"]["mapping"]}
check("D3 legacy_mapping aespa／twice 已補 uuid",
      legacy["aespa"]["uuid"] == arts["aespa"]["uuid"]
      and legacy["twice"]["uuid"] == arts["twice"]["uuid"])
check("D3 其餘 legacy 佔位 uuid 仍為 null",
      all(legacy[s]["uuid"] is None for s in
          ["blackpink", "seventeen", "newjeans", "stray-kids", "gidle", "itzy", "le-sserafim"]))

# ---- E. layer_verification 一致性 ----
for a in v4["artists"]:
    lv = a["layer_verification"]
    got_n = sum(1 for f in L2 if a["external_ids"].get(f))
    l2 = lv["layer2"]
    exp_status = "verified" if got_n == 4 else ("partial" if got_n else "unverified")
    check(f"E1 {a['artist_id']} layer2 計數 {got_n}/4 與狀態 {exp_status}",
          l2["verified_count"] == got_n and l2["status"] == exp_status
          and sorted(l2["verified_fields"] + l2["unverified_fields"]) == sorted(L2))
    check(f"E2 {a['artist_id']} layer1 verified", lv["layer1"]["status"] == "verified")
    if a["type"] == "group":
        check(f"E3 {a['artist_id']} layer3 為團體層級", lv["layer3"]["status"] == "verified")
    else:
        check(f"E3 {a['artist_id']} layer3 not_applicable",
              lv["layer3"]["status"] == "not_applicable" and a.get("layer3") is None)

# ---- F. 統計 ----
print("\n— Layer 統計（VERIFIED／UNVERIFIED／NOT RUN）—")
print("Layer 1（MBID＋QID，逐筆）：三團皆 100% VERIFIED。")
for g, members in [("IVE", ["ive", "anyujin", "gaeul", "wonyoung", "liz", "rei", "leeseo"]),
                   ("aespa", ["aespa", "karina", "giselle", "winter", "ningning"]),
                   ("TWICE", ["twice", "nayeon", "jeongyeon", "momo", "sana", "jihyo",
                              "mina", "dahyun", "chaeyoung", "tzuyu"])]:
    v = sum(a["layer_verification"]["layer2"]["verified_count"] for a in
            (arts[s] for s in members))
    tot = 4 * len(members)
    print(f"Layer 2 {g}: VERIFIED {v}／UNVERIFIED {tot - v}／NOT RUN 0（共 {tot} 欄）")
    l3 = arts[members[0]]["layer3"]
    print(f"Layer 3 {g}: 主平台 VERIFIED 1／UNVERIFIED 0／NOT RUN 0；"
          f"成員 {len(members) - 1} 筆 not_applicable")

print(f"\n{len(passes)} passed, {len(fails)} failed")
if fails:
    print("FAILED:")
    for f in fails:
        print(" -", f)
    sys.exit(1)
print("ALL CHECKS PASSED")

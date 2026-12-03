#!/usr/bin/env python3
"""RES-008 證據萃取：從 /tmp/res008/raw/ 的原始 API 回應萃取 Layer 1/2 已驗證值，
寫入工作目錄 prototype/res008-evidence.json，供 build_artists_v4.py 與
validate-res008-artists.py 對照。原始回應皆為本輪（2026-12-04）以公開免費 API
（MusicBrainz ws/2、Wikidata wbgetentities）取得；本腳本不手打任何外部 ID。
用法：python3 gen_res008_evidence.py
"""
import json, re
from pathlib import Path

RAW = Path("/tmp/res008/raw")
DST = Path(__file__).parent / "res008-evidence.json"

def load(name):
    return json.loads((RAW / name).read_text(encoding="utf-8"))

def wd_claims(ent):
    c = ent.get("claims", {})
    def vals(prop):
        out = []
        for v in c.get(prop, []):
            dv = v.get("mainsnak", {}).get("datavalue", {})
            if dv.get("type") == "wikibase-entityid":
                out.append(dv["value"]["id"])
            elif dv.get("type") == "time":
                out.append(dv["value"]["time"])
            else:
                out.append(dv.get("value"))
        return out
    return vals

def labels(ent):
    lab = ent.get("labels", {})
    return {k: lab.get(k, {}).get("value") for k in ("en", "ko", "zh")}

def layer2_from_urlrels(mb):
    """從 MB url-rels 萃取 Layer 2 欄位；只取 resource URL，逐項以 regex 抽 ID。"""
    out = {"spotify_artist_id": None, "apple_music_artist_id": None,
           "youtube_channel_id": None, "melon_artist_id": None,
           "instagram_handle": None, "x_handle": None,
           "youtube_channel_id_secondary": None, "instagram_handle_secondary": None}
    yt, ig = [], []
    for r in mb.get("relations", []):
        u = r.get("url", {}).get("resource", "")
        m = re.search(r"open\.spotify\.com/artist/([A-Za-z0-9]{22})", u)
        if m: out["spotify_artist_id"] = m.group(1)
        m = re.search(r"(?:music|itunes)\.apple\.com/\w+/artist/(?:[^/]+/)?(\d+)", u)
        if m:
            if out["apple_music_artist_id"] is None:
                out["apple_music_artist_id"] = m.group(1)
            elif out["apple_music_artist_id"] != m.group(1):
                out.setdefault("apple_music_artist_id_conflicts", []).append(m.group(1))
        m = re.search(r"youtube\.com/channel/(UC[\w-]{22})", u)
        if m: yt.append(m.group(1))
        m = re.search(r"melon\.com/artist/detail\.htm\?artistId=(\d+)", u)
        if m: out["melon_artist_id"] = m.group(1)
        m = re.search(r"instagram\.com/([A-Za-z0-9._]+)/?", u)
        if m: ig.append(m.group(1))
        m = re.search(r"(?:twitter|x)\.com/([A-Za-z0-9_]+)", u)
        if m and out["x_handle"] is None: out["x_handle"] = m.group(1)
    if yt:
        out["youtube_channel_id"] = yt[0]
        if len(yt) > 1: out["youtube_channel_id_secondary"] = yt[1:]
    if ig:
        out["instagram_handle"] = ig[0]
        if len(ig) > 1: out["instagram_handle_secondary"] = ig[1:]
    return out

evidence = {"generated_from": "MusicBrainz ws/2 + Wikidata wbgetentities, 2026-12-04",
            "raw_dir": "/tmp/res008/raw (本機暫存，不隨研究目錄提交)",
            "groups": {}, "members": {}}

for slug, mb_file, wd_file, qid in [
        ("aespa", "mb_aespa_group.json", "wd_aespa_group.json", "Q100877982"),
        ("twice", "mb_twice_group.json", "wd_twice_group.json", "Q20645861"),
        ("ive", None, None, "Q109375061")]:
    if mb_file is None:
        continue  # IVE 團體 Layer 1 沿用 v3；Layer 2 以 url-rels 檔補核
    mb = load(mb_file)
    wd = load(wd_file)["entities"][qid]
    vals = wd_claims(wd)
    member_rels = {}
    for r in mb.get("relations", []):
        if r.get("type") in ("member of", "member of band"):
            member_rels[r["artist"]["id"]] = {"name": r["artist"]["name"],
                                              "begin": r.get("begin"), "end": r.get("end")}
    evidence["groups"][slug] = {
        "mbid": mb["id"], "mb_name": mb.get("name"),
        "mb_aliases": [a["name"] for a in mb.get("aliases", [])],
        "mb_life_span_begin": (mb.get("life-span") or {}).get("begin"),
        "qid": qid, "wd_labels": labels(wd),
        "wd_p434_mbid": vals("P434"), "wd_p527_member_qids": vals("P527"),
        "wd_p571_inception": vals("P571"),
        "mb_member_rels": member_rels,
        "layer2": layer2_from_urlrels(load(f"mb_urlrels_{slug}.json")),
        "mb_url": f"https://musicbrainz.org/ws/2/artist/{mb['id']}?inc=artist-rels+url-rels+aliases+tags&fmt=json",
        "wd_url": ("https://www.wikidata.org/w/api.php?action=wbgetentities&ids="
                   f"{qid}&props=labels|descriptions|claims&languages=en|ko|zh&format=json"),
    }

members_wd = load("wd_members_all.json")["entities"]
member_slugs = {
    "Q101161002": "karina", "Q101161168": "giselle", "Q101161289": "winter",
    "Q101161499": "ningning", "Q22804243": "nayeon", "Q25374501": "jeongyeon",
    "Q23779926": "momo", "Q23012025": "sana", "Q22774055": "jihyo",
    "Q20688186": "mina", "Q22773838": "dahyun", "Q24043625": "chaeyoung",
    "Q20688219": "tzuyu",
}
for qid, slug in member_slugs.items():
    mb = load(f"mb_member_{slug}.json")
    wd = members_wd[qid]
    vals = wd_claims(wd)
    dob = vals("P569")
    evidence["members"][slug] = {
        "mbid": mb["id"], "mb_name": mb.get("name"),
        "mb_disambiguation": mb.get("disambiguation"),
        "mb_type": mb.get("type"), "mb_country": mb.get("country"),
        "mb_aliases": [a["name"] for a in mb.get("aliases", [])],
        "qid": qid, "wd_labels": labels(wd),
        "wd_p434_mbid": vals("P434"),
        "dob": dob[0][1:11] if dob else None,
        "layer2": layer2_from_urlrels(load(f"mb_urlrels_m_{slug}.json")),
        "mb_url": f"https://musicbrainz.org/ws/2/artist/{mb['id']}?inc=aliases&fmt=json",
        "wd_url": ("https://www.wikidata.org/w/api.php?action=wbgetentities&ids="
                   f"{qid}&props=labels|descriptions|claims&languages=en|ko|zh&format=json"),
    }

# IVE 六成員 Layer 2（本輪新核；Layer 1 沿用 v3）
for slug in ["anyujin", "gaeul", "wonyoung", "liz", "rei", "leeseo"]:
    evidence["members"][slug] = {
        "layer2": layer2_from_urlrels(load(f"mb_urlrels_m_{slug}.json")),
        "note": "Layer 1（MBID/QID/DOB）沿用 artists-v3.json，本輪未重查；Layer 2 為本輪新核。",
    }
# IVE 團體 Layer 2（本輪新核；Layer 1 沿用 v3）
evidence["groups"]["ive"] = {
    "layer2": layer2_from_urlrels(load("mb_urlrels_ive.json")),
    "note": "Layer 1 沿用 artists-v3.json；Layer 2 為本輪新核（MB url-rels，2026-12-04）。",
}

DST.write_text(json.dumps(evidence, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
print(f"wrote {DST}")
for g, v in evidence["groups"].items():
    print(g, v.get("mbid"), v.get("qid"), v["layer2"])
for m, v in evidence["members"].items():
    print(m, v.get("mbid"), v.get("qid"), "dob", v.get("dob"), v["layer2"])

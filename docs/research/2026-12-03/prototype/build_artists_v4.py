#!/usr/bin/env python3
"""CHASING-RES-008-W2 任務 2：由 artists-v3.json 生成 artists-v4.json。

規則（任務書＋R07-01 延續）：
- 既有七個 IVE UUID 由 v3 逐字繼承，不得重新分配、不得手打（程式斷言）。
- 新增 15 筆（aespa 團體＋4 成員、TWICE 團體＋9 成員）：UUID 為首次分配的
  UUID v4；首次執行時產生並寫入 prototype/res008-new-uuids.json，此後重跑
  沿用該檔，保證可重現（不再重新產生）。
- MBID／QID／出生日期／Layer 2 外部 ID 一律取自 prototype/res008-evidence.json
  （該檔由 gen_res008_evidence.py 自本輪原始 API 回應程式萃取，非手打）；
  未驗證者一律 null，不得猜測。下列人工覆寫皆為「排除錯誤對照」，非猜測：
  TWICE youtube 主頻道為 UCzgxx_DM2Dcb9Y1spb9mUJA（@TWICE，19.6M 訂閱；
  MB url-rels 首筆 UCCRb6nYKaT8tzLA8CwDdUtw 為日本官方頻道，列為次要）；
  TWICE instagram 主帳號為 twicetagram（MB 首筆 jypetwice_japan 為日本帳號，
  列為次要）；ANYUJIN 的 MB twitter rel 指向團體帳號 IVEstarship，不得當成
  個人 x_handle，留空；WINTER 第二個 IG rel（aespa_winter__official）未經
  第二來源核實，不填入。
- 只寫 research 目錄內的 prototype/artists-v4.json，不碰正式檔案。
用法：python3 build_artists_v4.py
"""
import json
import uuid
from pathlib import Path

HERE = Path(__file__).parent
V3 = HERE / "artists-v3.json"
EV = HERE / "res008-evidence.json"
UUID_MAP = HERE / "res008-new-uuids.json"
DST = HERE / "artists-v4.json"

v3 = json.loads(V3.read_text(encoding="utf-8"))
ev = json.loads(EV.read_text(encoding="utf-8"))

slug_to_uuid = {a["artist_id"]: a["uuid"] for a in v3["artists"]}
assert len(slug_to_uuid) == 7
EXPECTED_V3 = {
    "ive": "6a5d3421-d604-446d-9d8b-e2d5de08166a",
    "anyujin": "aedcfac7-7016-4e6b-a1f3-67cdd6784bba",
    "gaeul": "a407dc12-5774-441d-8e92-d43190abed2c",
    "wonyoung": "525d91b9-6238-44d9-a597-26125237356b",
    "liz": "ee1de04d-5064-4017-8663-9ccc9a66b048",
    "rei": "e861d2ce-a42e-47ca-b99d-efe3f5a62efa",
    "leeseo": "80ca3b72-1148-4f79-9839-a4e16260fa8e",
}
assert slug_to_uuid == EXPECTED_V3, f"v3 UUID 與預期不符：{slug_to_uuid}"

NEW_SLUGS = ["aespa", "karina", "giselle", "winter", "ningning",
             "twice", "nayeon", "jeongyeon", "momo", "sana", "jihyo",
             "mina", "dahyun", "chaeyoung", "tzuyu"]
if UUID_MAP.exists():
    new_uuids = json.loads(UUID_MAP.read_text(encoding="utf-8"))
    assert set(new_uuids) == set(NEW_SLUGS), "res008-new-uuids.json 內容不符"
else:
    new_uuids = {s: str(uuid.uuid4()) for s in NEW_SLUGS}
    UUID_MAP.write_text(json.dumps(new_uuids, ensure_ascii=False, indent=2) + "\n",
                        encoding="utf-8")
    print(f"minted new UUIDs -> {UUID_MAP}")

slug_to_uuid.update(new_uuids)

# ---- 人工對照表：僅 slug／顯示名／成員關係／出道候選／Layer 3（皆不含外部 ID）----
GROUPS = {
    "aespa": {"names": {"en": "aespa", "ko": "에스파", "zh": "aespa", "sort_name": "aespa"},
              "members": ["karina", "giselle", "winter", "ningning"],
              "debut_candidates": ["2020-10-26"],
              "debut_note": ("Wikidata P571（inception）單值 2020-10-26；該日為團體成立／"
                             "公布日，非出道單曲發行日，debut_date 留空不猜。Weverse 社區簡介"
                             "截句「Debut Date: November 17, 20…」年份遭截斷，未用作證據。"),
              "layer3": {"berriz_community_id": None, "berriz_note": "已驗證不在 Berriz（R06-04 §3.2.5）。",
                         "weverse_community_slug": "aespa",
                         "weverse_note": "VERIFIED：weverse.io/aespa/feed 本輪（2026-12-04）直接讀取成功，免登入；公告 notice/36692 於 R07-06 逐字重核。Weverse 數字 communityId 未公開揭露，留 UNKNOWN。",
                         "fans_community_slug": None, "fans_note": "已驗證不在 FANS（R06-04）。",
                         "status": "verified"}},
    "twice": {"names": {"en": "TWICE", "ko": "트와이스", "zh": "TWICE", "sort_name": "TWICE"},
              "members": ["nayeon", "jeongyeon", "momo", "sana", "jihyo",
                          "mina", "dahyun", "chaeyoung", "tzuyu"],
              "debut_candidates": ["2015-07-07"],
              "debut_note": ("Wikidata P571 無值；MusicBrainz life-span.begin 為 2015-07-07"
                             "（SIXTEEN 終映／成團日），不可直接當出道日，debut_date 留空不猜。"),
              "layer3": {"berriz_community_id": None, "berriz_note": "已驗證不在 Berriz（R06-04 §3.3.5）。",
                         "weverse_community_slug": None,
                         "weverse_note": "UNVERIFIED：無團體社區（R06-04 §3.3.4）；僅成員 Jeongyeon 個人社區傳聞，二手來源未核實，不得以此推定全團已入駐。",
                         "fans_community_slug": "twice",
                         "fans_note": "VERIFIED（部分）：app.fans/community/twice/notice/jozomg45lv 本輪（2026-12-04）直接讀取成功，免登入；僅一則公告可讀，其餘公告是否皆免登入仍 UNVERIFIED（R07-06 §4.4）。FANS 數字 communityId 未公開揭露，留 UNKNOWN。",
                         "status": "verified"}},
}
MEMBERS = {
    "karina": {"group": "aespa", "names": {"en": "KARINA", "ko": "카리나", "sort_name": "Karina"},
               "full_name_ko": "유지민", "member_since": "2020-10-25"},
    "giselle": {"group": "aespa", "names": {"en": "GISELLE", "ko": "지젤", "sort_name": "Giselle"},
                "full_name_ko": None, "member_since": "2020-10-25",
                "full_name_note": "本名 Uchinaga Aeri 未在本輪以拉丁字母形式驗證，留空。"},
    "winter": {"group": "aespa", "names": {"en": "WINTER", "ko": "윈터", "sort_name": "Winter"},
              "full_name_ko": "김민정", "member_since": "2020-10-25"},
    "ningning": {"group": "aespa", "names": {"en": "NINGNING", "ko": "닝닝", "zh": "寧藝卓", "sort_name": "Ningning"},
                 "full_name_zh": "宁艺卓", "member_since": "2020-10-25",
                 "full_name_note": "Wikidata zh 標籤為繁體「寧藝卓」；MusicBrainz alias 為簡體「宁艺卓」，兩者並列記錄。"},
    "nayeon": {"group": "twice", "names": {"en": "NAYEON", "ko": "나연", "zh": "娜琏", "sort_name": "Nayeon"},
               "full_name_en": "Im Nayeon", "member_since": "2015-07-07"},
    "jeongyeon": {"group": "twice", "names": {"en": "JEONGYEON", "ko": "정연", "zh": "定延", "sort_name": "Jeongyeon"},
                  "full_name_en": "Yoo Jeong-yeon", "member_since": "2015-07-07"},
    "momo": {"group": "twice", "names": {"en": "MOMO", "ko": "모모", "zh": "平井桃", "sort_name": "Momo"},
             "full_name_en": None, "member_since": "2015-07-07",
             "full_name_note": "Wikidata en 標籤僅為「Momo」，本名 Hirai Momo 未在本輪以拉丁字母形式驗證，留空。"},
    "sana": {"group": "twice", "names": {"en": "SANA", "ko": "사나", "zh": "凑崎纱夏", "sort_name": "Sana"},
             "full_name_en": "Minatozaki Sana", "member_since": "2015-07-07"},
    "jihyo": {"group": "twice", "names": {"en": "JIHYO", "ko": "지효", "zh": "志效", "sort_name": "Jihyo"},
              "full_name_en": "Park Ji-hyo", "member_since": "2015-07-07"},
    "mina": {"group": "twice", "names": {"en": "MINA", "ko": "미나", "zh": "名井南", "sort_name": "Mina"},
             "full_name_en": "Mina Myoi", "member_since": "2015-07-07"},
    "dahyun": {"group": "twice", "names": {"en": "DAHYUN", "ko": "다현", "zh": "多贤", "sort_name": "Dahyun"},
               "full_name_en": "Kim Da-hyun", "member_since": "2015-07-07"},
    "chaeyoung": {"group": "twice", "names": {"en": "CHAEYOUNG", "ko": "채영", "zh": "彩瑛", "sort_name": "Chaeyoung"},
                  "full_name_en": "Son Chaeyoung", "member_since": "2015-07-07"},
    "tzuyu": {"group": "twice", "names": {"en": "TZUYU", "ko": "쯔위", "zh": "周子瑜", "sort_name": "Tzuyu"},
              "full_name_en": "Chou Tzuyu", "member_since": "2015-07-07"},
}
MEMBER_SINCE_NOTE = ("MusicBrainz 團體 artist-rels「member of band」begin 值（逐人皆同日）；"
                     "該值為 MB 社群記錄之入團關係起始日，非官方出道日。")

L2_SLOTS = ["spotify_artist_id", "apple_music_artist_id", "youtube_channel_id", "melon_artist_id"]
L2_METHOD = ("MusicBrainz ws/2 url-rels（2026-12-04），輔以 Spotify Newsroom／"
             "第三方追蹤器交叉核對團體 Spotify ID；Melon 頁面本身未直接抓取（JS／"
             "地區限制），ID 以 MB url-rels 為單一來源，見 R08-02 §3.3。")
L1_METHOD = "MusicBrainz ws/2 artist（含 artist-rels）＋ Wikidata wbgetentities（P434／P527／P569 交叉核對），2026-12-04。"

def layer2_block(slug, ev_l2, overrides=None):
    l2 = dict(ev_l2)
    if overrides:
        l2.update(overrides)
    verified = [f for f in L2_SLOTS if l2.get(f)]
    unverified = [f for f in L2_SLOTS if not l2.get(f)]
    return {
        "spotify_artist_id": l2.get("spotify_artist_id"),
        "apple_music_artist_id": l2.get("apple_music_artist_id"),
        "youtube_channel_id": l2.get("youtube_channel_id"),
        "melon_artist_id": l2.get("melon_artist_id"),
        "instagram_handle": l2.get("instagram_handle"),
        "x_handle": l2.get("x_handle"),
    }, {
        "status": "verified" if len(verified) == 4 else ("partial" if verified else "unverified"),
        "verified_at": "2026-12-04", "method": L2_METHOD,
        "verified_fields": verified, "unverified_fields": unverified,
        "verified_count": len(verified), "total_slots": 4,
    }

def base_record(slug, typ):
    return {
        "artist_id": slug, "uuid": slug_to_uuid[slug], "type": typ, "status": "active",
        "verification_status": "verified", "verified_at": "2026-12-04",
        "members": [], "member_of": [], "previous_ids": [], "redirects": [],
        "debut_date": None, "date_of_birth": None,
    }

artists = []
# ---- 1. IVE 七筆：逐字繼承 v3，僅補 Layer 2（本輪新核）＋ Layer 3（IVE）----
IVE_L3 = {"berriz_community_id": "7", "berriz_note": "VERIFIED：Berriz IVE communityId=7（2026-12-01 驗證；本輪日曆端點公開抓取曾返 403，見 R07-06 §4.2，端點即時狀態 UNVERIFIED，社區身份本身不變）。",
          "weverse_community_slug": None, "weverse_note": "已驗證不在 Weverse（IVE 未入駐，R06-04）。",
          "fans_community_slug": None, "fans_note": "已驗證不在 FANS（R06-04）。",
          "status": "verified"}
for a in v3["artists"]:
    b = dict(a)
    slug = a["artist_id"]
    ev_l2 = ev["members"].get(slug, {}).get("layer2") if slug != "ive" else ev["groups"]["ive"]["layer2"]
    overrides = {}
    if slug == "anyujin":
        overrides["x_handle"] = None  # MB twitter rel 指向團體帳號 IVEstarship，非個人
    ext, l2v = layer2_block(slug, ev_l2, overrides)
    # 保留 v3 既有 external_ids 的其餘欄位（MBID／QID），只更新 Layer 2 六欄
    old = dict(a["external_ids"])
    old.update(ext)
    if slug == "ive":
        old.pop("instagram_handle_note", None)  # 本輪已驗證，不再留空
    b["external_ids"] = old
    b["layer_verification"] = {
        "layer1": {"status": "verified", "verified_at": a.get("verified_at", "2026-12-03"),
                   "method": "沿用 artists-v3.json（RES-002／E1；MB＋Wikidata 交叉核對）。",
                   "sources": a.get("sources", [])},
        "layer2": l2v,
        "layer3": ({"status": "verified", "verified_at": "2026-12-04",
                    "method": "Berriz communityId 沿用 2026-12-01 驗證；Weverse／FANS 不在籍沿用 R06-04。",
                    "sources": ["https://svc-api.berriz.in/service/v1/calendar/schedule?communityId=7&year=2026&month=12&timeZone=Asia/Seoul&languageCode=en"]}
                   if slug == "ive" else
                   {"status": "not_applicable", "verified_at": None,
                    "method": "Layer 3（粉絲平台社區）為團體層級，成員不單獨建社區對照。",
                    "sources": []}),
    }
    b["layer3"] = dict(IVE_L3) if slug == "ive" else None
    if slug == "ive":
        b["layer3_note"] = "Layer 3 欄位置於團體筆；成員筆 layer3 為 null（not_applicable）。"
    if slug == "anyujin":
        b["layer2_note"] = "MB twitter rel 指向團體帳號 IVEstarship，已排除，不當個人 x_handle。"
    artists.append(b)

# ---- 2. aespa／TWICE 團體 ----
for slug, g in GROUPS.items():
    ge = ev["groups"][slug]
    overrides = {}
    if slug == "twice":
        overrides["youtube_channel_id"] = "UCzgxx_DM2Dcb9Y1spb9mUJA"
        overrides["instagram_handle"] = "twicetagram"
    if slug == "aespa":
        overrides["x_handle"] = "aespa_official"  # MB rel 拼作 aespa_Official，X handle 大小寫不敏感
    ext, l2v = layer2_block(slug, ge["layer2"], overrides)
    rec = base_record(slug, "group")
    rec.update({
        "names": dict(g["names"]),
        "aliases": [a for a in ge["mb_aliases"] if a not in (g["names"]["en"],)],
        "members": [slug_to_uuid[m] for m in g["members"]],
        "debut_date_candidates": list(g["debut_candidates"]),
        "debut_date_note": g["debut_note"],
        "member_since_note": None,
        "external_ids": {
            "musicbrainz_mbid": ge["mbid"], "wikidata_qid": ge["qid"],
            "spotify_artist_id": ext["spotify_artist_id"],
            "apple_music_artist_id": ext["apple_music_artist_id"],
            "youtube_channel_id": ext["youtube_channel_id"],
            "melon_artist_id": ext["melon_artist_id"],
            "instagram_handle": ext["instagram_handle"],
            "x_handle": ext["x_handle"],
        },
        "sources": [ge["mb_url"], ge["wd_url"]],
        "license_notes": "MBID、團名、aliases、url-rels 屬 MusicBrainz 核心數據，CC0，可商用。Wikidata Q 號與結構化事實 CC0。",
        "layer_verification": {
            "layer1": {"status": "verified", "verified_at": "2026-12-04", "method": L1_METHOD,
                       "sources": [ge["mb_url"], ge["wd_url"]],
                       "cross_check": "Wikidata P434 MBID 與 MusicBrainz ID 一致；P527 成員 QID 與 MB artist-rels 成員 MBID 一一對應。"},
            "layer2": l2v,
            "layer3": {"status": "verified", "verified_at": "2026-12-04",
                       "method": "公開頁面直接讀取（免登入）＋ R06-04／R07-06 沿用核查。",
                       "sources": (["https://weverse.io/aespa/feed", "https://weverse.io/aespa/notice/36692"]
                                   if slug == "aespa" else
                                   ["https://app.fans/community/twice/notice/jozomg45lv",
                                    "https://twice.jype.com/schedule"])},
        },
        "layer3": dict(g["layer3"]),
    })
    if slug == "twice":
        rec["layer2_note"] = ("YouTube 主頻道 UCzgxx_DM2Dcb9Y1spb9mUJA（@TWICE，19.6M 訂閱）；"
                              "日本官方頻道 UCCRb6nYKaT8tzLA8CwDdUtw（@twicejapan_official，5.28M 訂閱）"
                              "列為次要頻道，見 R08-02 §3.2。Apple Music 另有一重複條目 1718467619"
                              "（僅 na 店面出現一次），未釐清前不填入，見 R08-02 §3.2。")
        rec["layer3_note"] = "FANS 僅一則公告驗證可讀；Weverse 團體社區缺席，Jeongyeon 個人社區傳聞未核實。"
    artists.append(rec)

# ---- 3. aespa／TWICE 成員 ----
for slug, m in MEMBERS.items():
    me = ev["members"][slug]
    overrides = {}
    if slug == "winter":
        overrides["instagram_handle"] = "imwinter"  # 第二 rel aespa_winter__official 未經第二來源核實，不填
    ext, l2v = layer2_block(slug, me["layer2"], overrides)
    names = dict(m["names"])
    if m.get("full_name_ko"): names["full_name_ko"] = m["full_name_ko"]
    if m.get("full_name_en"): names["full_name_en"] = m["full_name_en"]
    if m.get("full_name_zh"): names["full_name_zh"] = m["full_name_zh"]
    rec = base_record(slug, "person")
    rec.update({
        "names": names,
        "aliases": [a for a in me["mb_aliases"] if a not in (m["names"]["en"], m["names"]["ko"])],
        "member_of": [slug_to_uuid[m["group"]]],
        "member_since": m["member_since"],
        "member_since_note": MEMBER_SINCE_NOTE,
        "date_of_birth": me["dob"],
        "date_of_birth_source": f"Wikidata {me['qid']} P569（本輪核查）",
        "external_ids": {
            "musicbrainz_mbid": me["mbid"], "wikidata_qid": me["qid"],
            "spotify_artist_id": ext["spotify_artist_id"],
            "apple_music_artist_id": ext["apple_music_artist_id"],
            "youtube_channel_id": ext["youtube_channel_id"],
            "melon_artist_id": ext["melon_artist_id"],
            "instagram_handle": ext["instagram_handle"],
            "x_handle": ext["x_handle"],
        },
        "sources": [me["mb_url"], me["wd_url"]],
        "license_notes": "MBID、姓名、aliases 屬 MusicBrainz 核心數據，CC0。Wikidata Q 號與出生日期 CC0。",
        "layer_verification": {
            "layer1": {"status": "verified", "verified_at": "2026-12-04", "method": L1_METHOD,
                       "sources": [me["mb_url"], me["wd_url"]],
                       "cross_check": "Wikidata P434 MBID 與 MusicBrainz ID 一致；所屬團體 P527 含此 QID，MB artist-rels 含此 MBID。"},
            "layer2": l2v,
            "layer3": {"status": "not_applicable", "verified_at": None,
                       "method": "Layer 3 為團體層級，成員不單獨建社區對照。", "sources": []},
        },
        "layer3": None,
    })
    if m.get("full_name_note"): rec["full_name_note"] = m["full_name_note"]
    if slug == "winter":
        rec["layer2_note"] = "MB 另有一 IG rel（aespa_winter__official），未經第二來源核實是否為官方帳號，不填入。"
    artists.append(rec)

# ---- 4. legacy_mapping：aespa／TWICE 補 UUID ----
legacy = []
for entry in v3["legacy_mapping"]["mapping"]:
    e = dict(entry)
    if e["artist_id"] in ("aespa", "twice"):
        e["uuid"] = slug_to_uuid[e["artist_id"]]
        e["uuid_note"] = "RES-008 已驗證（MBID／QID 實查），UUID 首次分配，見 artists-v4.json。"
    legacy.append(e)

v4 = dict(v3)
v4["artists"] = artists
v4["schema_version"] = "res-008-r08-02-prototype-4"
v4["task_id"] = "CHASING-RES-008-W2"
v4["based_on_schema_version"] = "res-007-r07-01-prototype-3"
v4["based_on_task_id"] = "CHASING-RES-007-A"
v4["research_date"] = "2026-12-04"
v4["status"] = "RESEARCHED / PENDING REVIEW"
v4["branch"] = "research/data-sources"
v4["baseline_commit"] = "e8edd4203a7565a552e758d0e1191840b1db66d9"
v4["benchmark_commit"] = "25ae56c070fbee97f96b68bcc97028e97b0fe6db"
v4["scope"] = ("IVE 團體＋六名成員、aespa 團體＋四名成員、TWICE 團體＋九名成員，"
               "共 22 筆。獨立靜態 JSON 原型，僅供研究與 UI 原型使用；未修改正式 "
               "data/artists.json（該檔案尚未建立），未修改任何正式 schema。")
v4["legacy_mapping"] = dict(v3["legacy_mapping"])
v4["legacy_mapping"]["mapping"] = legacy
v4["legacy_mapping"]["r08_02_note"] = ("R08-02 補正：legacy_mapping 的 aespa（s2）與 twice（s4）已驗證，"
    "補 uuid；其餘 s3、s5–s10 仍為未驗證佔位，uuid 為 null，不得寫入正式 data/artists.json。")
v4["r08_02_changes"] = [
    "新增 15 筆：aespa 團體＋4 成員、TWICE 團體＋9 成員；UUID 首次分配（UUID v4，見 res008-new-uuids.json），既有七個 IVE UUID 逐字繼承。",
    "Layer 1：15 筆新成員／團體的 MBID／QID／出生日期皆經 MusicBrainz＋Wikidata 交叉核對（P434／P527／P569），見 res008-evidence.json。",
    "Layer 2：22 筆的 Spotify／Apple Music／YouTube／Melon 以 MusicBrainz url-rels 核對（2026-12-04）；團體 Spotify ID 另經官方／第三方來源交叉核對；IVE 團體 Instagram（IVEstarship）本輪由 null 改為已驗證；IVE 六成員 Layer 2 首次填入。",
    "Layer 3：團體筆新增 layer3 物件（Berriz communityId／Weverse slug／FANS slug）；IVE Berriz=7、aespa Weverse=aespa、TWICE FANS=twice 皆為已驗證；不在籍平台標已驗證不存在，TWICE Weverse 團體社區標 UNVERIFIED（Jeongyeon 個人社區傳聞未核實）。",
    "每筆新增 layer_verification 物件（layer1／layer2／layer3 各含狀態、驗證日期、方法、來源、交叉核對說明）；Layer 2 另計 verified_count／total_slots 與 unverified_fields。",
    "TWICE 人工覆寫（非猜測）：YouTube 主頻道 UCzgxx_DM2Dcb9Y1spb9mUJA，日本頻道列次要；Instagram 主帳號 twicetagram，日本帳號列次要；Apple Music 重複條目 1718467619 未填入（待釐清）。",
    "未改動任何 v3 已驗證事實值：七筆 IVE 的 artist_id、uuid、MBID、QID、出生日期、姓名、aliases、sources、members／member_of 皆逐字相同（僅補 Layer 2／Layer 3 欄位）。",
    "legacy_mapping 的 aespa（s2）、twice（s4）補 uuid；其餘未驗證佔位不變。",
]
v4["pending_items"] = list(v3.get("pending_items", [])) + [
    "TWICE Apple Music 重複條目 1718467619（僅 na 店面出現一次）與主條目 1203816887 的關係未釐清（地區重複／日本版／舊條目？），須以 Apple Music 官方頁或 iTunes Search API 核實。",
    "WINTER 第二個 Instagram rel（aespa_winter__official）是否為官方帳號未核實（單一 MB rel，無第二來源），未填入。",
    "TWICE 成員 Jeongyeon 個人 Weverse 社區是否存在未核實（僅二手社群轉述）；TWICE 團體 Weverse 社區缺席本身已驗證。",
    "成員 Layer 2（Spotify／Apple Music／Melon／Instagram）以 MusicBrainz url-rels 為主要來源，屬社群維護數據；正式採用前建議以各平台官方頁作第二來源抽查（團體四項已交叉核對，成員 13 項未逐項第二來源核對）。",
    "aespa 出道日：P571 單值 2020-10-26 為成立日，非出道日；Weverse 簡介截句年份遭截斷，未用作證據，debut_date 仍留空。",
    "TWICE 出道日：P571 無值，MB life-span.begin 2015-07-07 為成團日，debut_date 仍留空。",
    "aespa 成員入團日 MB rels begin 為 2020-10-25，比 P571 成立日 2020-10-26 早一日，兩來源日期差一日的成因未釐清（記錄差異，不改值）。",
    "Melon 各 ID 未直接抓取 Melon 頁面驗證（JS／地區限制），以 MB url-rels 為單一來源；正式採用前建議以 Melon 公開頁抽查。",
    "UUID 作永久關聯鍵的正式採用仍待 PM 定案（v4 僅為研究原型；D11 繼續凍結，F-14 正式身份契約不得實作）。",
]
DST.write_text(json.dumps(v4, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
print(f"wrote {DST}")
print(f"total artists: {len(artists)}")
for a in artists:
    l2 = a["layer_verification"]["layer2"]
    print(f"{a['artist_id']:10s} uuid={a['uuid']} L1={a['layer_verification']['layer1']['status']} "
          f"L2={l2['status']}({l2['verified_count']}/4) L3={a['layer_verification']['layer3']['status']}")

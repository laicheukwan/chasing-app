#!/usr/bin/env python3
"""CHASING-RES-007-A：Artist Registry v3＋Event Registry v1 驗證腳本。

驗證分層（沿用 R06-01 §6.1）：
- Layer 1 格式檢查：離線靜態執行，無需外部服務；通過只代表檔案寫得對。
- Layer 2 身份核實：人工比對（MBID／QID 是否指向同一真實藝人、同名消歧、
  合併／改名／重定向判定），本腳本不做，只檢查機器可驗的形狀與一致性。
- Layer 3 外部 API 實測：本腳本不呼叫 MusicBrainz／Wikidata；MBID／QID 值沿用
  RES-002／E1 已驗證結果，僅比對 v2 快照值是否逐字一致（v3 檔案層級檢查）。

v3 規則變更（見 R07-01 §2）：關聯鍵由 artist_id slug 改為 uuid。
- members／member_of／part_of／Event.artist_ids 一律填 uuid（UUID v4 且須為
  登錄在案的藝人 uuid）；slug、MBID、QID、alias 為映射層，不得作關聯值。
- redirects 條目可用 slug 或 uuid 書寫，但必須能解析到同一筆藝人；
  被合併筆的 redirect_to 不得指向自己，重定向鏈終點須為現存 active 紀錄。
- 既有 14 個夾具（fixtures.json）為 v2 規則下撰寫、檔案凍結未改：
  本腳本以 v3 規則執行，比對對象為預期 verdict（PASS／FAIL），不比對
  expected_failed_rules 的字面值；規則編號的 v2→v3 對照見 R07-04 §2，
  verdict 一致即為通過，規則差異逐案列出、不竄改夾具。

用法：
  python3 validate-res007.py [--log prototype/test-log-res007.md]
預設驗證全部四項：artists-v3.json、events-v1.json、
fixtures.json（14 案）、fixtures-events-res007.json（13 案）。
只做唯讀校驗，不寫入、不改檔（--log 除外，寫入測試日誌）。
退出碼 0 為全部 verdict 與預期一致，1 為有不一致。
"""
import json
import re
import sys
from datetime import date, datetime
from pathlib import Path
from zoneinfo import ZoneInfo

HERE = Path(__file__).parent
KST = ZoneInfo("Asia/Seoul")

UUID_V4_RE = re.compile(r"^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$")
SLUG_RE = re.compile(r"^[a-z0-9]+(-[a-z0-9]+)*$")
QID_RE = re.compile(r"^Q\d+$")
ISO_DATE_RE = re.compile(r"^\d{4}-\d{2}-\d{2}$")
EVENT_ID_RE = re.compile(r"^evt-[a-z0-9]+(-[a-z0-9]+)*$")
SOURCE_RECORD_RE = re.compile(r"^[a-z0-9][a-z0-9-]*:[A-Za-z0-9][A-Za-z0-9_.\-]*$")
TIME_KST_RE = re.compile(r"^([01]\d|2[0-3]):[0-5]\d KST$")


def is_real_date(s):
    if not isinstance(s, str) or not ISO_DATE_RE.match(s):
        return False
    try:
        date.fromisoformat(s)
        return True
    except ValueError:
        return False


def parse_utc(s):
    """解析 ISO 8601 UTC 時間；失敗回傳 None。接受尾端 Z。"""
    if not isinstance(s, str):
        return None
    try:
        return datetime.fromisoformat(s.replace("Z", "+00:00"))
    except ValueError:
        return None


def find_empty_strings(obj, path="$"):
    """遞迴找出所有空字串值，回傳路徑清單。"""
    out = []
    if isinstance(obj, dict):
        for k, v in obj.items():
            out += find_empty_strings(v, f"{path}.{k}")
    elif isinstance(obj, list):
        for i, v in enumerate(obj):
            out += find_empty_strings(v, f"{path}[{i}]")
    elif obj == "":
        out.append(path)
    return out


class Checker:
    """收集 (rule, ok, detail)；failures() 回傳失敗的規則清單。"""

    def __init__(self, label):
        self.label = label
        self.results = []  # (rule, ok, detail)

    def check(self, rule, ok, detail=""):
        self.results.append((rule, bool(ok), detail))
        return bool(ok)

    def failures(self):
        return [(r, d) for r, ok, d in self.results if not ok]

    def failed_rules(self):
        return sorted({r for r, _ in self.failures()})


# ---------------------------------------------------------------- 藝人驗證
def resolve_artist(artists, ref):
    """以 uuid 或 artist_id slug 解析藝人；找不到回傳 None。"""
    if not isinstance(ref, str):
        return None
    for a in artists:
        if a.get("uuid") == ref or a.get("artist_id") == ref:
            return a
    return None


def validate_artist_dataset(data, label):
    c = Checker(label)
    artists = data.get("artists")
    if not isinstance(artists, list) or not artists:
        c.check("R-artists-present", False, "artists 缺失或為空")
        return c
    c.check("R-artists-present", True, f"共 {len(artists)} 筆")

    required = ["artist_id", "uuid", "type", "status", "names", "external_ids",
                "members", "member_of", "previous_ids", "redirects",
                "verification_status", "sources"]
    for a in artists:
        aid = a.get("artist_id", "?")
        for f in required:
            c.check(f"R-required-fields[{aid}.{f}]", f in a, "" if f in a else f"缺欄位 {f}")
        if "names" in a:
            c.check(f"R-names-en-ko-present[{aid}]",
                    bool(a["names"].get("en")) and bool(a["names"].get("ko")))
        if "external_ids" in a:
            for k in ("musicbrainz_mbid", "wikidata_qid"):
                c.check(f"R-external-id-key[{aid}.{k}]", k in a["external_ids"])

    ids = [a["artist_id"] for a in artists]
    c.check("R-artist-id-slug",
            all(isinstance(i, str) and SLUG_RE.match(i) for i in ids), ",".join(ids))
    c.check("R-artist-id-unique", len(ids) == len(set(ids)))

    uuids = [a.get("uuid") for a in artists]
    c.check("R-uuid-v4", all(isinstance(u, str) and UUID_V4_RE.match(u) for u in uuids),
            "有 uuid 非 v4" if not all(isinstance(u, str) and UUID_V4_RE.match(u) for u in uuids) else "")
    c.check("R-uuid-unique", len(uuids) == len(set(uuids)))
    uuid_to_id = {}
    one_to_one = True
    for a in artists:
        if a.get("uuid") in uuid_to_id and uuid_to_id[a["uuid"]] != a["artist_id"]:
            one_to_one = False
        uuid_to_id[a["uuid"]] = a["artist_id"]
    id_to_uuid = {}
    for a in artists:
        if a["artist_id"] in id_to_uuid and id_to_uuid[a["artist_id"]] != a.get("uuid"):
            one_to_one = False
        id_to_uuid[a["artist_id"]] = a.get("uuid")
    c.check("R-uuid-artist-id-1to1", one_to_one and all(a.get("uuid") != a["artist_id"] for a in artists))

    for key, rule_fmt, rule_uniq in (
            ("musicbrainz_mbid", "R-mbid-format", "R-mbid-unique"),
            ("wikidata_qid", "R-qid-format", "R-qid-unique")):
        vals = [a["external_ids"].get(key) for a in artists
                if isinstance(a.get("external_ids"), dict)]
        nonnull = [v for v in vals if v is not None]
        pat = UUID_V4_RE if key == "musicbrainz_mbid" else QID_RE
        c.check(rule_fmt, all(isinstance(v, str) and pat.match(v) for v in nonnull),
                f"{len(nonnull)} 個非空值")
        c.check(rule_uniq, len(nonnull) == len(set(nonnull)),
                f"{len(nonnull)} 個非空值中有重複" if len(nonnull) != len(set(nonnull)) else "")

    c.check("R-no-empty-string",
            find_empty_strings(data) == [],
            "; ".join(find_empty_strings(data)[:5]))

    for a in artists:
        aid = a.get("artist_id", "?")
        for f in ("date_of_birth", "debut_date", "member_since"):
            v = a.get(f)
            if v is not None:
                c.check(f"R-date-valid[{aid}.{f}]", is_real_date(v), str(v))
        for i, cand in enumerate(a.get("debut_date_candidates") or []):
            c.check(f"R-date-candidates[{aid}[{i}]]", is_real_date(cand), str(cand))
        v = a.get("verified_at")
        if v is not None:
            c.check(f"R-date-valid[{aid}.verified_at]", is_real_date(v), str(v))

    for a in artists:
        aid = a.get("artist_id", "?")
        ext = a.get("external_ids") or {}
        mbid, qid = ext.get("musicbrainz_mbid"), ext.get("wikidata_qid")
        vs = a.get("verification_status")
        c.check(f"R-verification-status-enum[{aid}]", vs in {"verified", "partial", "unverified"})
        ok = True
        why = ""
        if vs == "verified" and (mbid is None or qid is None):
            ok, why = False, "verified 須 MBID 與 QID 皆非空"
        elif vs == "partial" and mbid is None and qid is None:
            ok, why = False, "partial 至少須有一項外部 ID"
        c.check(f"R-status-consistency[{aid}]", ok, why)
        if mbid is None and qid is None:
            c.check(f"R-empty-external-ids[{aid}]", vs == "unverified",
                    "雙缺外部 ID 須標 unverified" if vs != "unverified" else "雙缺＋unverified，合法建檔")
        if vs == "verified":
            c.check(f"R-verified-at[{aid}]", bool(a.get("verified_at")) and is_real_date(a.get("verified_at")),
                    "verified 筆須有合法 verified_at")
        st = a.get("status")
        c.check(f"R-status-enum[{aid}]", st in {"active", "merged", "disbanded"}, str(st))
        c.check(f"R-type-enum[{aid}]", a.get("type") in {"group", "person", "subunit"}, str(a.get("type")))
        if a.get("type") == "subunit":
            part = a.get("part_of") or []
            c.check(f"R-subunit-part-of[{aid}]",
                    len(part) > 0 and all(resolve_artist(artists, p) is not None for p in part))
        srcs = a.get("sources")
        c.check(f"R-sources-present[{aid}]",
                isinstance(srcs, list) and len(srcs) >= 1 and all(isinstance(s, str) and s for s in srcs))
        # previous_ids 形狀
        for i, p in enumerate(a.get("previous_ids") or []):
            okp = all(k in p for k in ("id", "field", "change_date", "reason", "source"))
            if okp and p.get("change_date") is not None:
                okp = is_real_date(p["change_date"])
            c.check(f"R-previous-ids[{aid}[{i}]]", okp, str(p)[:120])

    # 關聯：v3 規則——members／member_of／part_of 一律填 uuid，且須解析到登錄藝人
    uuid_set = {a.get("uuid") for a in artists}
    for a in artists:
        aid = a.get("artist_id", "?")
        for field in ("members", "member_of", "part_of"):
            vals = a.get(field) or []
            if field == "part_of" and not vals:
                continue
            for v in vals:
                c.check(f"R-assoc-uses-uuid[{aid}.{field}]",
                        isinstance(v, str) and UUID_V4_RE.match(v) is not None,
                        f"{v} 非 UUID v4（映射層 slug／MBID 不得作關聯值）")
                c.check(f"R-assoc-target-exists[{aid}.{field}]",
                        v in uuid_set, f"{v} 不在登錄藝人 uuid 內")
    # 雙向一致性（以 uuid 比對）
    for a in artists:
        for m in a.get("members") or []:
            t = resolve_artist(artists, m)
            if t is not None:
                c.check(f"R-members-bidirectional[{a.get('artist_id')}->{t.get('artist_id')}]",
                        a.get("uuid") in (t.get("member_of") or []),
                        "團體列出成員，但成員 member_of 未指回團體")
    for a in artists:
        for g in a.get("member_of") or []:
            t = resolve_artist(artists, g)
            if t is not None:
                c.check(f"R-members-bidirectional[{a.get('artist_id')}->{t.get('artist_id')}]",
                        a.get("uuid") in (t.get("members") or []),
                        "成員指回團體，但團體 members 未列出該成員")

    # 合併與重定向
    for a in artists:
        aid = a.get("artist_id", "?")
        ext = a.get("external_ids") or {}
        if a.get("status") == "merged":
            c.check(f"R-merge[{aid}]",
                    ext.get("musicbrainz_mbid") is None and ext.get("wikidata_qid") is None
                    and len(a.get("previous_ids") or []) > 0
                    and len(a.get("redirects") or []) > 0,
                    "被合併筆須清空 MBID／QID、previous_ids 與 redirects 非空")
            fields = {p.get("field") for p in a.get("previous_ids") or []}
            c.check(f"R-merge-previous-ids-complete[{aid}]",
                    "musicbrainz_mbid" in fields and "wikidata_qid" in fields,
                    "previous_ids 須同時留檔舊 MBID 與舊 QID")
        for i, r in enumerate(a.get("redirects") or []):
            base = f"R-redirect-shape[{aid}[{i}]]"
            ok = all(k in r for k in ("merged_from", "redirect_to", "merged_at"))
            if ok:
                ok = is_real_date(r["merged_at"])
            c.check(base, ok, str(r)[:160])
            if not all(k in r for k in ("merged_from", "redirect_to")):
                continue
            mf = resolve_artist(artists, r["merged_from"])
            rt = resolve_artist(artists, r["redirect_to"])
            c.check(f"R-redirect-resolves[{aid}[{i}]]", mf is not None and rt is not None,
                    f"merged_from={r['merged_from']} redirect_to={r['redirect_to']} 須解析到藝人")
            if mf is None or rt is None:
                continue
            if r.get("merged_from_uuid") is not None:
                c.check(f"R-redirect-uuid-matches-slug[{aid}[{i}]]",
                        r["merged_from_uuid"] == mf.get("uuid"),
                        "merged_from_uuid 與 merged_from 須指向同一筆")
            if r.get("redirect_to_uuid") is not None:
                c.check(f"R-redirect-uuid-matches-slug[{aid}[{i}]]",
                        r["redirect_to_uuid"] == rt.get("uuid"),
                        "redirect_to_uuid 與 redirect_to 須指向同一筆")
            if a.get("status") == "merged":
                c.check(f"R-redirect-no-self-loop[{aid}[{i}]]",
                        mf.get("uuid") == a.get("uuid") and rt.get("uuid") != a.get("uuid")
                        and rt.get("status") == "active",
                        "被合併筆的 merged_from 須為自己，redirect_to 須為另一筆 active 紀錄")
            elif a.get("status") == "active":
                c.check(f"R-redirect-no-self-loop[{aid}[{i}]]",
                        rt.get("uuid") == a.get("uuid") and mf.get("uuid") != a.get("uuid")
                        and mf.get("status") == "merged",
                        "主筆的 redirect_to 須為自己，merged_from 須為另一筆 merged 紀錄")
    # 重定向鏈不得成環：由每筆 merged 出發，沿 redirect_to 走，須終於 active
    by_uuid = {a.get("uuid"): a for a in artists}
    for a in artists:
        if a.get("status") != "merged":
            continue
        seen, cur = set(), a
        ok, why = True, ""
        for _ in range(len(artists) + 1):
            if cur.get("uuid") in seen:
                ok, why = False, "重定向鏈成環"
                break
            seen.add(cur.get("uuid"))
            reds = cur.get("redirects") or []
            if not reds:
                ok, why = False, "merged 筆無 redirects"
                break
            nxt = resolve_artist(artists, reds[0].get("redirect_to"))
            if nxt is None:
                ok, why = False, "redirect_to 無法解析"
                break
            if nxt.get("status") == "active":
                break
            cur = nxt
        else:
            ok, why = False, "重定向鏈過長／未終於 active"
        c.check(f"R-redirect-chain-terminates[{a.get('artist_id')}]", ok, why)

    # legacy_mapping（若有）
    lm = data.get("legacy_mapping")
    if isinstance(lm, dict):
        mapping = lm.get("mapping") or []
        lids = [m.get("legacy_star_id") for m in mapping]
        c.check("R-legacy-mapping-ids-unique", len(lids) == len(set(lids)))
        for m in mapping:
            aid = m.get("artist_id", "?")
            c.check(f"R-legacy-mapping[{m.get('legacy_star_id')}]",
                    isinstance(aid, str) and SLUG_RE.match(aid) is not None,
                    "legacy_mapping.artist_id 須為 slug")
            target = resolve_artist(artists, aid)
            if target is None:
                c.check(f"R-legacy-mapping-unverified-noted[{m.get('legacy_star_id')}]",
                        bool(m.get("note")) and "未驗證" in m["note"],
                        "對照目標不在 artists 內時須註明未驗證")
            if m.get("uuid") is not None:
                c.check(f"R-legacy-mapping-uuid[{m.get('legacy_star_id')}]",
                        target is not None and m["uuid"] == target.get("uuid"),
                        "legacy uuid 須與 artist_id 指向同一筆")
            else:
                c.check(f"R-legacy-mapping-uuid[{m.get('legacy_star_id')}]",
                        bool(m.get("uuid_note")),
                        "未驗證佔位 uuid 為 null 時須附 uuid_note")

    # 資料集內 events（夾具 FX-12）：artist_ids 一律填已登錄藝人 uuid
    for i, e in enumerate(data.get("events") or []):
        for v in e.get("artist_ids") or []:
            c.check(f"R-event-artist-ids-uses-uuid[events[{i}]]",
                    v in uuid_set,
                    f"{v} 非已登錄藝人 uuid（MBID／QID／slug 不得作行程關聯值）")

    # 名字不作識別碼（資訊性，永不失敗）
    c.check("R-same-name", True, "名字相同不報錯；消歧靠 uuid／MBID／QID")
    c.check("R-rename", True, "改名不改 uuid；舊名移入 aliases")
    return c


def validate_artist_file_v3(data, label):
    """artists-v3.json 檔案層級檢查（含與 v2 的 UUID 逐字比對）。"""
    c = validate_artist_dataset(data, label)
    c.check("R-v3-schema-version", data.get("schema_version") == "res-007-r07-01-prototype-3",
            str(data.get("schema_version")))
    c.check("R-v3-task-id", data.get("task_id") == "CHASING-RES-007-A", str(data.get("task_id")))
    c.check("R-v3-status", data.get("status") == "RESEARCHED / PENDING REVIEW", str(data.get("status")))
    c.check("R-v3-record-count-7", len(data.get("artists", [])) == 7,
            f"共 {len(data.get('artists', []))} 筆")
    c.check("R-v3-association-rule-uuid",
            "uuid" in str(data.get("association_rule", "")) and "永久關聯鍵" in str(data.get("association_rule", "")),
            "association_rule 須明定 uuid 為永久關聯鍵")
    v2_path = HERE / "artists-v2.json"
    if v2_path.exists():
        v2 = json.loads(v2_path.read_text(encoding="utf-8"))
        v2map = {a["artist_id"]: a["uuid"] for a in v2["artists"]}
        v3map = {a["artist_id"]: a["uuid"] for a in data["artists"]}
        c.check("R-v3-uuid-inherited-verbatim", v2map == v3map,
                "七個 UUID 須與 v2 逐字相同，不得重新分配")
        for k in ("artist_id", "type", "status", "names", "aliases", "date_of_birth",
                  "debut_date", "external_ids", "sources", "license_notes"):
            same = all(next(a for a in v2["artists"] if a["artist_id"] == aid).get(k)
                       == next(a for a in data["artists"] if a["artist_id"] == aid).get(k)
                       for aid in v2map)
            c.check(f"R-v3-facts-verbatim[{k}]", same, f"{k} 須與 v2 逐字相同")
    else:
        c.check("R-v3-uuid-inherited-verbatim", False, "找不到 artists-v2.json 無法比對")
    return c


# ---------------------------------------------------------------- 活動驗證
def validate_event_dataset(data, artist_uuids, label):
    c = Checker(label)
    events = data.get("events")
    if not isinstance(events, list) or not events:
        c.check("R-EV-events-present", False, "events 缺失或為空")
        return c
    c.check("R-EV-events-present", True, f"共 {len(events)} 筆")

    required = ["uuid", "event_id", "title", "artist_ids", "source_record_ids",
                "date", "date_precision", "status", "verification_status",
                "source_url", "first_seen_at", "history"]
    for e in events:
        eid = e.get("event_id", "?")
        for f in required:
            c.check(f"R-EV-required-fields[{eid}.{f}]", f in e, "" if f in e else f"缺欄位 {f}")

    uuids = [e.get("uuid") for e in events]
    c.check("R-EV-uuid-v4", all(isinstance(u, str) and UUID_V4_RE.match(u) for u in uuids))
    c.check("R-EV-uuid-unique", len(uuids) == len(set(uuids)),
            "有重複 event uuid" if len(uuids) != len(set(uuids)) else "")
    eids = [e.get("event_id") for e in events]
    c.check("R-EV-event-id-format",
            all(isinstance(x, str) and EVENT_ID_RE.match(x) for x in eids), ",".join(eids))
    c.check("R-EV-event-id-unique", len(eids) == len(set(eids)))

    by_uuid = {e.get("uuid"): e for e in events}
    by_eid = {e.get("event_id"): e for e in events}

    c.check("R-EV-no-empty-string",
            find_empty_strings(data) == [],
            "; ".join(find_empty_strings(data)[:5]))

    for e in events:
        eid = e.get("event_id", "?")
        for v in e.get("artist_ids") or []:
            c.check(f"R-EV-artist-ids-uses-uuid[{eid}]",
                    v in artist_uuids,
                    f"{v} 非已登錄藝人 uuid（MBID／QID／slug 不得作行程關聯值）")
        for s in e.get("source_record_ids") or []:
            c.check(f"R-EV-source-record-format[{eid}]",
                    isinstance(s, str) and SOURCE_RECORD_RE.match(s) is not None, str(s))
        c.check(f"R-EV-status-enum[{eid}]",
                e.get("status") in {"active", "cancelled", "changed", "merged"}, str(e.get("status")))
        c.check(f"R-EV-verification-status-enum[{eid}]",
                e.get("verification_status") in {"verified", "partial", "unverified", "pending_review"},
                str(e.get("verification_status")))
        c.check(f"R-EV-date-precision-enum[{eid}]",
                e.get("date_precision") in {"exact", "date_only", "month_only", "unknown"},
                str(e.get("date_precision")))
        c.check(f"R-EV-sources-present[{eid}]",
                isinstance(e.get("source_url"), str) and bool(e.get("source_url")))
        # 日期／時間真實性
        ok_date = is_real_date(e.get("date"))
        c.check(f"R-EV-dates-real[{eid}.date]", ok_date, str(e.get("date")))
        starts = parse_utc(e.get("starts_at_utc")) if e.get("starts_at_utc") is not None else None
        if e.get("starts_at_utc") is not None:
            c.check(f"R-EV-dates-real[{eid}.starts_at_utc]", starts is not None,
                    str(e.get("starts_at_utc")))
        if parse_utc(e.get("first_seen_at")) is None:
            c.check(f"R-EV-dates-real[{eid}.first_seen_at]", False, str(e.get("first_seen_at")))
        t = e.get("time")
        if t is not None:
            c.check(f"R-EV-time-parse[{eid}]",
                    t == "未公布" or TIME_KST_RE.match(t) is not None, str(t))
        # KST 一致性：date 須為 starts_at_utc 的 KST 日期；全日程須為 15:00Z 且 date = UTC 日期 +1
        if starts is not None and ok_date:
            kst_date = starts.astimezone(KST).date().isoformat()
            if e.get("is_all_day"):
                utc_time_ok = starts.strftime("%H:%M:%S") == "15:00:00"
                c.check(f"R-EV-kst-date-consistent[{eid}]",
                        utc_time_ok and e["date"] == kst_date,
                        f"全日程：starts_at_utc 須為 15:00Z（實為 {starts.strftime('%H:%M:%S')}Z），"
                        f"KST 日期須為 {kst_date}（實為 {e['date']}）")
            else:
                c.check(f"R-EV-kst-date-consistent[{eid}]",
                        e["date"] == kst_date,
                        f"starts_at_utc {e['starts_at_utc']} 的 KST 日期為 {kst_date}，date 卻為 {e['date']}")
        # 狀態一致性：來源衝突未解決不得標 verified
        if e.get("source_conflict"):
            c.check(f"R-EV-status-consistency[{eid}]",
                    e.get("verification_status") == "pending_review",
                    "來源衝突未解決，verification_status 須為 pending_review")
        if e.get("verification_status") == "verified":
            c.check(f"R-EV-status-consistency[{eid}]",
                    len(e.get("source_record_ids") or []) >= 1,
                    "verified 筆須至少有一個 source_record_id")
        # history
        hist = e.get("history")
        c.check(f"R-EV-history-present[{eid}]", isinstance(hist, list) and len(hist) >= 1)
        for i, hh in enumerate(hist or []):
            okh = isinstance(hh, dict) and "at" in hh and "change" in hh
            if okh:
                okh = parse_utc(hh["at"]) is not None and hh["change"] in {
                    "created", "linked", "postponed", "cancelled", "venue_changed",
                    "renamed", "merged", "split"}
            c.check(f"R-EV-history-shape[{eid}[{i}]]", okh, str(hh)[:120])
            if isinstance(hh, dict) and hh.get("change") == "postponed":
                c.check(f"R-EV-history-postponed[{eid}[{i}]]",
                        is_real_date(hh.get("old_date")) and is_real_date(hh.get("new_date")),
                        "postponed 須附舊日期 old_date 與新日期 new_date")
        # 合併
        if e.get("status") == "merged":
            reds = e.get("redirects") or []
            c.check(f"R-EV-merged-has-redirect[{eid}]",
                    len(reds) > 0 and e.get("merged_from") and e.get("merged_from_uuid") == e.get("uuid"),
                    "被合併筆須有 redirects、merged_from，且 merged_from_uuid 為自身 uuid")
            for i, r in enumerate(reds):
                ok = all(k in r for k in ("merged_from", "redirect_to", "merged_at"))
                if ok:
                    ok = is_real_date(r["merged_at"])
                c.check(f"R-EV-redirect-shape[{eid}[{i}]]", ok, str(r)[:160])
                tgt = by_uuid.get(r.get("redirect_to_uuid")) if isinstance(r, dict) else None
                c.check(f"R-EV-redirect-no-self-loop[{eid}[{i}]]",
                        tgt is not None and tgt.get("uuid") != e.get("uuid")
                        and tgt.get("status") == "active",
                        "redirect_to_uuid 須指向另一筆 active 活動")
                if r.get("merged_from_uuid") is not None:
                    c.check(f"R-EV-redirect-uuid-matches[{eid}[{i}]]",
                            r["merged_from_uuid"] == e.get("uuid"),
                            "被合併筆的 merged_from_uuid 須為自身 uuid")
        elif e.get("status") == "active":
            for i, r in enumerate(e.get("redirects") or []):
                tgt = by_uuid.get(r.get("redirect_to_uuid")) if isinstance(r, dict) else None
                src = by_uuid.get(r.get("merged_from_uuid")) if isinstance(r, dict) else None
                c.check(f"R-EV-redirect-no-self-loop[{eid}[{i}]]",
                        tgt is not None and tgt.get("uuid") == e.get("uuid")
                        and src is not None and src.get("status") == "merged",
                        "主筆的 redirect_to_uuid 須為自己，merged_from_uuid 須為另一筆 merged 活動")
            if e.get("merged_from_uuid"):
                src = by_uuid.get(e["merged_from_uuid"])
                c.check(f"R-EV-merged-from-resolves[{eid}]",
                        src is not None and src.get("status") == "merged",
                        "主筆 merged_from_uuid 須指向一筆 merged 活動")
        # 拆分：split_from 的來源須與至少一筆兄弟事件共享
        if isinstance(e.get("split_from"), dict):
            sid = e["split_from"].get("source_record_id")
            c.check(f"R-EV-split-shared-source[{eid}]",
                    sid in (e.get("source_record_ids") or [])
                    and sum(1 for o in events if sid in (o.get("source_record_ids") or [])) >= 2,
                    f"split_from {sid} 須出現在本筆 source_record_ids 且至少有兩筆共享")
    # 來源唯一性（非 merged 事件；拆分兄弟除外）
    src_to_events = {}
    for e in events:
        if e.get("status") == "merged":
            continue
        for s in e.get("source_record_ids") or []:
            src_to_events.setdefault(s, []).append(e)
    for s, evs in src_to_events.items():
        if len(evs) <= 1:
            continue
        split_ok = all(isinstance(x.get("split_from"), dict)
                       and x["split_from"].get("source_record_id") == s for x in evs)
        c.check(f"R-EV-source-unique-active[{s}]", split_ok,
                f"{s} 同時出現在 {len(evs)} 筆非 merged 活動（非拆分兄弟）")
    # legacy_event_ids 全域唯一
    legacy_seen = {}
    for e in events:
        for leg in e.get("legacy_event_ids") or []:
            if leg in legacy_seen:
                c.check(f"R-EV-legacy-unique[{e.get('event_id')}]", False,
                        f"{leg} 已用於 {legacy_seen[leg]}")
            else:
                legacy_seen[leg] = e.get("event_id")
    # （legacy id 總數見 R-EV-legacy-unique 的逐項檢查；無重複即通過。）
    # 靜默重複：同日＋同類型＋同平台＋同藝人＋同場次，不得有兩筆 active
    seen_keys = {}
    for e in events:
        if e.get("status") != "active":
            continue
        key = (e.get("date"), e.get("type"), e.get("platform"),
               tuple(sorted(e.get("artist_ids") or [])), e.get("session"))
        if key in seen_keys:
            c.check(f"R-EV-no-silent-duplicate[{e.get('event_id')}]", False,
                    f"與 {seen_keys[key]} 疑似同一活動（同日／同類型／同平台／同藝人／同場次）")
        else:
            seen_keys[key] = e.get("event_id")
    return c


# ---------------------------------------------------------------- 夾具執行
V2_TO_V3_RULES = {
    "R-mbid-unique": "R-mbid-unique",
    "R-uuid-v4": "R-uuid-v4",
    "R-uuid-unique": "R-uuid-unique",
    "R-uuid-artist-id-1to1": "R-uuid-artist-id-1to1",
    "R-assoc-target-exists": "R-assoc-target-exists",
    "R-date-valid": "R-date-valid",
    "R-members-bidirectional": "R-members-bidirectional",
    "R-assoc-uses-artist-id": "R-assoc-uses-uuid（v3 更名；語義反轉：uuid 為正確關聯值）",
    "R-event-artist-ids-uses-artist-id": "R-event-artist-ids-uses-uuid",
    "R-redirect-no-self-loop": "R-redirect-no-self-loop",
    "R-no-empty-string": "R-no-empty-string",
}


def run_fixture_file(path, kind, artist_uuids):
    """執行一個夾具檔；回傳 (lines, n_pass_verdict_match, n_total)。"""
    doc = json.loads(Path(path).read_text(encoding="utf-8"))
    lines = []
    matched = 0
    for case in doc["cases"]:
        ds = case["dataset"]
        if kind == "artist":
            c = validate_artist_dataset(ds, case["case_id"])
        else:
            c = validate_event_dataset(ds, artist_uuids, case["case_id"])
        actual = "PASS" if not c.failures() else "FAIL"
        expected = case["expected"]
        ok = actual == expected
        matched += 1 if ok else 0
        exp_rules = case.get("expected_failed_rules") or []
        act_rules = c.failed_rules()
        mapped = [V2_TO_V3_RULES.get(r, r) for r in exp_rules]
        lines.append(f"### {case['case_id']} {case['title']}")
        lines.append(f"- 預期 verdict：{expected}；實跑 verdict：{actual}；"
                     f"{'一致 ✅' if ok else '不一致 ❌'}")
        lines.append(f"- 預期觸發規則（v2 編號，夾具原文）：{exp_rules or ['—']}")
        lines.append(f"- 實跑觸發規則（v3 編號）：{act_rules or ['—']}")
        if kind == "artist" and exp_rules:
            lines.append(f"- 規則對照（v2→v3）：{mapped}")
        if not ok:
            lines.append(f"- 失敗明細：{c.failures()}")
        elif act_rules and expected == "FAIL":
            lines.append(f"- 備註：預期 FAIL 的負向測試，實跑亦 FAIL，verdict 一致。")
    return lines, matched, len(doc["cases"])


def main():
    log_path = None
    if "--log" in sys.argv:
        log_path = Path(sys.argv[sys.argv.index("--log") + 1])
    out = []
    out.append("# CHASING-RES-007-A 驗證執行輸出")
    out.append("")
    out.append("執行時間（UTC）：以檔案寫入時間為準；本腳本只做離線靜態檢查（Layer 1），"
               "不呼叫任何外部 API。")
    out.append("")

    # 1. artists-v3.json
    v3 = json.loads((HERE / "artists-v3.json").read_text(encoding="utf-8"))
    c3 = validate_artist_file_v3(v3, "artists-v3.json")
    out.append("## 1. artists-v3.json（Artist Registry v3 原型）")
    for r, ok, d in c3.results:
        if not ok:
            out.append(f"FAIL  {r} — {d}")
    n_fail = len(c3.failures())
    out.append(f"共 {len(c3.results)} 項檢查，通過 {len(c3.results) - n_fail} 項，失敗 {n_fail} 項。")
    out.append("")

    # 2. events-v1.json
    ev1 = json.loads((HERE / "events-v1.json").read_text(encoding="utf-8"))
    artist_uuids = {a["uuid"] for a in v3["artists"]}
    ce = validate_event_dataset(ev1, artist_uuids, "events-v1.json")
    out.append("## 2. events-v1.json（Event Registry v1 隔離原型，14 筆）")
    for r, ok, d in ce.results:
        if not ok:
            out.append(f"FAIL  {r} — {d}")
    n_fail_e = len(ce.failures())
    out.append(f"共 {len(ce.results)} 項檢查，通過 {len(ce.results) - n_fail_e} 項，失敗 {n_fail_e} 項。")
    out.append("")

    # 3. 既有 14 個身份夾具
    out.append("## 3. 既有 14 個身份夾具（prototype/fixtures/fixtures.json）")
    out.append("比對對象為預期 verdict（PASS／FAIL）；expected_failed_rules 為 v2 編號，"
               "僅作對照，不作字面比對。預期 FAIL 者為負向測試，實跑 FAIL 即為通過。")
    out.append("")
    lines, m1, t1 = run_fixture_file(HERE / "fixtures" / "fixtures.json", "artist", artist_uuids)
    out += lines
    out.append("")
    out.append(f"身份夾具 verdict 一致：{m1}/{t1} 案。")
    out.append("")

    # 4. 補充活動夾具
    out.append("## 4. 補充活動夾具（prototype/fixtures/fixtures-events-res007.json，13 案）")
    out.append("")
    lines, m2, t2 = run_fixture_file(HERE / "fixtures" / "fixtures-events-res007.json", "event", artist_uuids)
    out += lines
    out.append("")
    out.append(f"補充夾具 verdict 一致：{m2}/{t2} 案。")
    out.append("")

    total_ok = (n_fail == 0 and n_fail_e == 0 and m1 == t1 and m2 == t2)
    out.append("## 總結")
    out.append(f"- artists-v3.json：{'全部通過' if n_fail == 0 else f'{n_fail} 項失敗'}")
    out.append(f"- events-v1.json：{'全部通過' if n_fail_e == 0 else f'{n_fail_e} 項失敗'}")
    out.append(f"- 身份夾具：{m1}/{t1} 案 verdict 一致")
    out.append(f"- 補充活動夾具：{m2}/{t2} 案 verdict 一致")
    out.append(f"- 總判定：{'全部一致 ✅' if total_ok else '有不一致 ❌'}")
    text = "\n".join(out)
    print(text)
    if log_path:
        log_path.write_text(text + "\n", encoding="utf-8")
        print(f"\n[log written to {log_path}]")
    return 0 if total_ok else 1


if __name__ == "__main__":
    sys.exit(main())

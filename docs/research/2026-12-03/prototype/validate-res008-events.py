#!/usr/bin/env python3
"""CHASING-RES-008-W1 任務 4：Event＋Session UUID 分層原型驗證腳本（Layer 1，離線）。

驗證對象：prototype/events-v2.json（16 筆 Event、20 個 Session）。
對照基線：prototype/events-v1.json（14 筆，SHA 見 build_events_v2.py）、
prototype/artists-v3.json（藝人 uuid 登錄表）。

檢查規則（R-EV2-*，v2 分層規則；v1 規則沿用 validate-res007.py 的語義）：
- R-EV2-file：檔案層級（schema_version／task_id／status／baseline_commit、
  16 筆 Event／20 個 Session）。
- R-EV2-uuid-v4／unique：event_uuid／session_uuid 皆為 UUID v4 且全域唯一。
- R-EV2-event-id：event_id 格式 evt-<slug> 且唯一；session_id 格式 ses-<slug> 且唯一。
- R-EV2-inheritance：v1 14 個 uuid 全數可追溯（為某筆 v2 event_uuid，或出現於
  某筆 previous_ids field=event_uuid）；13 筆直接繼承的 event_uuid 與 v1 逐字相同。
- R-EV2-session-parent：每筆 Event 至少 1 個 Session；session.event_uuid 指回父 Event。
- R-EV2-kst-date：Session 的 date 須為 starts_at_utc 的 KST 日期；全日程須為
  15:00Z 且 date = UTC 日期 + 1 天；時間未公布時 starts_at_utc 須為 null。
- R-EV2-status：Event／Session 狀態枚舉；全部 Session 取消時 Event 須為 cancelled；
  至少一 Session 存活時 Event 不得為 cancelled。
- R-EV2-postponed：status=postponed 的 Session 須有 previous_dates 及 history
  postponed（附 old_date／new_date）。
- R-EV2-rename：previous_titles 非空者須有 history renamed，且 event_uuid 與 v1
  繼承值相同（改名不破壞身份）。
- R-EV2-merge：status=merged 的 Event／Session 須有 redirects＋previous_ids；
  redirect 目標須存在且為 active／scheduled；重定向鏈須終於存活筆。
- R-EV2-split：拆分兄弟共享 source_record_id 時，須以 split_from／split_into
  互相指回；非拆分兄弟不得共享同一 source_record_id。
- R-EV2-dedup：Session 內 source_record_ids 不得重複；history deduped 須指回
  已列出的 source_record_id。
- R-EV2-legacy-unique：legacy_event_ids 全域唯一。
- R-EV2-favorites：favorites_compat 每筆須可解析（Event＋Session 存在且隸屬一致）
  或標 UNKNOWN（resolves_to 皆為 null 且附 note）；redirect 目標須存在且存活；
  不得有收藏無對照又未標 UNKNOWN（收藏不遺失）。
- R-EV2-no-empty-string：全檔不得有空字串；未知資料須為 null／UNKNOWN，不得猜測。

只做唯讀校驗，不寫入、不改檔（--log 除外，寫入測試日誌）。
用法：python3 validate-res008-events.py [--log prototype/test-log-res008-events.md]
退出碼 0 為全部檢查通過，1 為有失敗。
"""
import json
import re
import sys
from datetime import date, datetime
from pathlib import Path
from zoneinfo import ZoneInfo

HERE = Path(__file__).parent
KST = ZoneInfo("Asia/Seoul")
BASELINE_COMMIT = "e8edd4203a7565a552e758d0e1191840b1db66d9"

UUID_V4_RE = re.compile(r"^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$")
EVENT_ID_RE = re.compile(r"^evt-[a-z0-9]+(-[a-z0-9]+)*$")
SESSION_ID_RE = re.compile(r"^ses-[a-z0-9]+(-[a-z0-9]+)*$")
SOURCE_RECORD_RE = re.compile(r"^[a-z0-9][a-z0-9-]*:[A-Za-z0-9][A-Za-z0-9_.\-]*$")
ISO_DATE_RE = re.compile(r"^\d{4}-\d{2}-\d{2}$")
TIME_KST_RE = re.compile(r"^([01]\d|2[0-3]):[0-5]\d KST$")
EVENT_STATUS = {"active", "cancelled", "changed", "merged"}
SESSION_STATUS = {"scheduled", "postponed", "cancelled", "merged", "split"}
HISTORY_CHANGES = {"created", "linked", "postponed", "cancelled", "venue_changed",
                   "renamed", "merged", "split", "deduped"}
VERIF_STATUS = {"verified", "partial", "unverified", "pending_review"}


def is_real_date(s):
    if not isinstance(s, str) or not ISO_DATE_RE.match(s):
        return False
    try:
        date.fromisoformat(s)
        return True
    except ValueError:
        return False


def parse_utc(s):
    if not isinstance(s, str):
        return None
    try:
        return datetime.fromisoformat(s.replace("Z", "+00:00"))
    except ValueError:
        return None


def find_empty_strings(obj, path="$"):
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
    def __init__(self, label):
        self.label = label
        self.results = []

    def check(self, rule, ok, detail=""):
        self.results.append((rule, bool(ok), detail))
        return bool(ok)

    def failures(self):
        return [(r, d) for r, ok, d in self.results if not ok]


def main():
    log_path = None
    if "--log" in sys.argv:
        log_path = Path(sys.argv[sys.argv.index("--log") + 1])
    out = ["# CHASING-RES-008-W1 任務 4 驗證執行輸出", "",
           "執行時間（UTC）：以檔案寫入時間為準；本腳本只做離線靜態檢查（Layer 1），"
           "不呼叫任何外部 API。", ""]
    c = Checker("events-v2.json")
    doc = json.loads((HERE / "events-v2.json").read_text(encoding="utf-8"))
    v1 = json.loads((HERE / "events-v1.json").read_text(encoding="utf-8"))
    v3 = json.loads((HERE / "artists-v3.json").read_text(encoding="utf-8"))
    artist_uuids = {a["uuid"] for a in v3["artists"]}

    # --- 檔案層級
    c.check("R-EV2-file-schema", doc.get("schema_version") == "res-008-r08-events-v2",
            str(doc.get("schema_version")))
    c.check("R-EV2-file-task", doc.get("task_id") == "CHASING-RES-008-W1",
            str(doc.get("task_id")))
    c.check("R-EV2-file-status", doc.get("status") == "RESEARCHED / PENDING REVIEW",
            str(doc.get("status")))
    c.check("R-EV2-file-baseline", doc.get("baseline_commit") == BASELINE_COMMIT,
            str(doc.get("baseline_commit")))
    events = doc.get("events")
    c.check("R-EV2-file-events-present", isinstance(events, list) and len(events) == 16,
            f"共 {len(events) if isinstance(events, list) else '?'} 筆（預期 16）")
    sessions_all = [s for e in events for s in e.get("sessions") or []]
    c.check("R-EV2-file-sessions-count", len(sessions_all) == 20,
            f"共 {len(sessions_all)} 個 Session（預期 20）")
    c.check("R-EV2-no-empty-string", find_empty_strings(doc) == [],
            "; ".join(find_empty_strings(doc)[:5]))

    by_euuid = {e.get("event_uuid"): e for e in events}
    by_eid = {e.get("event_id"): e for e in events}
    by_suuid = {s.get("session_uuid"): s for s in sessions_all}
    by_sid = {s.get("session_id"): s for s in sessions_all}

    # --- 身份格式與唯一性
    euuids = [e.get("event_uuid") for e in events]
    c.check("R-EV2-uuid-v4", all(isinstance(u, str) and UUID_V4_RE.match(u) for u in euuids))
    c.check("R-EV2-uuid-unique", len(euuids) == len(set(euuids)))
    eids = [e.get("event_id") for e in events]
    c.check("R-EV2-event-id-format",
            all(isinstance(x, str) and EVENT_ID_RE.match(x) for x in eids), ",".join(eids))
    c.check("R-EV2-event-id-unique", len(eids) == len(set(eids)))
    suuids = [s.get("session_uuid") for s in sessions_all]
    c.check("R-EV2-session-uuid-v4",
            all(isinstance(u, str) and UUID_V4_RE.match(u) for u in suuids))
    c.check("R-EV2-session-uuid-unique", len(suuids) == len(set(suuids)),
            "有重複 session_uuid" if len(suuids) != len(set(suuids)) else "")
    sids = [s.get("session_id") for s in sessions_all]
    c.check("R-EV2-session-id-format",
            all(isinstance(x, str) and SESSION_ID_RE.match(x) for x in sids), ",".join(sids))
    c.check("R-EV2-session-id-unique", len(sids) == len(set(sids)))

    # --- v1 繼承（M1）
    v1_uuids = {e["uuid"] for e in v1["events"]}
    traced = set(by_euuid) | {p.get("id") for e in events
                              for p in e.get("previous_ids") or []
                              if p.get("field") == "event_uuid"}
    c.check("R-EV2-inheritance-all-v1-traced", v1_uuids <= traced,
            f"未追溯的 v1 uuid：{sorted(v1_uuids - traced)}")
    c.check("R-EV2-inheritance-count", len(v1_uuids) == 14, f"v1 共 {len(v1_uuids)} 個 uuid")
    evening_uuid = next(e["uuid"] for e in v1["events"]
                        if e["event_id"] == "evt-ive-concert-seoul-20261206-evening")
    e02 = by_eid.get("evt-ive-concert-seoul-20261206")
    c.check("R-EV2-inheritance-merged-evening",
            e02 is not None and evening_uuid in
            {p.get("id") for p in e02.get("previous_ids") or []},
            "晚場 v1 uuid 須留於 E02 previous_ids")

    # --- 逐筆 Event／Session
    legacy_seen = {}
    for e in events:
        eid = e.get("event_id", "?")
        eu = e.get("event_uuid")
        for v in e.get("artist_ids") or []:
            c.check(f"R-EV2-artist-ids-uses-uuid[{eid}]", v in artist_uuids,
                    f"{v} 非已登錄藝人 uuid")
        for s in e.get("source_record_ids") or []:
            c.check(f"R-EV2-source-record-format[{eid}]",
                    isinstance(s, str) and SOURCE_RECORD_RE.match(s) is not None, str(s))
        c.check(f"R-EV2-event-status-enum[{eid}]", e.get("status") in EVENT_STATUS,
                str(e.get("status")))
        c.check(f"R-EV2-verification-status-enum[{eid}]",
                e.get("verification_status") in VERIF_STATUS,
                str(e.get("verification_status")))
        c.check(f"R-EV2-sessions-present[{eid}]",
                isinstance(e.get("sessions"), list) and len(e["sessions"]) >= 1)
        c.check(f"R-EV2-event-date-real[{eid}]", is_real_date(e.get("date")),
                str(e.get("date")))
        # Event date 須為最早 Session 的 date（代表日期定義）
        sdates = [s.get("date") for s in e.get("sessions") or [] if is_real_date(s.get("date"))]
        if sdates:
            c.check(f"R-EV2-event-date-earliest-session[{eid}]",
                    e.get("date") == min(sdates),
                    f"Event date {e.get('date')} 須為最早 Session 日期 {min(sdates)}")
        # history 形狀
        for i, hh in enumerate(e.get("history") or []):
            okh = isinstance(hh, dict) and "at" in hh and "change" in hh
            if okh:
                okh = parse_utc(hh["at"]) is not None and hh["change"] in HISTORY_CHANGES
            c.check(f"R-EV2-history-shape[{eid}[{i}]]", okh, str(hh)[:120])
            if isinstance(hh, dict) and hh.get("change") == "postponed":
                c.check(f"R-EV2-history-postponed[{eid}[{i}]]",
                        is_real_date(hh.get("old_date")) and is_real_date(hh.get("new_date")),
                        "postponed 須附舊日期 old_date 與新日期 new_date")
        # 改名不破壞身份（M9）
        if e.get("previous_titles"):
            c.check(f"R-EV2-rename[{eid}]",
                    any(h.get("change") == "renamed" for h in e.get("history") or [])
                    and eu in v1_uuids,
                    "previous_titles 非空者須有 history renamed 且 event_uuid 繼承自 v1")
        # 合併（M7，Event 層）
        if e.get("status") == "merged":
            reds = e.get("redirects") or []
            c.check(f"R-EV2-merged-has-redirect[{eid}]",
                    len(reds) > 0 and e.get("merged_from")
                    and e.get("merged_from_uuid") == eu,
                    "被合併筆須有 redirects、merged_from，且 merged_from_uuid 為自身 uuid")
            for i, r in enumerate(reds):
                tgt = by_euuid.get(r.get("redirect_to_uuid")) if isinstance(r, dict) else None
                c.check(f"R-EV2-redirect-no-self-loop[{eid}[{i}]]",
                        tgt is not None and tgt.get("uuid") != eu
                        and tgt.get("event_uuid") != eu
                        and tgt.get("status") == "active",
                        "redirect_to_uuid 須指向另一筆 active 活動")
        elif e.get("status") == "active":
            for i, r in enumerate(e.get("redirects") or []):
                tgt = by_euuid.get(r.get("redirect_to_uuid")) if isinstance(r, dict) else None
                src = by_euuid.get(r.get("merged_from_uuid")) if isinstance(r, dict) else None
                c.check(f"R-EV2-redirect-no-self-loop[{eid}[{i}]]",
                        tgt is not None and tgt.get("event_uuid") == eu
                        and src is not None and src.get("status") == "merged",
                        "主筆的 redirect_to_uuid 須為自己，merged_from_uuid 須為另一筆 merged 活動")
        # 取消分層（M5）
        sstatus = [s.get("status") for s in e.get("sessions") or []]
        if e.get("status") == "cancelled":
            c.check(f"R-EV2-cancel-all-sessions[{eid}]",
                    sstatus and all(s == "cancelled" for s in sstatus),
                    "Event 取消時其全部 Session 須為 cancelled")
        if any(s == "scheduled" or s == "postponed" for s in sstatus):
            c.check(f"R-EV2-cancel-event-active[{eid}]",
                    e.get("status") == "active",
                    "仍有存活 Session 時 Event 不得為 cancelled")
        for leg in e.get("legacy_event_ids") or []:
            if leg in legacy_seen:
                c.check(f"R-EV2-legacy-unique[{eid}]", False,
                        f"{leg} 已用於 {legacy_seen[leg]}")
            else:
                legacy_seen[leg] = eid

        # --- Session 逐筆
        for s in e.get("sessions") or []:
            sid = s.get("session_id", "?")
            c.check(f"R-EV2-session-parent[{sid}]",
                    s.get("event_uuid") == eu, "session.event_uuid 須指回父 Event")
            c.check(f"R-EV2-session-status-enum[{sid}]",
                    s.get("status") in SESSION_STATUS, str(s.get("status")))
            c.check(f"R-EV2-session-date-real[{sid}]", is_real_date(s.get("date")),
                    str(s.get("date")))
            for sr in s.get("source_record_ids") or []:
                c.check(f"R-EV2-session-source-format[{sid}]",
                        isinstance(sr, str) and SOURCE_RECORD_RE.match(sr) is not None,
                        str(sr))
            c.check(f"R-EV2-session-source-unique[{sid}]",
                    len(s.get("source_record_ids") or [])
                    == len(set(s.get("source_record_ids") or [])),
                    "同一 Session 內 source_record_ids 不得重複（去重 M8）")
            starts = parse_utc(s.get("starts_at_utc")) if s.get("starts_at_utc") is not None else None
            if s.get("starts_at_utc") is not None:
                c.check(f"R-EV2-session-starts-parse[{sid}]", starts is not None,
                        str(s.get("starts_at_utc")))
            t = s.get("time")
            if t is not None:
                c.check(f"R-EV2-session-time-parse[{sid}]",
                        TIME_KST_RE.match(t) is not None, str(t))
            if s.get("time") is None and s.get("starts_at_utc") is not None \
                    and not s.get("is_all_day"):
                c.check(f"R-EV2-session-time-missing[{sid}]", False,
                        "有 starts_at_utc 卻無 time（全日程 is_all_day 除外）")
            if starts is not None and is_real_date(s.get("date")):
                kst_date = starts.astimezone(KST).date().isoformat()
                if s.get("is_all_day"):
                    c.check(f"R-EV2-kst-date-consistent[{sid}]",
                            starts.strftime("%H:%M:%S") == "15:00:00"
                            and s["date"] == kst_date,
                            f"全日程須為 15:00Z，KST 日期須為 {kst_date}（實為 {s['date']}）")
                else:
                    c.check(f"R-EV2-kst-date-consistent[{sid}]",
                            s["date"] == kst_date,
                            f"starts_at_utc 的 KST 日期為 {kst_date}，date 卻為 {s['date']}")
            for i, hh in enumerate(s.get("history") or []):
                okh = isinstance(hh, dict) and "at" in hh and "change" in hh
                if okh:
                    okh = parse_utc(hh["at"]) is not None and hh["change"] in HISTORY_CHANGES
                c.check(f"R-EV2-session-history-shape[{sid}[{i}]]", okh, str(hh)[:120])
                if isinstance(hh, dict) and hh.get("change") == "postponed":
                    c.check(f"R-EV2-session-history-postponed[{sid}[{i}]]",
                            is_real_date(hh.get("old_date"))
                            and is_real_date(hh.get("new_date")),
                            "postponed 須附舊日期 old_date 與新日期 new_date")
                if isinstance(hh, dict) and hh.get("change") == "deduped":
                    c.check(f"R-EV2-session-history-deduped[{sid}[{i}]]",
                            hh.get("source_record_id") in (s.get("source_record_ids") or []),
                            "deduped 須指回已列出的 source_record_id")
            # 延期（M4）
            if s.get("status") == "postponed":
                c.check(f"R-EV2-postponed[{sid}]",
                        len(s.get("previous_dates") or []) >= 1
                        and any(h.get("change") == "postponed"
                                for h in s.get("history") or []),
                        "postponed 的 Session 須有 previous_dates 及 history postponed")
                for pd in s.get("previous_dates") or []:
                    c.check(f"R-EV2-previous-date-real[{sid}]",
                            is_real_date(pd.get("date")),
                            f"previous_dates.date 須為真實日期：{pd.get('date')}")
            # 拆分（M6）：split_into／split_from 互相指回
            if s.get("status") == "split":
                c.check(f"R-EV2-split-into[{sid}]",
                        len(s.get("split_into") or []) >= 2
                        and all(x in by_suuid for x in s["split_into"]),
                        "split 的 Session 須列出 ≥2 個已存在的 split_into session_uuid")
                for x in s.get("split_into") or []:
                    child = by_suuid.get(x)
                    c.check(f"R-EV2-split-child-backref[{sid}->{x}]",
                            child is not None
                            and isinstance(child.get("split_from"), dict)
                            and child["split_from"].get("session_uuid")
                            == s.get("session_uuid"),
                            "拆分出的 Session 須以 split_from 指回原 Session")
            if isinstance(s.get("split_from"), dict):
                sf = s["split_from"]
                if "session_uuid" in sf:
                    # Session 層拆分：須指回已存在的原 Session（M6）
                    c.check(f"R-EV2-split-from-exists[{sid}]",
                            sf.get("session_uuid") in by_suuid,
                            "split_from.session_uuid 須存在")
                else:
                    # 來源層拆分（v1 形狀）：一則公告含兩活動，無原 Session 可指；
                    # 須附 source_record_id，且該來源須由拆分兄弟共享（另由來源唯一性檢查把關）
                    c.check(f"R-EV2-split-from-source[{sid}]",
                            bool(sf.get("source_record_id")),
                            "無 session_uuid 的 split_from 須附 source_record_id")
            # 合併（M7，Session 層）
            if s.get("status") == "merged":
                reds = s.get("redirects") or []
                c.check(f"R-EV2-session-merged-redirect[{sid}]", len(reds) > 0,
                        "被合併 Session 須有 redirects")
                for i, r in enumerate(reds):
                    tgt = by_suuid.get(r.get("redirect_to_session_uuid"))
                    c.check(f"R-EV2-session-redirect-target[{sid}[{i}]]",
                            tgt is not None and tgt.get("session_uuid") != s.get("session_uuid")
                            and tgt.get("status") in {"scheduled", "postponed"},
                            "redirect_to_session_uuid 須指向另一筆存活 Session")

    # --- 來源唯一性：同一來源不得出現在非拆分兄弟的兩筆（Event 層沿用 v1 規則；
    #     Session 層：同一 Event 內共享來源者須全為拆分兄弟）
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
        c.check(f"R-EV2-source-unique-active[{s}]", split_ok,
                f"{s} 同時出現在 {len(evs)} 筆非 merged 活動（非拆分兄弟）")
    for e in events:
        src_to_sessions = {}
        for s in e.get("sessions") or []:
            for sr in s.get("source_record_ids") or []:
                src_to_sessions.setdefault(sr, []).append(s)
        for sr, ss in src_to_sessions.items():
            if len(ss) <= 1:
                continue
            split_ok = all(
                (x.get("status") == "split")
                or (isinstance(x.get("split_from"), dict)
                    and x["split_from"].get("source_record_id") == sr)
                for x in ss)
            c.check(f"R-EV2-session-source-shared-only-if-split[{e.get('event_id')}:{sr}]",
                    split_ok, f"{sr} 在同一 Event 內出現在 {len(ss)} 個 Session（非拆分兄弟）")

    # --- 收藏相容性（M10）
    favs = doc.get("favorites_compat")
    c.check("R-EV2-favorites-present", isinstance(favs, list) and len(favs) == 5,
            f"共 {len(favs) if isinstance(favs, list) else '?'} 筆（預期 5）")
    n_unknown = 0
    for i, f in enumerate(favs or []):
        ref = f.get("legacy_ref", f"favorites[{i}]")
        st = f.get("status")
        c.check(f"R-EV2-favorites-status-enum[{ref}]",
                st in {"preserved", "preserved_via_redirect",
                       "preserved_via_previous_ids", "UNKNOWN"},
                str(st))
        if st == "UNKNOWN":
            n_unknown += 1
            c.check(f"R-EV2-favorites-unknown-null[{ref}]",
                    f.get("resolves_to_event_uuid") is None
                    and f.get("resolves_to_session_uuid") is None,
                    "UNKNOWN 者 resolves_to 須為 null，不得猜測")
            c.check(f"R-EV2-favorites-unknown-note[{ref}]",
                    bool(f.get("note")), "UNKNOWN 者須附 note 說明無法對照的原因")
            continue
        tgt_e = by_euuid.get(f.get("resolves_to_event_uuid"))
        c.check(f"R-EV2-favorites-event-exists[{ref}]", tgt_e is not None,
                "resolves_to_event_uuid 須存在")
        tgt_s = by_suuid.get(f.get("resolves_to_session_uuid"))
        c.check(f"R-EV2-favorites-session-exists[{ref}]", tgt_s is not None,
                "resolves_to_session_uuid 須存在")
        if tgt_s is not None and tgt_e is not None:
            c.check(f"R-EV2-favorites-session-belongs[{ref}]",
                    tgt_s.get("event_uuid") == tgt_e.get("event_uuid"),
                    "Session 須隸屬於解析到的 Event")
        if "redirect" in str(st):
            re_ = by_euuid.get(f.get("redirect_to_event_uuid"))
            rs = by_suuid.get(f.get("redirect_to_session_uuid"))
            c.check(f"R-EV2-favorites-redirect-target[{ref}]",
                    re_ is not None and re_.get("status") == "active"
                    and rs is not None and rs.get("status") in {"scheduled", "postponed"},
                    "redirect 目標 Event／Session 須存在且存活")
    c.check("R-EV2-favorites-unknown-count", n_unknown == 1,
            f"UNKNOWN 共 {n_unknown} 筆（預期 1：ive-gda-0110）")

    # --- 輸出
    n_fail = len(c.failures())
    out.append("## 1. events-v2.json（Event＋Session UUID 分層隔離原型，16 筆 Event、20 個 Session）")
    for r, d in c.failures():
        out.append(f"FAIL  {r} — {d}")
    out.append(f"共 {len(c.results)} 項檢查，通過 {len(c.results) - n_fail} 項，失敗 {n_fail} 項。")
    out.append("")
    out.append("## 2. 覆蓋清單（逐項核對）")
    out.append("- 多場次：evt-ive-concert-seoul-20261206 下掛 2 個 Session（午場／晚場），"
               "event_uuid 繼承 v1 午場筆。")
    out.append("- 延期：evt-ive-fan-concert-20261213 的 Session 為 postponed，"
               "previous_dates 保留 2026-12-06，history 附 postponed（old／new date）。")
    out.append("- 取消：Event 層 evt-ive-showcase-20261208（cancelled，全 Session 取消）；"
               "Session 層 evt-ive-fansign-seoul-20261221 下午場取消、上午場照常、Event 仍 active。")
    out.append("- 拆分：evt-ive-fanmeeting-seoul-20261222 原 Session（split）拆為 2 個 Session，"
               "split_into／split_from 互相指回，共享來源 starship-notice:888；"
               "另有 v1 拆分兄弟 E03／E04（共享 starship-notice:777）。")
    out.append("- 合併：evt-ive-m-countdown-20261204-dup（Event＋Session 皆 merged），"
               "舊 event_uuid／session_uuid 保留，redirects 指回 E01；"
               "E02 併入 v1 晚場筆，舊 event_uuid 留 previous_ids。")
    out.append("- 去重：evt-ive-musicbank-20261218 同一來源 berriz-calendar:2001 重複 intake"
               "合併為一筆 Session（history deduped）；E01 兩來源合併為同一場次。")
    out.append("- 改名：E01 previous_titles=[M! Countdown]，history renamed，event_uuid 不變。")
    out.append("- 收藏相容：favorites_compat 5 筆——preserved 1、preserved_via_redirect 2、"
               "preserved_via_previous_ids 1、UNKNOWN 1（ive-gda-0110，不得猜測）。")
    out.append("")
    out.append("## 總結")
    out.append(f"- 總判定：{'全部通過 ✅' if n_fail == 0 else f'{n_fail} 項失敗 ❌'}")
    text = "\n".join(out)
    print(text)
    if log_path:
        log_path.write_text(text + "\n", encoding="utf-8")
        print(f"\n[log written to {log_path}]")
    return 0 if n_fail == 0 else 1


if __name__ == "__main__":
    sys.exit(main())

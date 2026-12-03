#!/usr/bin/env python3
"""CHASING-RES-008-W1 任務 4：生成 prototype/events-v2.json（Event＋Session UUID 分層原型）。

依據：HQ-PM-D15（研究 Event＋Session UUID 分層，僅隔離原型）、D18（允許 RES-008
研究分支原型及測試）。D11 繼續凍結，本檔不是正式身份契約，不得接入正式資料。

v1→v2 遷移規則（本腳本即實作，驗證見 validate-res008-events.py）：
- M1 身份繼承：v1 14 筆的 uuid 逐字繼承為 v2 event_uuid；任一 v1 uuid 不得遺失——
  須出現在某筆 v2 event_uuid，或出現在某筆 previous_ids（field=event_uuid）。
- M2 多場次：v1 按場次分筆的午場／晚場（ab6fa3e6／a648d7b9）合併為同一 Event
  （event_uuid 取午場 ab6fa3e6），晚場 uuid＋event_id 記入 previous_ids／
  previous_event_ids；兩場改為該 Event 下的兩個 Session。
- M3 Session 身份：每個 Session 有獨立永久 session_uuid（UUID v4，本腳本寫死常數，
  重跑冪等）＋人類可讀 session_id（ses-<slug>，映射層）；Session 隸屬以
  session.event_uuid 指回父 Event。
- M4 延期：Session 延期只改 Session 的 date／starts_at_utc，舊日期保留於
  session.previous_dates 及 history（change=postponed，附 old_date／new_date）。
- M5 取消：Event 取消（E06）與 Session 取消（E15 下午場）分層——單一 Session 取消
  不取消整個 Event；全部 Session 取消時 Event 亦須為 cancelled。
- M6 拆分：一個 Session 拆為兩個時，原 Session 保留（status=split，split_into 列出
  新 Session uuid），新 Session 各帶 split_from（原 session_uuid＋共享來源），
  三者共享同一 source_record_id（v1 拆分兄弟規則的 Session 層對應）。
- M7 合併：被合併 Event／Session 不刪除，舊 event_uuid／session_uuid 保留於
  previous_ids，redirects 指回存活 Event／Session；收藏以舊 id 仍可經重定向找回。
- M8 去重：同一來源重複 intake 合併為一筆 Session（E16）：source_record_ids 只列一次，
  重複 intake 記於 history（change=deduped），不另建筆、不猜測新來源。
- M9 改名：Event 改名只改 title，舊名移入 previous_titles，event_uuid 不變
  （E01：previous_titles=["M! Countdown"]，history 附 renamed）。
- M10 收藏相容：favorites_compat 以 legacy_event_id／舊 event_id 對照新 UUID；
  無法對照者標 UNKNOWN、resolves_to 為 null，不得猜測（ive-gda-0110，2026 年筆
  不在本原型檔內）。

全部事件皆為原型示例資料（非正式事件、非已驗證真實行程）；來源編號沿用 v1 示例編號，
source_url 一律為 https://example.invalid 佔位符。輸入 events-v1.json 須先驗 SHA-256
（R07-04 §7.1 實測值），不符即中止，不寫檔。

用法：python3 build_events_v2.py（冪等：全部 UUID 為下方寫死常數）。
"""
import hashlib
import json
from pathlib import Path

HERE = Path(__file__).parent
SRC = HERE / "events-v1.json"
DST = HERE / "events-v2.json"

V1_SHA256 = "0e29b780cf56c0e7b43499b888ae45588e639e6d315bf42ecdef1c4342f7ad89"
SRC_PLACEHOLDER = "https://example.invalid/prototype-event-source"
NOTE_PROTO = "原型示例資料，非正式事件、非已驗證真實行程。"

# --- 新鑄 UUID（UUID v4，寫死以保證重跑冪等；v1 繼承的 uuid 不在此列）---
E14_EVENT = "6d2a704a-ed43-402b-91db-9c2177011cbf"
E15_EVENT = "d400ab24-6625-4cec-9aa9-1e23a1986268"
E16_EVENT = "68a41b62-da75-4cc6-87dc-3cfdc2528aff"
S = {
    "s01": "4e4f5212-f0d3-4956-9058-23031a3ab2a4",
    "s02m": "f346cfeb-663f-4dd4-99c8-6e71da27d845",
    "s02e": "c00e9b78-f48e-47dd-a04d-896d0dc148ae",
    "s03": "cac1be22-1888-4a7e-ad32-4c5d76ba5f5e",
    "s04": "3276c7dd-efc8-4563-bf51-4c9701b92f73",
    "s05": "088a28aa-01a2-426b-a2c4-a932959d9008",
    "s06": "462c4372-4cb0-419e-96c8-1b4fc26abb44",
    "s07": "d956cbfb-6f0f-4df9-b5fd-54fac5aac51d",
    "s08": "9d3312e5-c272-4237-9cea-bbfa49ac8ca5",
    "s09": "c2253770-f5d3-4763-8f95-860896e95bce",
    "s10": "f3a6e1b4-6aa7-4fda-aa5b-f68facd5e953",
    "s11": "8cc3bca6-1284-4fab-abf2-eef49fc5fe0d",
    "s12": "134acc7a-516f-4501-82af-147bb3adcfd9",
    "s13": "671e13b6-607c-43f6-89b2-9c90d9649c21",
    "s14a": "eaa61df2-97a5-48bc-9299-795b60fc62db",
    "s14b": "243d92aa-f47b-41cc-ae44-9238639f75d7",
    "s14c": "4c3e9041-04f2-4a34-90ca-3a526788fbd2",
    "s15a": "0ed82002-98da-465e-964b-641a7dd171c0",
    "s15b": "8099e2c1-6fcb-40c8-9b4b-dd71da15961d",
    "s16": "de58b1bc-7de4-46ee-8b5d-815a2e17f429",
}


def ses(session_id, event_uuid, uuid_key, *, date, starts_at_utc=None, time=None,
        is_all_day=False, status="scheduled", source_record_ids=None,
        history=None, city="首爾", location="待確認", platform=None,
        previous_dates=None, split_from=None, split_into=None, redirects=None,
        notes=None):
    return {
        "session_uuid": S[uuid_key],
        "session_id": session_id,
        "event_uuid": event_uuid,
        "date": date,
        "starts_at_utc": starts_at_utc,
        "time": time,
        "is_all_day": is_all_day,
        "status": status,
        "city": city,
        "location": location,
        "platform": platform,
        "source_record_ids": source_record_ids or [],
        "history": history or [],
        "previous_dates": previous_dates or [],
        "split_from": split_from,
        "split_into": split_into or [],
        "redirects": redirects or [],
        "notes": notes,
    }


def ev(event_uuid, event_id, title, artist_ids, source_record_ids, *, status="active",
       verification_status="partial", date, date_precision="exact", city="首爾",
       location="待確認", type_=None, platform=None, history=None,
       previous_titles=None, previous_event_ids=None, previous_ids=None,
       split_from=None, tour_id=None, parent_event_id=None, merged_from=None,
       merged_from_uuid=None, redirects=None, legacy_event_ids=None,
       sessions=None, notes=None, announced_time_raw="未公布",
       first_seen_at="2026-12-03T10:00:00Z"):
    return {
        "event_uuid": event_uuid,
        "event_id": event_id,
        "title": title,
        "previous_titles": previous_titles or [],
        "previous_event_ids": previous_event_ids or [],
        "artist_ids": artist_ids,
        "source_record_ids": source_record_ids,
        "timezone_iana": "Asia/Seoul",
        "date": date,
        "date_precision": date_precision,
        "city": city,
        "location": location,
        "scope": "韓國",
        "category": "Kpop",
        "type": type_,
        "platform": platform,
        "status": status,
        "tags": ["原型資料", "待核實"],
        "ticket_url": None,
        "source_url": SRC_PLACEHOLDER,
        "first_seen_at": first_seen_at,
        "verification_status": verification_status,
        "history": history or [],
        "split_from": split_from,
        "tour_id": tour_id,
        "parent_event_id": parent_event_id,
        "merged_from": merged_from,
        "merged_from_uuid": merged_from_uuid,
        "redirects": redirects or [],
        "previous_ids": previous_ids or [],
        "legacy_event_ids": legacy_event_ids or [],
        "sessions": sessions or [],
        "prototype_note": NOTE_PROTO,
        "notes": notes,
    }


def prev_id(id_, field, change_date, reason, source="RES-008 migration"):
    return {"id": id_, "field": field, "change_date": change_date,
            "reason": reason, "source": source}


def main():
    raw = SRC.read_bytes()
    digest = hashlib.sha256(raw).hexdigest()
    assert digest == V1_SHA256, f"events-v1.json SHA 不符：{digest}（預期 {V1_SHA256}），中止"
    v1 = json.loads(raw.decode("utf-8"))
    by_id = {e["event_id"]: e for e in v1["events"]}
    assert len(v1["events"]) == 14, f"v1 應為 14 筆，實為 {len(v1['events'])}"

    v3 = json.loads((HERE / "artists-v3.json").read_text(encoding="utf-8"))
    uuid_of = {a["artist_id"]: a["uuid"] for a in v3["artists"]}
    IVE, ANYUJIN = uuid_of["ive"], uuid_of["anyujin"]

    def v1uuid(event_id):
        return by_id[event_id]["uuid"]

    events = []

    # E01：M Countdown（v1 #1；M9 改名：previous_titles，uuid 不變；M7 合併主筆）
    e01 = v1uuid("evt-ive-m-countdown-20261204")
    events.append(ev(
        e01, "evt-ive-m-countdown-20261204", "M Countdown", [IVE],
        ["berriz-calendar:987", "berriz-notice:12345"],
        date="2026-12-04", date_precision="exact", type_="打歌舞台",
        previous_titles=["M! Countdown"],
        history=[
            {"at": "2026-12-03T09:00:00Z", "change": "created",
             "source_record_id": "berriz-calendar:987"},
            {"at": "2026-12-03T10:00:00Z", "change": "linked",
             "source_record_id": "berriz-notice:12345", "note": "同一活動，公告補充了售票資訊"},
            {"at": "2026-12-03T10:30:00Z", "change": "renamed",
             "source_record_id": "berriz-notice:12345",
             "note": "標題由 M! Countdown 改為 M Countdown；event_uuid 不變"},
        ],
        merged_from="evt-ive-m-countdown-20261204-dup",
        merged_from_uuid=v1uuid("evt-ive-m-countdown-20261204-dup"),
        redirects=[{"merged_from": "evt-ive-m-countdown-20261204-dup",
                    "merged_from_uuid": v1uuid("evt-ive-m-countdown-20261204-dup"),
                    "redirect_to": "evt-ive-m-countdown-20261204",
                    "redirect_to_uuid": e01, "merged_at": "2026-12-03"}],
        sessions=[ses("ses-ive-m-countdown-20261204", e01, "s01",
                      date="2026-12-04", starts_at_utc="2026-12-04T09:00:00Z",
                      time="18:00 KST",
                      source_record_ids=["berriz-calendar:987", "berriz-notice:12345"],
                      history=[
                          {"at": "2026-12-03T09:00:00Z", "change": "created",
                           "source_record_id": "berriz-calendar:987"},
                          {"at": "2026-12-03T10:00:00Z", "change": "linked",
                           "source_record_id": "berriz-notice:12345",
                           "note": "同一場次，兩來源合併為一（去重，M8）"},
                      ],
                      notes="M8 去重案例：兩來源指向同一場次，合併為一筆 Session。")],
        notes="R06-05 §2 合併案例＋M9 改名案例：event_uuid 繼承 v1，改名不改身份；"
              "被合併筆見 E09。"))

    # E02：首爾演唱會 12/06（M2 多場次：v1 午場＋晚場合併為同一 Event，2 個 Session）
    e02 = v1uuid("evt-ive-concert-seoul-20261206-matinee")
    evening_uuid = v1uuid("evt-ive-concert-seoul-20261206-evening")
    events.append(ev(
        e02, "evt-ive-concert-seoul-20261206", "IVE 演唱會首爾場", [IVE],
        ["starship-notice:701-matinee", "starship-notice:701-evening"],
        date="2026-12-06", date_precision="exact", type_="演唱會",
        tour_id="tour-prototype-ive-seoul-202612",
        previous_event_ids=["evt-ive-concert-seoul-20261206-evening"],
        previous_ids=[
            prev_id(evening_uuid, "event_uuid", "2026-12-04",
                    "v1 按場次分筆；v2 合併為同一 Event 的第二 Session，舊 event_uuid 保留備查"),
            prev_id("evt-ive-concert-seoul-20261206-evening", "event_id", "2026-12-04",
                    "v1 晚場 event_id；v2 以 session_id ses-...-evening 取代場次區分"),
        ],
        history=[
            {"at": "2026-12-03T09:00:00Z", "change": "created",
             "source_record_id": "starship-notice:701-matinee"},
            {"at": "2026-12-03T09:00:00Z", "change": "created",
             "source_record_id": "starship-notice:701-evening"},
            {"at": "2026-12-04T00:00:00Z", "change": "merged",
             "source_record_id": "starship-notice:701-evening",
             "note": "v1 晚場筆併入本 Event，改為第二 Session；舊 event_uuid 見 previous_ids"},
        ],
        sessions=[
            ses("ses-ive-concert-seoul-20261206-matinee", e02, "s02m",
                date="2026-12-06", starts_at_utc="2026-12-06T05:00:00Z",
                time="14:00 KST", source_record_ids=["starship-notice:701-matinee"],
                history=[{"at": "2026-12-03T09:00:00Z", "change": "created",
                          "source_record_id": "starship-notice:701-matinee"}]),
            ses("ses-ive-concert-seoul-20261206-evening", e02, "s02e",
                date="2026-12-06", starts_at_utc="2026-12-06T10:00:00Z",
                time="19:00 KST", source_record_ids=["starship-notice:701-evening"],
                history=[{"at": "2026-12-03T09:00:00Z", "change": "created",
                          "source_record_id": "starship-notice:701-evening"},
                         {"at": "2026-12-04T00:00:00Z", "change": "merged",
                          "source_record_id": "starship-notice:701-evening",
                          "note": "v1 晚場 Event 併入本 Event，改為第二 Session"}],
                notes="M2：v1 獨立 Event 併入後的新 Session，舊 event_uuid 見 Event previous_ids。"),
        ],
        notes="M2 多場次案例：同一 Event 下掛午場／晚場兩個 Session，tour_id 相同；"
              "去重鍵須含 session_uuid，不得把兩場合併為一筆。"))

    # E03／E04：拆分兄弟（v1 #4／#5；共享來源 starship-notice:777，各為獨立 Event）
    e03 = v1uuid("evt-ive-concert-seoul-20261219")
    split_src = {"source_record_id": "starship-notice:777",
                 "note": "一則公告含兩活動，按日期拆分；兩筆共享同一 source_record_id。"}
    events.append(ev(
        e03, "evt-ive-concert-seoul-20261219", "IVE 演唱會首爾場", [IVE],
        ["starship-notice:777"], date="2026-12-19", date_precision="exact",
        type_="演唱會", tour_id="tour-prototype-ive-seoul-202612",
        split_from=split_src,
        history=[{"at": "2026-12-03T09:00:00Z", "change": "created",
                  "source_record_id": "starship-notice:777",
                  "note": "split from starship-notice:777"}],
        sessions=[ses("ses-ive-concert-seoul-20261219", e03, "s03",
                      date="2026-12-19", starts_at_utc="2026-12-19T10:00:00Z",
                      time="19:00 KST", source_record_ids=["starship-notice:777"],
                      split_from=split_src,
                      history=[{"at": "2026-12-03T09:00:00Z", "change": "created",
                                "source_record_id": "starship-notice:777",
                                "note": "split from starship-notice:777"}],
                      notes="R06-05 §2 拆分案例之一（Event 層拆分；Session 層拆分見 E14）。")],
        notes="R06-05 §2 拆分案例之一。"))
    e04 = v1uuid("evt-ive-fansign-seoul-20261220")
    events.append(ev(
        e04, "evt-ive-fansign-seoul-20261220", "IVE 簽售會", [IVE],
        ["starship-notice:777"], date="2026-12-20", date_precision="date_only",
        type_="簽售會", split_from=split_src,
        history=[{"at": "2026-12-03T09:00:00Z", "change": "created",
                  "source_record_id": "starship-notice:777",
                  "note": "split from starship-notice:777"}],
        sessions=[ses("ses-ive-fansign-seoul-20261220", e04, "s04",
                      date="2026-12-20", starts_at_utc=None, time=None,
                      source_record_ids=["starship-notice:777"],
                      split_from=split_src,
                      history=[{"at": "2026-12-03T09:00:00Z", "change": "created",
                                "source_record_id": "starship-notice:777",
                                "note": "split from starship-notice:777"}],
                      notes="時間未公布，date_precision=date_only，starts_at_utc 為 null，"
                            "不得假裝有時間。")],
        notes="R06-05 §2 拆分案例之二。"))

    # E05：Fan Concert（v1 #6；M4 Session 延期保留歷史）
    e05 = v1uuid("evt-ive-fan-concert-20261213")
    events.append(ev(
        e05, "evt-ive-fan-concert-20261213", "IVE Fan Concert", [IVE],
        ["berriz-notice:12399"], date="2026-12-13", date_precision="exact",
        type_="演唱會",
        history=[
            {"at": "2026-12-01T09:00:00Z", "change": "created",
             "source_record_id": "berriz-notice:12399", "note": "原定 2026-12-06"},
            {"at": "2026-12-03T09:00:00Z", "change": "postponed",
             "source_record_id": "berriz-notice:12399",
             "old_date": "2026-12-06", "new_date": "2026-12-13"},
        ],
        sessions=[ses("ses-ive-fan-concert-20261213", e05, "s05",
                      date="2026-12-13", starts_at_utc="2026-12-13T10:00:00Z",
                      time="19:00 KST", status="postponed",
                      source_record_ids=["berriz-notice:12399"],
                      previous_dates=[{"date": "2026-12-06",
                                       "starts_at_utc": "2026-12-06T10:00:00Z",
                                       "time": "19:00 KST",
                                       "reason": "官方公告延期"}],
                      history=[
                          {"at": "2026-12-01T09:00:00Z", "change": "created",
                           "source_record_id": "berriz-notice:12399",
                           "note": "原定 2026-12-06"},
                          {"at": "2026-12-03T09:00:00Z", "change": "postponed",
                           "source_record_id": "berriz-notice:12399",
                           "old_date": "2026-12-06", "new_date": "2026-12-13"},
                      ],
                      notes="M4 延期案例：Session 延期保留歷史，event_uuid／session_uuid 不變，"
                            "舊日期留於 previous_dates。")],
        notes="R06-05 §2 延期案例：event_id 不變，舊日期保留在 history，不刪除；"
              "v2 延期下沉至 Session 層。"))

    # E06：Showcase（v1 #7；M5 Event 取消，Session 亦取消）
    e06 = v1uuid("evt-ive-showcase-20261208")
    events.append(ev(
        e06, "evt-ive-showcase-20261208", "IVE Showcase", [IVE],
        ["berriz-notice:12410"], date="2026-12-08", date_precision="date_only",
        type_="見面會", status="cancelled",
        history=[
            {"at": "2026-12-02T09:00:00Z", "change": "created",
             "source_record_id": "berriz-notice:12410"},
            {"at": "2026-12-03T09:00:00Z", "change": "cancelled",
             "source_record_id": "berriz-notice:12410", "note": "官方公告取消"},
        ],
        sessions=[ses("ses-ive-showcase-20261208", e06, "s06",
                      date="2026-12-08", starts_at_utc=None, time=None,
                      status="cancelled", source_record_ids=["berriz-notice:12410"],
                      history=[
                          {"at": "2026-12-02T09:00:00Z", "change": "created",
                           "source_record_id": "berriz-notice:12410"},
                          {"at": "2026-12-03T09:00:00Z", "change": "cancelled",
                           "source_record_id": "berriz-notice:12410",
                           "note": "官方公告取消"},
                      ],
                      notes="M5：Event 取消時其唯一 Session 亦為 cancelled，不刪除，"
                            "前端顯示「已取消」。")],
        notes="R06-05 §2 取消案例：status=cancelled，不刪除。"))

    # E07／E08：平台不同簽售（v1 #8／#9；同日不同平台，分筆不合併）
    for eid, ukey, sid, platform in [
            ("evt-ive-fansign-ktown4u-20261209", "s07",
             "ses-ive-fansign-ktown4u-20261209", "Ktown4u"),
            ("evt-ive-fansign-yes24-20261209", "s08",
             "ses-ive-fansign-yes24-20261209", "YES24")]:
        eu = v1uuid(eid)
        src = {"Ktown4u": "berriz-notice:12420-ktown4u",
               "YES24": "berriz-notice:12420-yes24"}[platform]
        events.append(ev(
            eu, eid, "IVE 簽售會", [IVE], [src],
            date="2026-12-09", date_precision="date_only", type_="簽售會",
            platform=platform,
            history=[{"at": "2026-12-03T09:00:00Z", "change": "created",
                      "source_record_id": src}],
            sessions=[ses(sid, eu, ukey, date="2026-12-09",
                          starts_at_utc=None, time=None, platform=platform,
                          source_record_ids=[src],
                          history=[{"at": "2026-12-03T09:00:00Z", "change": "created",
                                    "source_record_id": src}])],
            notes="R06-05 §2 平台不同簽售案例：平台不同即不同活動，不得合併。"))

    # E09：被合併筆（v1 #10；M7 合併：Event＋Session 皆保留，redirects 指回 E01）
    e09 = v1uuid("evt-ive-m-countdown-20261204-dup")
    events.append(ev(
        e09, "evt-ive-m-countdown-20261204-dup", "M Countdown", [IVE], [],
        date="2026-12-04", date_precision="date_only", type_="打歌舞台",
        status="merged", verification_status="unverified",
        merged_from="evt-ive-m-countdown-20261204-dup", merged_from_uuid=e09,
        redirects=[{"merged_from": "evt-ive-m-countdown-20261204-dup",
                    "merged_from_uuid": e09,
                    "redirect_to": "evt-ive-m-countdown-20261204",
                    "redirect_to_uuid": e01, "merged_at": "2026-12-03"}],
        previous_ids=[prev_id("auto-berriz-cal-555", "legacy_event_id", "2026-12-03",
                              "舊自動 id；來源已移交主筆，見 E01")],
        legacy_event_ids=["auto-berriz-cal-555"],
        history=[
            {"at": "2026-12-03T08:00:00Z", "change": "created",
             "source_record_id": "berriz-calendar:555"},
            {"at": "2026-12-03T11:00:00Z", "change": "merged",
             "source_record_id": "berriz-calendar:555",
             "note": "與 evt-ive-m-countdown-20261204 為同一活動，來源已移交主筆"},
        ],
        sessions=[ses("ses-ive-m-countdown-20261204-dup", e09, "s09",
                      date="2026-12-04", starts_at_utc=None, time=None,
                      status="merged", source_record_ids=[],
                      redirects=[{"merged_from_session_uuid": S["s09"],
                                  "redirect_to_session_uuid": S["s01"],
                                  "redirect_to_event_uuid": e01,
                                  "merged_at": "2026-12-03"}],
                      history=[
                          {"at": "2026-12-03T08:00:00Z", "change": "created",
                           "source_record_id": "berriz-calendar:555"},
                          {"at": "2026-12-03T11:00:00Z", "change": "merged",
                           "source_record_id": "berriz-calendar:555",
                           "note": "與 E01 的 Session 為同一場次，合併後以重定向指回"},
                      ],
                      notes="M7：被合併 Session 不刪除，session_uuid 保留，"
                            "redirects 指回 E01 的 Session。")],
        notes="R06-05 §1.4 活動合併案例：被合併筆 status=merged、uuid 保留、"
              "source_record_ids 已移交主筆（本筆為空），舊自動 id 留 legacy_event_ids。"))

    # E10：金唱片大獎（v1 #11；跨年撞 id：拒絕沿用 ive-gda-0110）
    e10 = v1uuid("evt-ive-gda-20270110")
    events.append(ev(
        e10, "evt-ive-gda-20270110", "金唱片大獎", [IVE],
        ["berriz-notice:12500"], date="2027-01-10", date_precision="date_only",
        type_="頒獎禮",
        history=[{"at": "2026-12-03T09:00:00Z", "change": "created",
                  "source_record_id": "berriz-notice:12500"}],
        sessions=[ses("ses-ive-gda-20270110", e10, "s10",
                      date="2027-01-10", starts_at_utc=None, time=None,
                      source_record_ids=["berriz-notice:12500"],
                      history=[{"at": "2026-12-03T09:00:00Z", "change": "created",
                                "source_record_id": "berriz-notice:12500"}])],
        notes="R06-05 §2 跨年撞 id 案例：人工 id ive-gda-0110 已對應 2026 年同活動"
              "（不在本原型檔內），本筆拒絕沿用，event_id 含年份；legacy_event_ids "
              "不寫入 ive-gda-0110，以免與 2026 年筆衝突。"))

    # E11：AAA（v1 #12）／E12：安俞真主持（v1 #13；個人活動另立一筆）
    e11 = v1uuid("evt-ive-aaa-20261206")
    events.append(ev(
        e11, "evt-ive-aaa-20261206", "AAA 頒獎禮", [IVE],
        ["berriz-notice:12510"], date="2026-12-06", date_precision="date_only",
        type_="頒獎禮",
        history=[{"at": "2026-12-03T09:00:00Z", "change": "created",
                  "source_record_id": "berriz-notice:12510"}],
        sessions=[ses("ses-ive-aaa-20261206", e11, "s11",
                      date="2026-12-06", starts_at_utc=None, time=None,
                      source_record_ids=["berriz-notice:12510"],
                      history=[{"at": "2026-12-03T09:00:00Z", "change": "created",
                                "source_record_id": "berriz-notice:12510"}])],
        notes="R06-05 §2 團體＋成員同場案例：團體活動關聯 [ive]，成員個人主持另立一筆（E12）。"))
    e12 = v1uuid("evt-anyujin-mc-20261206")
    events.append(ev(
        e12, "evt-anyujin-mc-20261206", "安俞真主持", [ANYUJIN],
        ["berriz-notice:12511"], date="2026-12-06", date_precision="date_only",
        type_="主持",
        history=[{"at": "2026-12-03T09:00:00Z", "change": "created",
                  "source_record_id": "berriz-notice:12511"}],
        sessions=[ses("ses-anyujin-mc-20261206", e12, "s12",
                      date="2026-12-06", starts_at_utc=None, time=None,
                      source_record_ids=["berriz-notice:12511"],
                      history=[{"at": "2026-12-03T09:00:00Z", "change": "created",
                                "source_record_id": "berriz-notice:12511"}])],
        notes="R06-05 §2 團體＋成員同場案例：個人活動關聯 [anyujin uuid]，與團體筆分開。"
              "多藝人同台（IVE＋aespa）案例未收入：aespa 尚未註冊、無已驗證 uuid，"
              "不得編造 uuid 填入，見 R07-01 §6。"))

    # E13：簽售會 12/14（v1 #14；Berriz 全日程 15:00Z→KST 12/14，pending_review）
    e13 = v1uuid("evt-ive-fansign-20261214")
    events.append(ev(
        e13, "evt-ive-fansign-20261214", "IVE 簽售會", [IVE],
        ["berriz-calendar:1001", "berriz-notice:12520"],
        date="2026-12-14", date_precision="date_only", type_="簽售會",
        verification_status="pending_review",
        history=[
            {"at": "2026-12-03T09:00:00Z", "change": "created",
             "source_record_id": "berriz-calendar:1001",
             "note": "全日程條目：startDate 15:00Z，KST 日期 = UTC 日期 + 1 天"},
            {"at": "2026-12-03T10:00:00Z", "change": "linked",
             "source_record_id": "berriz-notice:12520",
             "note": "來源衝突：日曆場館為首爾，公告場館為待確認；不自動合併，進 pending_review"},
        ],
        sessions=[ses("ses-ive-fansign-20261214", e13, "s13",
                      date="2026-12-14", starts_at_utc="2026-12-13T15:00:00Z",
                      time=None, is_all_day=True,
                      source_record_ids=["berriz-calendar:1001", "berriz-notice:12520"],
                      history=[
                          {"at": "2026-12-03T09:00:00Z", "change": "created",
                           "source_record_id": "berriz-calendar:1001",
                           "note": "全日程條目：startDate 15:00Z，KST 日期 = UTC 日期 + 1 天"},
                          {"at": "2026-12-03T10:00:00Z", "change": "linked",
                           "source_record_id": "berriz-notice:12520",
                           "note": "來源衝突：場館矛盾未解決，verification_status=pending_review"},
                      ],
                      notes="Berriz 全日程換算：is_all_day=true 時 starts_at_utc 固定 15:00Z，"
                            "真實 KST 日期 = UTC 日期 + 1 天（12/13→12/14）。")],
        notes="R06-05 §2 待核實案例＋Berriz 全日程換算。"))

    # E14（v2 新增）：Session 拆分——原 Session 拆為兩個（M6）
    split14_src = "starship-notice:888"
    events.append(ev(
        E14_EVENT, "evt-ive-fanmeeting-seoul-20261222", "IVE Fan Meeting 首爾場",
        [IVE], [split14_src], date="2026-12-22", date_precision="exact",
        type_="見面會",
        history=[
            {"at": "2026-12-03T09:00:00Z", "change": "created",
             "source_record_id": split14_src},
            {"at": "2026-12-04T09:00:00Z", "change": "split",
             "source_record_id": split14_src,
             "note": "原 14:00 單場拆為 11:00／16:00 兩場；原 Session 保留備查"},
        ],
        sessions=[
            ses("ses-ive-fanmeeting-seoul-20261222-original", E14_EVENT, "s14a",
                date="2026-12-22", starts_at_utc="2026-12-22T05:00:00Z",
                time="14:00 KST", status="split",
                source_record_ids=[split14_src],
                split_into=[S["s14b"], S["s14c"]],
                history=[
                    {"at": "2026-12-03T09:00:00Z", "change": "created",
                     "source_record_id": split14_src},
                    {"at": "2026-12-04T09:00:00Z", "change": "split",
                     "source_record_id": split14_src,
                     "note": "拆為 11:00／16:00 兩場；本 Session 保留，不刪除"},
                ],
                notes="M6：被拆分的原 Session，status=split，split_into 列出新 Session uuid。"),
            ses("ses-ive-fanmeeting-seoul-20261222-part1", E14_EVENT, "s14b",
                date="2026-12-22", starts_at_utc="2026-12-22T02:00:00Z",
                time="11:00 KST", source_record_ids=[split14_src],
                split_from={"session_uuid": S["s14a"], "source_record_id": split14_src,
                            "note": "原 14:00 單場拆分之一"},
                history=[{"at": "2026-12-04T09:00:00Z", "change": "created",
                          "source_record_id": split14_src,
                          "note": "split from ses-...-original"}]),
            ses("ses-ive-fanmeeting-seoul-20261222-part2", E14_EVENT, "s14c",
                date="2026-12-22", starts_at_utc="2026-12-22T07:00:00Z",
                time="16:00 KST", source_record_ids=[split14_src],
                split_from={"session_uuid": S["s14a"], "source_record_id": split14_src,
                            "note": "原 14:00 單場拆分之二"},
                history=[{"at": "2026-12-04T09:00:00Z", "change": "created",
                          "source_record_id": split14_src,
                          "note": "split from ses-...-original"}]),
        ],
        notes="M6 Session 拆分案例（v2 新增）：一個 Session 拆為兩個，原 Session 保留；"
              "三者共享同一 source_record_id，僅拆分兄弟可共享（驗證規則 R-EV2-split-shared-source）。"))

    # E15（v2 新增）：多場次＋單場取消（M5 Session 層取消，Event 仍 active）
    events.append(ev(
        E15_EVENT, "evt-ive-fansign-seoul-20261221", "IVE 簽售會", [IVE],
        ["berriz-notice:12610-am", "berriz-notice:12610-pm"],
        date="2026-12-21", date_precision="date_only", type_="簽售會",
        history=[{"at": "2026-12-03T09:00:00Z", "change": "created",
                  "source_record_id": "berriz-notice:12610-am"}],
        sessions=[
            ses("ses-ive-fansign-seoul-20261221-am", E15_EVENT, "s15a",
                date="2026-12-21", starts_at_utc="2026-12-21T04:00:00Z",
                time="13:00 KST", source_record_ids=["berriz-notice:12610-am"],
                history=[{"at": "2026-12-03T09:00:00Z", "change": "created",
                          "source_record_id": "berriz-notice:12610-am"}]),
            ses("ses-ive-fansign-seoul-20261221-pm", E15_EVENT, "s15b",
                date="2026-12-21", starts_at_utc="2026-12-21T07:00:00Z",
                time="16:00 KST", status="cancelled",
                source_record_ids=["berriz-notice:12610-pm"],
                history=[
                    {"at": "2026-12-03T09:00:00Z", "change": "created",
                     "source_record_id": "berriz-notice:12610-pm"},
                    {"at": "2026-12-04T09:00:00Z", "change": "cancelled",
                     "source_record_id": "berriz-notice:12610-pm",
                     "note": "下午場取消，上午場照常；Event 仍為 active"},
                ],
                notes="M5：單一 Session 取消不取消整個 Event；收藏該 Session 者須見「已取消」"
                      "而非收藏消失。"),
        ],
        notes="M5 Session 層取消案例（v2 新增）：上午場照常、下午場取消，Event 仍 active。"))

    # E16（v2 新增）：去重——同一來源重複 intake 合併為一筆 Session（M8）
    events.append(ev(
        E16_EVENT, "evt-ive-musicbank-20261218", "Music Bank", [IVE],
        ["berriz-calendar:2001", "berriz-notice:12600"],
        date="2026-12-18", date_precision="exact", type_="打歌舞台",
        history=[
            {"at": "2026-12-03T09:00:00Z", "change": "created",
             "source_record_id": "berriz-calendar:2001"},
            {"at": "2026-12-03T10:00:00Z", "change": "linked",
             "source_record_id": "berriz-notice:12600"},
        ],
        sessions=[ses("ses-ive-musicbank-20261218", E16_EVENT, "s16",
                      date="2026-12-18", starts_at_utc="2026-12-18T08:00:00Z",
                      time="17:00 KST",
                      source_record_ids=["berriz-calendar:2001", "berriz-notice:12600"],
                      history=[
                          {"at": "2026-12-03T09:00:00Z", "change": "created",
                           "source_record_id": "berriz-calendar:2001"},
                          {"at": "2026-12-03T09:30:00Z", "change": "deduped",
                           "source_record_id": "berriz-calendar:2001",
                           "note": "同一來源第二次 intake 與首次重複，已合併為同一 Session，"
                                   "不另建筆；source_record_ids 只列一次"},
                          {"at": "2026-12-03T10:00:00Z", "change": "linked",
                           "source_record_id": "berriz-notice:12600",
                           "note": "同一場次，公告補充資訊"},
                      ],
                      notes="M8 去重案例（v2 新增）：同一來源重複紀錄合併為一；"
                            "deduped 須指回已列出的 source_record_id。")],
        notes="M8 去重案例（v2 新增）。"))

    doc = {
        "schema_version": "res-008-r08-events-v2",
        "task_id": "CHASING-RES-008-W1",
        "based_on": "prototype/events-v1.json（RES-007，14 筆）＋ HQ-PM-D15／D18",
        "research_date": "2026-12-04",
        "status": "RESEARCHED / PENDING REVIEW",
        "branch": "research/data-sources",
        "baseline_commit": "e8edd4203a7565a552e758d0e1191840b1db66d9",
        "engineering_baseline_commit": "25ae56c070fbee97f96b68bcc97028e97b0fe6db",
        "research_benchmark_commit": "868162299feda772205f27cf99b6023d06241bda",
        "source_file": "prototype/events-v1.json",
        "source_file_sha256": V1_SHA256,
        "scope": ("Event＋Session UUID 分層隔離原型：16 筆 Event、20 個 Session，全部標註為"
                  "原型資料、非正式事件。僅供研究與驗證腳本測試；未修改正式 data/events.json、"
                  "正式採集器、Actions、前端、正式資料庫。"),
        "association_rule": ("Event 身份為 event_uuid（UUID v4，永久關聯鍵）＋ event_id"
                             "（evt-<slug>，人類可讀映射層）；Session 身份為 session_uuid"
                             "（UUID v4，永久關聯鍵）＋ session_id（ses-<slug>，映射層），"
                             "以 session.event_uuid 指回父 Event；artist_ids 一律填藝人 uuid"
                             "（v3 永久關聯鍵）；source_record_ids 為 <source_id>:<來源原生 id>；"
                             "legacy_event_ids 只作舊 id 對照，不得作關聯值；未知資料用 null／"
                             "UNKNOWN，不得猜測。"),
        "prototype_warning": ("本檔全部 16 筆皆為原型示例資料，非正式事件、非已驗證真實行程；"
                              "來源編號沿用 v1 示例編號，source_url 一律為 example.invalid 佔位符；"
                              "不得直接寫入正式 data/events.json。"),
        "migration": {
            "v1_events": 14,
            "v2_events": 16,
            "v2_sessions": 20,
            "rules": ["M1 身份繼承：v1 uuid 逐字繼承為 event_uuid，14 個 v1 uuid 全數可追溯",
                      "M2 多場次：v1 午場／晚場合併為同一 Event，下掛 2 個 Session",
                      "M3 Session 獨立永久 session_uuid＋session_id",
                      "M4 Session 延期保留歷史（previous_dates＋history postponed）",
                      "M5 取消分層：Event 取消 vs Session 取消",
                      "M6 Session 拆分：原 Session 保留（status=split），新 Session 帶 split_from",
                      "M7 合併：舊 event_uuid／session_uuid 留 previous_ids，redirects 指回存活筆",
                      "M8 去重：同一來源重複 intake 合併為一（history deduped）",
                      "M9 改名：title 可改，event_uuid 不變，舊名入 previous_titles",
                      "M10 收藏相容：legacy_event_id／舊 event_id 對照新 UUID，無法對照標 UNKNOWN"],
            "v1_to_v2_event_count_note": ("v1 14 筆 → v2 16 筆：午場／晚場合併（14→13）＋"
                                          "v2 新增 E14／E15／E16（13→16）。"),
        },
        "favorites_compat": [
            {"legacy_ref": "auto-berriz-cal-555", "ref_kind": "legacy_event_id",
             "resolves_to_event_uuid": e09, "resolves_to_session_uuid": S["s09"],
             "redirect_to_event_uuid": e01, "redirect_to_session_uuid": S["s01"],
             "status": "preserved_via_redirect",
             "note": "舊自動 id 對照到被合併筆，再經 redirects 找回存活 Event／Session；收藏不遺失。"},
            {"legacy_ref": "evt-ive-concert-seoul-20261206-evening", "ref_kind": "event_id",
             "resolves_to_event_uuid": e02, "resolves_to_session_uuid": S["s02e"],
             "redirect_to_event_uuid": None, "redirect_to_session_uuid": None,
             "status": "preserved_via_previous_ids",
             "note": "v1 晚場 event_uuid 已併入 E02 previous_ids；收藏改指同一 Event 的晚場 Session。"},
            {"legacy_ref": "evt-ive-fansign-20261214", "ref_kind": "event_id",
             "resolves_to_event_uuid": e13, "resolves_to_session_uuid": S["s13"],
             "redirect_to_event_uuid": None, "redirect_to_session_uuid": None,
             "status": "preserved",
             "note": "event_id 與 event_uuid 一對一繼承，收藏直接對照。"},
            {"legacy_ref": "evt-ive-m-countdown-20261204-dup", "ref_kind": "event_id",
             "resolves_to_event_uuid": e09, "resolves_to_session_uuid": S["s09"],
             "redirect_to_event_uuid": e01, "redirect_to_session_uuid": S["s01"],
             "status": "preserved_via_redirect",
             "note": "收藏被合併筆者經重定向找回存活筆；被合併筆本身保留，不物理刪除。"},
            {"legacy_ref": "ive-gda-0110", "ref_kind": "legacy_event_id",
             "resolves_to_event_uuid": None, "resolves_to_session_uuid": None,
             "redirect_to_event_uuid": None, "redirect_to_session_uuid": None,
             "status": "UNKNOWN",
             "note": "2026 年同活動筆不在本原型檔內，無法對照；不得猜測，須待正式資料對照後再定。"},
        ],
        "events": events,
    }
    DST.write_text(json.dumps(doc, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"wrote {DST}: {len(events)} events, "
          f"{sum(len(e['sessions']) for e in events)} sessions")
    for e in events:
        print(f"{e['event_id']:42s} {e['status']:9s} {e['date']} "
              f"sessions={len(e['sessions'])}")


if __name__ == "__main__":
    main()

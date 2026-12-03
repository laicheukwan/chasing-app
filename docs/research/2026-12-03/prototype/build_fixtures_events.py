#!/usr/bin/env python3
"""CHASING-RES-007-A：生成 prototype/fixtures/fixtures-events-res007.json。

補充測試夾具（活動去重／合併／時間解析／來源衝突），與既有 14 個身份夾具分開存放，
不修改 prototype/fixtures/fixtures.json。全部為虛構／原型案例，來源一律用
https://example.invalid/prototype-event-source 佔位符。
每個 case 為一個獨立 dataset（events 陣列）；藝人 uuid 參照以 artists-v3.json 為準，
由 validate-res007.py 載入比對，不在本檔重寫藝人表。
用法：python3 build_fixtures_events.py
"""
import json
import uuid
from pathlib import Path

HERE = Path(__file__).parent
ROOT = HERE  # artists-v3.json 位於 prototype/ 內
DST = HERE / "fixtures" / "fixtures-events-res007.json"

v3 = json.loads((ROOT / "artists-v3.json").read_text(encoding="utf-8"))
IVE = {a["artist_id"]: a["uuid"] for a in v3["artists"]}["ive"]
SRC = "https://example.invalid/prototype-event-source"


def ev(event_id, title, source_record_ids, *, status="active",
       verification_status="partial", date="2026-12-04",
       date_precision="exact", starts_at_utc="2026-12-04T09:00:00Z",
       time="18:00 KST", is_all_day=False, type_="打歌舞台",
       platform=None, history=None, split_from=None,
       merged_from=None, merged_from_uuid=None, redirects=None,
       legacy_event_ids=None, source_conflict=False, session=None,
       notes=None, event_uuid=None):
    d = {
        "uuid": event_uuid or str(uuid.uuid4()),
        "event_id": event_id,
        "title": title,
        "previous_titles": [],
        "artist_ids": [IVE],
        "source_record_ids": source_record_ids,
        "announced_time_raw": time or "未公布",
        "timezone_iana": "Asia/Seoul",
        "starts_at_utc": starts_at_utc,
        "date": date,
        "date_precision": date_precision,
        "time": time,
        "is_all_day": is_all_day,
        "venue_id": None,
        "city": "首爾",
        "location": "待確認",
        "scope": "韓國",
        "category": "Kpop",
        "type": type_,
        "platform": platform,
        "status": status,
        "tags": ["原型資料", "待核實"],
        "ticket_url": None,
        "source_url": SRC,
        "first_seen_at": "2026-12-03T10:00:00Z",
        "verification_status": verification_status,
        "history": history or [{"at": "2026-12-03T09:00:00Z", "change": "created",
                                "source_record_id": source_record_ids[0] if source_record_ids else None}],
        "split_from": split_from,
        "tour_id": None,
        "parent_event_id": None,
        "merged_from": merged_from,
        "merged_from_uuid": merged_from_uuid,
        "redirects": redirects or [],
        "legacy_event_ids": legacy_event_ids or [],
        "prototype_note": "原型示例資料，非正式事件。",
        "notes": notes,
    }
    if session:
        d["session"] = session
    if source_conflict:
        d["source_conflict"] = True
    return d


def h(at, change, source_record_id=None, **kw):
    d = {"at": at, "change": change}
    if source_record_id:
        d["source_record_id"] = source_record_id
    d.update(kw)
    return d


cases = []

# EX-01：去重－硬匹配合併（兩來源同一活動）PASS
cases.append({
    "case_id": "EX-01", "title": "去重：兩來源指向同一活動（硬匹配）",
    "purpose": "同一 event 下掛兩個 source_record_id，history 記 linked，即為同一活動。",
    "expected": "PASS", "expected_failed_rules": [],
    "dataset": {"events": [ev(
        "evt-proto-m-countdown-20261204", "M Countdown",
        ["berriz-calendar:2001", "berriz-notice:20001"],
        history=[h("2026-12-03T09:00:00Z", "created", "berriz-calendar:2001"),
                 h("2026-12-03T10:00:00Z", "linked", "berriz-notice:20001",
                   note="同一活動")])]},
})

# EX-02：重複 event uuid FAIL
dup = str(uuid.uuid4())
cases.append({
    "case_id": "EX-02", "title": "重複 event uuid",
    "purpose": "uuid 全域唯一；兩筆不同 event_id 共用同一 uuid 即身份混淆。",
    "expected": "FAIL", "expected_failed_rules": ["R-EV-uuid-unique"],
    "dataset": {"events": [
        ev("evt-proto-a", "活動 A", ["berriz-notice:20101"], event_uuid=dup),
        ev("evt-proto-b", "活動 B", ["berriz-notice:20102"], event_uuid=dup)]},
})

# EX-03：合併已處理 PASS（主筆＋被合併筆雙雙記載重定向，來源已移交）
main_uuid = str(uuid.uuid4())
merged_uuid = str(uuid.uuid4())
redir = {"merged_from": "evt-proto-dup", "merged_from_uuid": merged_uuid,
         "redirect_to": "evt-proto-main", "redirect_to_uuid": main_uuid,
         "merged_at": "2026-12-03"}
cases.append({
    "case_id": "EX-03", "title": "合併已處理：被合併筆 merged、重定向指回主筆",
    "purpose": "被合併筆 status=merged、uuid 保留、來源移交主筆；主筆與被合併筆皆記載同一重定向。",
    "expected": "PASS", "expected_failed_rules": [],
    "dataset": {"events": [
        ev("evt-proto-main", "M Countdown", ["berriz-calendar:2002", "berriz-notice:20002"],
           event_uuid=main_uuid, redirects=[dict(redir)],
           merged_from="evt-proto-dup", merged_from_uuid=merged_uuid,
           history=[h("2026-12-03T09:00:00Z", "created", "berriz-calendar:2002"),
                    h("2026-12-03T11:00:00Z", "linked", "berriz-notice:20002")]),
        ev("evt-proto-dup", "M Countdown", [], status="merged",
           verification_status="unverified", event_uuid=merged_uuid,
           merged_from="evt-proto-dup", merged_from_uuid=merged_uuid,
           redirects=[dict(redir)], legacy_event_ids=["auto-berriz-cal-777"],
           history=[h("2026-12-03T08:00:00Z", "created", "berriz-calendar:777"),
                    h("2026-12-03T11:00:00Z", "merged", "berriz-calendar:777",
                      note="與主筆為同一活動")])]},
})

# EX-04：合併未處理（merged 但無重定向）FAIL
cases.append({
    "case_id": "EX-04", "title": "合併未處理：status=merged 但無 redirects／merged_from",
    "purpose": "被合併筆必須記載去向，否則舊 id 無處可查，等同刪除歷史。",
    "expected": "FAIL", "expected_failed_rules": ["R-EV-merged-has-redirect"],
    "dataset": {"events": [
        ev("evt-proto-main", "M Countdown", ["berriz-calendar:2003"],
           history=[h("2026-12-03T09:00:00Z", "created", "berriz-calendar:2003")]),
        ev("evt-proto-dup", "M Countdown", [], status="merged",
           verification_status="unverified",
           history=[h("2026-12-03T08:00:00Z", "created", "berriz-calendar:778")])]},
})

# EX-05：KST 時間解析 PASS（18:00 KST = 09:00Z，date 為 KST 日期）
cases.append({
    "case_id": "EX-05", "title": "時間解析：KST 18:00 對應 UTC 09:00，date 為 KST 日期",
    "purpose": "starts_at_utc 09:00Z 換算 Asia/Seoul 為 18:00，date 須為 2026-12-04。",
    "expected": "PASS", "expected_failed_rules": [],
    "dataset": {"events": [ev(
        "evt-proto-kst", "M Countdown", ["berriz-notice:20201"],
        date="2026-12-04", starts_at_utc="2026-12-04T09:00:00Z", time="18:00 KST")]},
})

# EX-06：Berriz 全日程換算 PASS（15:00Z → KST 日期 +1 天）
cases.append({
    "case_id": "EX-06", "title": "時間解析：Berriz 全日程 15:00Z，KST 日期 = UTC 日期 + 1 天",
    "purpose": "is_all_day=true 時 starts_at_utc 固定 15:00Z，真實 KST 日期為 UTC 日期 + 1 天。",
    "expected": "PASS", "expected_failed_rules": [],
    "dataset": {"events": [ev(
        "evt-proto-allday", "IVE 簽售會", ["berriz-calendar:2004"],
        date="2026-12-14", date_precision="date_only", is_all_day=True,
        starts_at_utc="2026-12-13T15:00:00Z", time=None, type_="簽售會")]},
})

# EX-07：無效時間／日期 FAIL
cases.append({
    "case_id": "EX-07", "title": "時間解析失敗：25:00 與 2 月 30 日",
    "purpose": "starts_at_utc 須為合法 ISO 時間，date 須為真實日曆日期；正則通過不代表合法。",
    "expected": "FAIL", "expected_failed_rules": ["R-EV-dates-real"],
    "dataset": {"events": [ev(
        "evt-proto-badtime", "M Countdown", ["berriz-notice:20202"],
        date="2026-02-30", starts_at_utc="2026-12-04T25:00:00Z", time="25:00 KST")]},
})

# EX-08：來源衝突卻標 verified FAIL
cases.append({
    "case_id": "EX-08", "title": "來源衝突：兩來源場館矛盾，仍標 verified",
    "purpose": "來源衝突未解決前不得標 verified；須進 pending_review。",
    "expected": "FAIL", "expected_failed_rules": ["R-EV-status-consistency"],
    "dataset": {"events": [ev(
        "evt-proto-conflict", "IVE 簽售會", ["berriz-calendar:2005", "berriz-notice:20203"],
        date="2026-12-14", date_precision="date_only", is_all_day=True,
        starts_at_utc="2026-12-13T15:00:00Z", time=None, type_="簽售會",
        verification_status="verified", source_conflict=True)]},
})

# EX-09：來源衝突進 pending_review PASS（與 EX-08 同輸入，僅狀態不同）
cases.append({
    "case_id": "EX-09", "title": "來源衝突：進 pending_review 佇列",
    "purpose": "衝突未解決時 verification_status=pending_review 為正確處理，不得自動合併或標 verified。",
    "expected": "PASS", "expected_failed_rules": [],
    "dataset": {"events": [ev(
        "evt-proto-conflict", "IVE 簽售會", ["berriz-calendar:2005", "berriz-notice:20203"],
        date="2026-12-14", date_precision="date_only", is_all_day=True,
        starts_at_utc="2026-12-13T15:00:00Z", time=None, type_="簽售會",
        verification_status="pending_review", source_conflict=True)]},
})

# EX-10：平台不同簽售分筆 PASS
cases.append({
    "case_id": "EX-10", "title": "平台不同簽售：同日兩場分筆，不合併",
    "purpose": "同日同專輯、平台不同即不同活動；去重鍵含 platform，不得誤併。",
    "expected": "PASS", "expected_failed_rules": [],
    "dataset": {"events": [
        ev("evt-proto-fansign-ktown4u", "IVE 簽售會", ["berriz-notice:20301"],
           date="2026-12-09", date_precision="date_only", starts_at_utc=None,
           time=None, type_="簽售會", platform="Ktown4u"),
        ev("evt-proto-fansign-yes24", "IVE 簽售會", ["berriz-notice:20302"],
           date="2026-12-09", date_precision="date_only", starts_at_utc=None,
           time=None, type_="簽售會", platform="YES24")]},
})

# EX-11：legacy_event_id 碰撞 FAIL
cases.append({
    "case_id": "EX-11", "title": "舊 id 碰撞：兩筆共用 legacy_event_id ive-gda-0110",
    "purpose": "legacy_event_id 全域唯一；跨年沿用舊人工 id 須被攔下，另配新 event_id。",
    "expected": "FAIL", "expected_failed_rules": ["R-EV-legacy-unique"],
    "dataset": {"events": [
        ev("evt-proto-gda-2026", "金唱片大獎", ["berriz-notice:20401"],
           date="2026-01-10", date_precision="date_only", starts_at_utc=None,
           time=None, type_="頒獎禮", legacy_event_ids=["ive-gda-0110"]),
        ev("evt-proto-gda-2027", "金唱片大獎", ["berriz-notice:20402"],
           date="2027-01-10", date_precision="date_only", starts_at_utc=None,
           time=None, type_="頒獎禮", legacy_event_ids=["ive-gda-0110"])]},
})

# EX-12：KST 日期不一致 FAIL（09:00Z 是 12/04 18:00 KST，date 卻寫 12/05）
cases.append({
    "case_id": "EX-12", "title": "時間解析失敗：starts_at_utc 與 date 的 KST 日期不一致",
    "purpose": "date 須為 starts_at_utc 的 KST 日期；寫錯一天即為 Berriz 全日程換算錯誤的同類問題。",
    "expected": "FAIL", "expected_failed_rules": ["R-EV-kst-date-consistent"],
    "dataset": {"events": [ev(
        "evt-proto-kst-mismatch", "M Countdown", ["berriz-notice:20204"],
        date="2026-12-05", starts_at_utc="2026-12-04T09:00:00Z", time="18:00 KST")]},
})

# EX-13：全日程換算錯誤 FAIL（15:00Z 卻把 date 寫成 UTC 日期）
cases.append({
    "case_id": "EX-13", "title": "時間解析失敗：全日程 15:00Z，date 誤寫 UTC 日期",
    "purpose": "is_all_day=true 時 date 須為 UTC 日期 + 1 天的 KST 日期；寫成 UTC 日期即少算一天。",
    "expected": "FAIL", "expected_failed_rules": ["R-EV-kst-date-consistent"],
    "dataset": {"events": [ev(
        "evt-proto-allday-wrong", "IVE 簽售會", ["berriz-calendar:2006"],
        date="2026-12-13", date_precision="date_only", is_all_day=True,
        starts_at_utc="2026-12-13T15:00:00Z", time=None, type_="簽售會")]},
})

doc = {
    "description": ("CHASING-RES-007-A 補充測試夾具：活動去重／合併／時間解析／來源衝突。"
                    "虛構／原型案例，僅供驗證規則測試，不污染 prototype/events-v1.json。"
                    "藝人 uuid 參照以 artists-v3.json 為準。"),
    "fixtures_version": "res-007-fixtures-events-1",
    "expected_summary": {"fail": 7, "pass": 6, "total": 13},
    "note": ("每個 case 為一個小型獨立 dataset（events 陣列）。expected 為該 dataset 依 "
             "R07 驗證規則的預期整體 verdict；expected_failed_rules 列出預期觸發的規則編號。"
             "sources 一律為 https://example.invalid/prototype-event-source（夾具專用佔位符）。"),
    "cases": cases,
}
DST.write_text(json.dumps(doc, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
print(f"wrote {DST}: {len(cases)} cases")
for c in cases:
    print(f"{c['case_id']} expected={c['expected']:4s} rules={c['expected_failed_rules']}")

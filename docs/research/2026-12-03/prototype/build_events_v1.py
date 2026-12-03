#!/usr/bin/env python3
"""CHASING-RES-007-A：生成 prototype/events-v1.json（Event Registry 隔離原型）。

全部事件皆為原型示例資料（非正式事件、非已驗證真實行程）：
- 案例取材自 R06-05 §2 的測試案例表（合併／拆分／延期／取消／重複公告／
  同日多場次／平台不同簽售／待核實／跨年撞 id／多藝人同台／團體＋成員同場），
  來源編號（berriz-calendar:987 等）沿用 R06-05 的示例編號，非已驗證真實公告。
- 來源連結一律用 https://example.invalid/prototype-event-source 佔位符，
  不得寫成真實官方連結。
- 事件身份：uuid（UUID v4，永久關聯鍵）＋ event_id（evt-<slug>，人類可讀映射層）
  ＋ legacy_event_ids（舊人工／自動 id 對照）。
- artist_ids 一律填藝人 uuid（v3 規則），取自 artists-v3.json，不得手打。
用法：python3 build_events_v1.py（冪等：uuid 由 event_id 經隨機種子固定？否——
每次執行重新產生 uuid4；產出檔以寫入為準，驗證以檔案內容為準。）
"""
import json
import uuid
from pathlib import Path

HERE = Path(__file__).parent
DST = HERE / "events-v1.json"

v3 = json.loads((HERE / "artists-v3.json").read_text(encoding="utf-8"))
UUID = {a["artist_id"]: a["uuid"] for a in v3["artists"]}
IVE = UUID["ive"]
ANYUJIN = UUID["anyujin"]

SRC_PLACEHOLDER = "https://example.invalid/prototype-event-source"
NOTE_PROTO = "原型示例資料，非正式事件、非已驗證真實行程。"

def ev(event_id, title, artist_ids, source_record_ids, *, status="active",
       verification_status="partial", date, date_precision="exact",
       starts_at_utc=None, time=None, is_all_day=False, type_=None,
       platform=None, city="首爾", location="待確認", venue_id=None,
       announced_time_raw="未公布", history=None, previous_titles=None,
       split_from=None, tour_id=None, parent_event_id=None,
       merged_from=None, merged_from_uuid=None, redirects=None,
       legacy_event_ids=None, tags=None, ticket_url=None, source_url=None,
       first_seen_at="2026-12-03T10:00:00Z", notes=None):
    return {
        "uuid": str(uuid.uuid4()),
        "event_id": event_id,
        "title": title,
        "previous_titles": previous_titles or [],
        "artist_ids": artist_ids,
        "source_record_ids": source_record_ids,
        "announced_time_raw": announced_time_raw,
        "timezone_iana": "Asia/Seoul",
        "starts_at_utc": starts_at_utc,
        "date": date,
        "date_precision": date_precision,
        "time": time,
        "is_all_day": is_all_day,
        "venue_id": venue_id,
        "city": city,
        "location": location,
        "scope": "韓國",
        "category": "Kpop",
        "type": type_,
        "platform": platform,
        "status": status,
        "tags": tags or ["原型資料", "待核實"],
        "ticket_url": ticket_url,
        "source_url": source_url or SRC_PLACEHOLDER,
        "first_seen_at": first_seen_at,
        "verification_status": verification_status,
        "history": history or [],
        "split_from": split_from,
        "tour_id": tour_id,
        "parent_event_id": parent_event_id,
        "merged_from": merged_from,
        "merged_from_uuid": merged_from_uuid,
        "redirects": redirects or [],
        "legacy_event_ids": legacy_event_ids or [],
        "prototype_note": NOTE_PROTO,
        "notes": notes,
    }

def h(at, change, source_record_id=None, **kw):
    d = {"at": at, "change": change}
    if source_record_id:
        d["source_record_id"] = source_record_id
    d.update(kw)
    return d

events = []

# 1. 合併／重複公告：Berriz 日曆＋Berriz 公告指向同一活動（R06-05 §2 合併、重複公告）
e1 = ev("evt-ive-m-countdown-20261204", "M Countdown",
        [IVE], ["berriz-calendar:987", "berriz-notice:12345"],
        date="2026-12-04", starts_at_utc="2026-12-04T09:00:00Z", time="18:00 KST",
        type_="打歌舞台", announced_time_raw="18:00 KST",
        history=[
            h("2026-12-03T09:00:00Z", "created", "berriz-calendar:987"),
            h("2026-12-03T10:00:00Z", "linked", "berriz-notice:12345",
              note="同一活動，公告補充了售票資訊"),
        ],
        notes="R06-05 §2 合併案例：同一 event_id 下掛兩個 source_record_id。")
events.append(e1)

# 2/3. 同日多場次：12/6 演唱會午場＋晚場，同一巡演、各自 event_id（R06-05 §2 同日多場次）
for sess, utc, t in (("matinee", "2026-12-06T05:00:00Z", "14:00 KST"),
                     ("evening", "2026-12-06T10:00:00Z", "19:00 KST")):
    events.append(ev(f"evt-ive-concert-seoul-20261206-{sess}",
                     "IVE 演唱會首爾場（午場）" if sess == "matinee" else "IVE 演唱會首爾場（晚場）",
                     [IVE], [f"starship-notice:701-{sess}"],
                     date="2026-12-06", starts_at_utc=utc, time=t,
                     type_="演唱會", tour_id="tour-prototype-ive-seoul-202612",
                     announced_time_raw=t,
                     history=[h("2026-12-03T09:00:00Z", "created", f"starship-notice:701-{sess}")],
                     notes="R06-05 §2 同日多場次案例：午場／晚場分筆，tour_id 相同；"
                           "session 欄位用於去重鍵區分，不得合併為一筆。"))
    events[-1]["session"] = sess

# 4/5. 拆分：一則 Starship 公告含 12/19 演唱會＋12/20 簽售會（R06-05 §2 拆分）
split = {"source_record_id": "starship-notice:777",
         "note": "一則公告含兩活動，按日期拆分；兩筆共享同一 source_record_id。"}
events.append(ev("evt-ive-concert-seoul-20261219", "IVE 演唱會首爾場",
                 [IVE], ["starship-notice:777"],
                 date="2026-12-19", starts_at_utc="2026-12-19T10:00:00Z", time="19:00 KST",
                 type_="演唱會", tour_id="tour-prototype-ive-seoul-202612",
                 announced_time_raw="19:00 KST", split_from=split,
                 history=[h("2026-12-03T09:00:00Z", "created", "starship-notice:777",
                           note="split from starship-notice:777")],
                 notes="R06-05 §2 拆分案例之一。"))
events.append(ev("evt-ive-fansign-seoul-20261220", "IVE 簽售會",
                 [IVE], ["starship-notice:777"],
                 date="2026-12-20", date_precision="date_only",
                 starts_at_utc=None, time=None,
                 type_="簽售會", platform=None, split_from=split,
                 announced_time_raw="未公布",
                 history=[h("2026-12-03T09:00:00Z", "created", "starship-notice:777",
                           note="split from starship-notice:777")],
                 notes="R06-05 §2 拆分案例之二；時間未公布，date_precision=date_only，"
                       "starts_at_utc 為 null，不得假裝有時間。"))

# 6. 延期：原 12/6 延至 12/13，event_id 不變，舊日期留 history（R06-05 §2 延期）
events.append(ev("evt-ive-fan-concert-20261213", "IVE Fan Concert",
                 [IVE], ["berriz-notice:12399"],
                 date="2026-12-13", starts_at_utc="2026-12-13T10:00:00Z", time="19:00 KST",
                 type_="演唱會", announced_time_raw="19:00 KST",
                 history=[
                     h("2026-12-01T09:00:00Z", "created", "berriz-notice:12399",
                       note="原定 2026-12-06"),
                     h("2026-12-03T09:00:00Z", "postponed", "berriz-notice:12399",
                       old_date="2026-12-06", new_date="2026-12-13"),
                 ],
                 notes="R06-05 §2 延期案例：event_id 不變，舊日期保留在 history，不刪除。"))

# 7. 取消：拼盤演出取消，不刪除（R06-05 §2 取消）
events.append(ev("evt-ive-showcase-20261208", "IVE Showcase",
                 [IVE], ["berriz-notice:12410"],
                 date="2026-12-08", date_precision="date_only",
                 starts_at_utc=None, time=None, status="cancelled",
                 type_="見面會", announced_time_raw="未公布",
                 history=[
                     h("2026-12-02T09:00:00Z", "created", "berriz-notice:12410"),
                     h("2026-12-03T09:00:00Z", "cancelled", "berriz-notice:12410",
                       note="官方公告取消"),
                 ],
                 notes="R06-05 §2 取消案例：status=cancelled，不刪除，前端顯示「已取消」。"))

# 8/9. 平台不同簽售：同日同專輯，Ktown4u 與 YES24 各一場，不得合併（R06-05 §2）
for plat in ("Ktown4u", "YES24"):
    slug = plat.lower().replace("24", "24")
    events.append(ev(f"evt-ive-fansign-{slug}-20261209", "IVE 簽售會",
                     [IVE], [f"berriz-notice:12420-{slug}"],
                     date="2026-12-09", date_precision="date_only",
                     starts_at_utc=None, time=None,
                     type_="簽售會", platform=plat,
                     announced_time_raw="未公布",
                     history=[h("2026-12-03T09:00:00Z", "created", f"berriz-notice:12420-{slug}")],
                     notes="R06-05 §2 平台不同簽售案例：平台不同即不同活動，不得合併。"))

# 10. 已合併的重複筆：併入 #1，不物理刪除，uuid 保留，來源已移交主筆（R06-05 §1.4 活動合併）
dup_uuid = str(uuid.uuid4())
redir_dup_to_main = {"merged_from": "evt-ive-m-countdown-20261204-dup",
                     "merged_from_uuid": dup_uuid,
                     "redirect_to": "evt-ive-m-countdown-20261204",
                     "redirect_to_uuid": e1["uuid"],
                     "merged_at": "2026-12-03"}
events.append(ev("evt-ive-m-countdown-20261204-dup", "M Countdown",
                 [IVE], [],
                 date="2026-12-04", date_precision="date_only",
                 starts_at_utc=None, time=None, status="merged",
                 type_="打歌舞台", verification_status="unverified",
                 merged_from="evt-ive-m-countdown-20261204-dup",
                 merged_from_uuid=dup_uuid,
                 redirects=[dict(redir_dup_to_main)],
                 legacy_event_ids=["auto-berriz-cal-555"],
                 history=[
                     h("2026-12-03T08:00:00Z", "created", "berriz-calendar:555"),
                     h("2026-12-03T11:00:00Z", "merged", "berriz-calendar:555",
                       note="與 evt-ive-m-countdown-20261204 為同一活動，來源已移交主筆"),
                 ],
                 notes="R06-05 §1.4 活動合併案例：被合併筆 status=merged、uuid 保留、"
                       "source_record_ids 已移交主筆（本筆為空），舊自動 id 留 legacy_event_ids。"))
# 修正：merged_from_uuid 應為本筆自己的 uuid（自指身份），redirects 的 merged_from_uuid 同本筆 uuid
events[-1]["uuid"] = dup_uuid
events[-1]["merged_from_uuid"] = dup_uuid
# 主筆亦記載同一條重定向（與藝人 FX-04 主筆／被合併筆雙雙記載的模式一致）
e1["redirects"] = [dict(redir_dup_to_main)]
e1["merged_from"] = "evt-ive-m-countdown-20261204-dup"
e1["merged_from_uuid"] = dup_uuid

# 11. 跨年撞 id：2027 金唱片大獎，拒絕沿用 ive-gda-0110，分配新 event_id（R06-05 §2 跨年撞 id）
events.append(ev("evt-ive-gda-20270110", "金唱片大獎",
                 [IVE], ["berriz-notice:12500"],
                 date="2027-01-10", date_precision="date_only",
                 starts_at_utc=None, time=None,
                 type_="頒獎禮", announced_time_raw="未公布",
                 history=[h("2026-12-03T09:00:00Z", "created", "berriz-notice:12500")],
                 notes="R06-05 §2 跨年撞 id 案例：人工 id ive-gda-0110 已對應 2026 年同活動"
                       "（不在本原型檔內），本筆拒絕沿用，event_id 含年份；"
                       "legacy_event_ids 不寫入 ive-gda-0110，以免與 2026 年筆衝突。"))

# 12. 團體＋成員同場：AAA 團體活動（R06-05 §2 多藝人同台／團體＋成員同場之前半）
events.append(ev("evt-ive-aaa-20261206", "AAA 頒獎禮",
                 [IVE], ["berriz-notice:12510"],
                 date="2026-12-06", date_precision="date_only",
                 starts_at_utc=None, time=None,
                 type_="頒獎禮", announced_time_raw="未公布",
                 history=[h("2026-12-03T09:00:00Z", "created", "berriz-notice:12510")],
                 notes="R06-05 §2 團體＋成員同場案例：團體活動關聯 [ive]，"
                       "成員個人主持另立一筆（下一筆），兩筆分開，不互相推導。"))

# 13. 成員個人活動：安俞真個人主持，同日與團體活動分開（後半）
events.append(ev("evt-anyujin-mc-20261206", "安俞真主持",
                 [ANYUJIN], ["berriz-notice:12511"],
                 date="2026-12-06", date_precision="date_only",
                 starts_at_utc=None, time=None,
                 type_="主持", announced_time_raw="未公布",
                 history=[h("2026-12-03T09:00:00Z", "created", "berriz-notice:12511")],
                 notes="R06-05 §2 團體＋成員同場案例：個人活動關聯 [anyujin uuid]，與團體筆分開。"
                       "多藝人同台（IVE＋aespa）案例未收入：aespa 尚未註冊、無已驗證 uuid，"
                       "不得編造 uuid 填入，見 R07-01 §6。"))

# 14. 待核實：兩來源場館衝突（首爾 vs 待確認），不自動合併，進 pending_review（R06-05 §2 待核實）
# 同時示範 Berriz 全日程換算：is_all_day，starts_at_utc 15:00Z（12/13）→ KST 日期 12/14
events.append(ev("evt-ive-fansign-20261214", "IVE 簽售會",
                 [IVE], ["berriz-calendar:1001", "berriz-notice:12520"],
                 date="2026-12-14", date_precision="date_only", is_all_day=True,
                 starts_at_utc="2026-12-13T15:00:00Z", time=None,
                 type_="簽售會", platform=None, verification_status="pending_review",
                 announced_time_raw="未公布（Berriz 日曆全日程條目，原值 15:00Z）",
                 history=[
                     h("2026-12-03T09:00:00Z", "created", "berriz-calendar:1001",
                       note="全日程條目：startDate 15:00Z，KST 日期 = UTC 日期 + 1 天"),
                     h("2026-12-03T10:00:00Z", "linked", "berriz-notice:12520",
                       note="來源衝突：日曆場館為首爾，公告場館為待確認；不自動合併，進 pending_review"),
                 ],
                 notes="R06-05 §2 待核實案例＋Berriz 全日程換算：is_all_day=true 時 "
                       "starts_at_utc 固定 15:00Z，真實 KST 日期 = UTC 日期 + 1 天（12/13→12/14）；"
                       "場館衝突未解決前 verification_status=pending_review。"))

doc = {
    "schema_version": "res-007-r07-events-1",
    "task_id": "CHASING-RES-007-A",
    "based_on": "CHASING-RES-006-R06-05（Event Registry 設計）＋ UI-DATA-CONTRACT.md §2",
    "research_date": "2026-12-04",
    "status": "RESEARCHED / PENDING REVIEW",
    "branch": "research/data-sources",
    "baseline_commit": "868162299feda772205f27cf99b6023d06241bda",
    "benchmark_commit": "c39e861b9d6b555f653cf67d61e9cf6e1e8b474e",
    "scope": ("Event Registry 隔離原型：14 筆原型示例事件，全部標註為原型資料、非正式事件。"
              "僅供研究與驗證腳本測試；未修改正式 data/events.json、正式採集器、Actions、"
              "前端、正式資料庫。"),
    "association_rule": ("Event.artist_ids 一律填藝人 uuid（v3 永久關聯鍵）；"
                         "event 自身身份為 uuid（永久關聯鍵）＋ event_id（evt-<slug>，人類可讀映射層）；"
                         "source_record_ids 為 <source_id>:<來源原生 id>，多對多映射；"
                         "legacy_event_ids 只作舊 id 對照，不得作關聯值。"),
    "prototype_warning": ("本檔全部 14 筆皆為原型示例資料，非正式事件、非已驗證真實行程；"
                          "來源編號沿用 R06-05 示例編號，source_url 一律為 example.invalid 佔位符；"
                          "不得直接寫入正式 data/events.json。"),
    "events": events,
}
DST.write_text(json.dumps(doc, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
print(f"wrote {DST}: {len(events)} events")
for e in events:
    print(f"{e['event_id']:45s} {e['status']:9s} {e['date']} artists={len(e['artist_ids'])} srcs={e['source_record_ids']}")

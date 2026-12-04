# Berriz 授權申請信 R03 待審草稿

只供創始人及PM審核，禁止寄送或聯繫。保留2026-12-03目錄R01/R02原件。本版依DATA-01證據修訂，不宣稱已獲授權。收件管道及最新條款未於DATA-02重新核實；寄前另核並另取批准。

## English draft

Subject: Request for permission to use public IVE schedule information in CHASING

To the Berriz team,

I operate CHASING, a fan-made K-pop schedule guide designed to cover multiple artists. This request concerns only IVE information on Berriz. CHASING is not affiliated with Berriz, Kakao Entertainment, Starship Entertainment, or IVE.

We seek written permission for limited automated access, storage of structured event facts, and public display with appropriate links and attribution. Our existing implementation uses undocumented service endpoints. We have not obtained permission for this automated use. Historical workflow logs first show the notices collector running on 30 November 2026 and the calendar collector later that day. This dates the available evidence, rather than proving the first access by every person or tool.

Our workflow is configured hourly. Across the observed period from 28 November to 4 December 2026 it recorded 29 runs: 12 scheduled and 17 manual. Those are workflow totals, not Berriz access totals. Berriz notices have completion summaries in 12 runs, comprising five scheduled and seven manual runs. The calendar has completion summaries in 11 runs, comprising five scheduled and six manual runs. There were substantial gaps between scheduled runs. The cause has not been established.

The implementation requests a notices list, details for selected recent notices, and two calendar months. Historical notices summaries report ten list items and two event candidates per run, but the code does not impose an explicit ten-detail hard limit. Logs do not count every detail request. Combining the observed summaries with the corresponding code gives a derived range of 58 to 154 application-level request calls across these collector runs, not a directly measured total. It excludes browsing, research tools, and other clients. We would follow a frequency and request limit approved by you; we do not represent the current schedule as a reliable hourly service.

The collector is configured without login credentials. We intend to request only information publicly available without membership. We have not independently established that every internal endpoint response is identical to the public website view; any permitted access method and content scope should be confirmed by you. We will not bypass access restrictions.

CHASING stores event titles, dates, times, locations, and relevant links rather than republishing complete notice bodies. At the reviewed snapshot, its 148 events included 106 Berriz-linked entries: 105 manually maintained entries and one surviving automated entry. This does not establish the original provenance of every manually maintained entry. Notice-derived links currently lead to the notice list, not necessarily a unique notice page. Attribution is incomplete. Subject to permission, we propose explicit per-event attribution and source links in a form acceptable to you.

[Founder to confirm before sending: CHASING is currently free, has no advertising, and earns no revenue.] We make no promise of permanent non-commercial status. Any future commercial use would require separate written permission, and would not be covered by this request.

If you do not permit the use described here, or require limits, cessation, removal, or a different authorised access method, we will follow your instructions through an approved operational change. Please let us know whether your team can consider this request, or direct us to the appropriate contact.

Sincerely,
[Founder name]
[Contact address]
[Date]

## 繁體中文事實對照與審核關卡

- 多藝人平台，本次只申請IVE；無關聯或已授權聲明。
- 既往未獲自動使用許可；可用日誌首次見公告於2026-11-30、日曆同日稍後，非證明所有工具的首次存取。
- workflow 29次不等於Berriz 29次。公告12次（排程5／手動7），日曆11次（排程5／手動6）。缺口原因未知，不指稱平台已證實丟棄。
- 58–154為程式與日誌推導界限，不是精確實測，也不涵蓋人工／其他工具。歷史列表10筆不等於程式硬上限。
- 免登入配置不等於已驗證所有端點內容均公開或已授權。只申請合法公開範圍，不繞過限制。
- 148筆中106筆連Berriz（105人工＋1自動）；不能推論所有人工條目原始溯源。公告連列表而非單篇，署名仍不完整。
- 「目前免費無廣告無收入」待創始人確認；未來商業使用另取書面許可。
- 收件地址、對方授權權限、最新條款、內容事實、正式限額及停止／移除責任人需寄前批准。本輪沒有發信或聯繫。

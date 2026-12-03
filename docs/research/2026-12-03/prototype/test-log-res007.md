# CHASING-RES-007-A 驗證執行輸出

執行時間（UTC）：以檔案寫入時間為準；本腳本只做離線靜態檢查（Layer 1），不呼叫任何外部 API。

## 1. artists-v3.json（Artist Registry v3 原型）
共 257 項檢查，通過 257 項，失敗 0 項。

## 2. events-v1.json（Event Registry v1 隔離原型，14 筆）
共 333 項檢查，通過 333 項，失敗 0 項。

## 3. 既有 14 個身份夾具（prototype/fixtures/fixtures.json）
比對對象為預期 verdict（PASS／FAIL）；expected_failed_rules 為 v2 編號，僅作對照，不作字面比對。預期 FAIL 者為負向測試，實跑 FAIL 即為通過。

### FX-01 同名兩人（虛構）
- 預期 verdict：PASS；實跑 verdict：PASS；一致 ✅
- 預期觸發規則（v2 編號，夾具原文）：['—']
- 實跑觸發規則（v3 編號）：['—']
### FX-02 改名（虛構團體改名，artist_id 不變）
- 預期 verdict：PASS；實跑 verdict：PASS；一致 ✅
- 預期觸發規則（v2 編號，夾具原文）：['—']
- 實跑觸發規則（v3 編號）：['—']
### FX-03 合併未處理：兩筆 active 紀錄共用同一 MBID
- 預期 verdict：FAIL；實跑 verdict：FAIL；一致 ✅
- 預期觸發規則（v2 編號，夾具原文）：['R-mbid-unique']
- 實跑觸發規則（v3 編號）：['R-mbid-unique']
- 規則對照（v2→v3）：['R-mbid-unique']
- 備註：預期 FAIL 的負向測試，實跑亦 FAIL，verdict 一致。
### FX-04 合併已處理：被合併筆標 merged、MBID 移入 previous_ids、redirects 指回主筆
- 預期 verdict：PASS；實跑 verdict：PASS；一致 ✅
- 預期觸發規則（v2 編號，夾具原文）：['—']
- 實跑觸發規則（v3 編號）：['—']
### FX-05 MBID 與 QID 同時缺失仍可建檔（虛構新出道團體）
- 預期 verdict：PASS；實跑 verdict：PASS；一致 ✅
- 預期觸發規則（v2 編號，夾具原文）：['—']
- 實跑觸發規則（v3 編號）：['—']
### FX-06 非法 UUID：版本非 v4（第 3 組首字非 4）
- 預期 verdict：FAIL；實跑 verdict：FAIL；一致 ✅
- 預期觸發規則（v2 編號，夾具原文）：['R-uuid-v4']
- 實跑觸發規則（v3 編號）：['R-uuid-v4']
- 規則對照（v2→v3）：['R-uuid-v4']
- 備註：預期 FAIL 的負向測試，實跑亦 FAIL，verdict 一致。
### FX-07 重複 uuid：兩筆不同 artist_id 共用同一 uuid
- 預期 verdict：FAIL；實跑 verdict：FAIL；一致 ✅
- 預期觸發規則（v2 編號，夾具原文）：['R-uuid-unique', 'R-uuid-artist-id-1to1']
- 實跑觸發規則（v3 編號）：['R-uuid-artist-id-1to1', 'R-uuid-unique']
- 規則對照（v2→v3）：['R-uuid-unique', 'R-uuid-artist-id-1to1']
- 備註：預期 FAIL 的負向測試，實跑亦 FAIL，verdict 一致。
### FX-08 member_of 指向不存在的 artist_id
- 預期 verdict：FAIL；實跑 verdict：FAIL；一致 ✅
- 預期觸發規則（v2 編號，夾具原文）：['R-assoc-target-exists']
- 實跑觸發規則（v3 編號）：['R-assoc-target-exists[orphan-member.member_of]', 'R-assoc-uses-uuid[orphan-member.member_of]']
- 規則對照（v2→v3）：['R-assoc-target-exists']
- 備註：預期 FAIL 的負向測試，實跑亦 FAIL，verdict 一致。
### FX-09 日期格式錯誤：date_of_birth 非 ISO 日曆日期
- 預期 verdict：FAIL；實跑 verdict：FAIL；一致 ✅
- 預期觸發規則（v2 編號，夾具原文）：['R-date-valid']
- 實跑觸發規則（v3 編號）：['R-date-valid[bad-date.date_of_birth]']
- 規則對照（v2→v3）：['R-date-valid']
- 備註：預期 FAIL 的負向測試，實跑亦 FAIL，verdict 一致。
### FX-10 members 與 member_of 不一致（單向關聯）
- 預期 verdict：FAIL；實跑 verdict：FAIL；一致 ✅
- 預期觸發規則（v2 編號，夾具原文）：['R-members-bidirectional']
- 實跑觸發規則（v3 編號）：['R-assoc-target-exists[duo.members]', 'R-assoc-uses-uuid[duo.members]', 'R-members-bidirectional[duo->duo-member]']
- 規則對照（v2→v3）：['R-members-bidirectional']
- 備註：預期 FAIL 的負向測試，實跑亦 FAIL，verdict 一致。
### FX-11 關聯欄位誤用 uuid 而非 artist_id slug
- 預期 verdict：FAIL；實跑 verdict：FAIL；一致 ✅
- 預期觸發規則（v2 編號，夾具原文）：['R-assoc-uses-artist-id', 'R-assoc-target-exists']
- 實跑觸發規則（v3 編號）：['R-assoc-target-exists[crew.members]']
- 規則對照（v2→v3）：['R-assoc-uses-uuid（v3 更名；語義反轉：uuid 為正確關聯值）', 'R-assoc-target-exists']
- 備註：預期 FAIL 的負向測試，實跑亦 FAIL，verdict 一致。
### FX-12 Event.artist_ids 誤用 MBID 而非 artist_id slug
- 預期 verdict：FAIL；實跑 verdict：FAIL；一致 ✅
- 預期觸發規則（v2 編號，夾具原文）：['R-event-artist-ids-uses-artist-id']
- 實跑觸發規則（v3 編號）：['R-event-artist-ids-uses-uuid[events[0]]']
- 規則對照（v2→v3）：['R-event-artist-ids-uses-uuid']
- 備註：預期 FAIL 的負向測試，實跑亦 FAIL，verdict 一致。
### FX-13 redirects 自我指向（重定向迴圈）
- 預期 verdict：FAIL；實跑 verdict：FAIL；一致 ✅
- 預期觸發規則（v2 編號，夾具原文）：['R-redirect-no-self-loop']
- 實跑觸發規則（v3 編號）：['R-merge-previous-ids-complete[loop-group]', 'R-merge[loop-group]', 'R-redirect-chain-terminates[loop-group]', 'R-redirect-no-self-loop[loop-group[0]]']
- 規則對照（v2→v3）：['R-redirect-no-self-loop']
- 備註：預期 FAIL 的負向測試，實跑亦 FAIL，verdict 一致。
### FX-14 外部 ID 用空字串而非 null
- 預期 verdict：FAIL；實跑 verdict：FAIL；一致 ✅
- 預期觸發規則（v2 編號，夾具原文）：['R-no-empty-string']
- 實跑觸發規則（v3 編號）：['R-mbid-format', 'R-no-empty-string']
- 規則對照（v2→v3）：['R-no-empty-string']
- 備註：預期 FAIL 的負向測試，實跑亦 FAIL，verdict 一致。

身份夾具 verdict 一致：14/14 案。

## 4. 補充活動夾具（prototype/fixtures/fixtures-events-res007.json，13 案）

### EX-01 去重：兩來源指向同一活動（硬匹配）
- 預期 verdict：PASS；實跑 verdict：PASS；一致 ✅
- 預期觸發規則（v2 編號，夾具原文）：['—']
- 實跑觸發規則（v3 編號）：['—']
### EX-02 重複 event uuid
- 預期 verdict：FAIL；實跑 verdict：FAIL；一致 ✅
- 預期觸發規則（v2 編號，夾具原文）：['R-EV-uuid-unique']
- 實跑觸發規則（v3 編號）：['R-EV-no-silent-duplicate[evt-proto-b]', 'R-EV-uuid-unique']
- 備註：預期 FAIL 的負向測試，實跑亦 FAIL，verdict 一致。
### EX-03 合併已處理：被合併筆 merged、重定向指回主筆
- 預期 verdict：PASS；實跑 verdict：PASS；一致 ✅
- 預期觸發規則（v2 編號，夾具原文）：['—']
- 實跑觸發規則（v3 編號）：['—']
### EX-04 合併未處理：status=merged 但無 redirects／merged_from
- 預期 verdict：FAIL；實跑 verdict：FAIL；一致 ✅
- 預期觸發規則（v2 編號，夾具原文）：['R-EV-merged-has-redirect']
- 實跑觸發規則（v3 編號）：['R-EV-merged-has-redirect[evt-proto-dup]']
- 備註：預期 FAIL 的負向測試，實跑亦 FAIL，verdict 一致。
### EX-05 時間解析：KST 18:00 對應 UTC 09:00，date 為 KST 日期
- 預期 verdict：PASS；實跑 verdict：PASS；一致 ✅
- 預期觸發規則（v2 編號，夾具原文）：['—']
- 實跑觸發規則（v3 編號）：['—']
### EX-06 時間解析：Berriz 全日程 15:00Z，KST 日期 = UTC 日期 + 1 天
- 預期 verdict：PASS；實跑 verdict：PASS；一致 ✅
- 預期觸發規則（v2 編號，夾具原文）：['—']
- 實跑觸發規則（v3 編號）：['—']
### EX-07 時間解析失敗：25:00 與 2 月 30 日
- 預期 verdict：FAIL；實跑 verdict：FAIL；一致 ✅
- 預期觸發規則（v2 編號，夾具原文）：['R-EV-dates-real']
- 實跑觸發規則（v3 編號）：['R-EV-dates-real[evt-proto-badtime.date]', 'R-EV-dates-real[evt-proto-badtime.starts_at_utc]', 'R-EV-time-parse[evt-proto-badtime]']
- 備註：預期 FAIL 的負向測試，實跑亦 FAIL，verdict 一致。
### EX-08 來源衝突：兩來源場館矛盾，仍標 verified
- 預期 verdict：FAIL；實跑 verdict：FAIL；一致 ✅
- 預期觸發規則（v2 編號，夾具原文）：['R-EV-status-consistency']
- 實跑觸發規則（v3 編號）：['R-EV-status-consistency[evt-proto-conflict]']
- 備註：預期 FAIL 的負向測試，實跑亦 FAIL，verdict 一致。
### EX-09 來源衝突：進 pending_review 佇列
- 預期 verdict：PASS；實跑 verdict：PASS；一致 ✅
- 預期觸發規則（v2 編號，夾具原文）：['—']
- 實跑觸發規則（v3 編號）：['—']
### EX-10 平台不同簽售：同日兩場分筆，不合併
- 預期 verdict：PASS；實跑 verdict：PASS；一致 ✅
- 預期觸發規則（v2 編號，夾具原文）：['—']
- 實跑觸發規則（v3 編號）：['—']
### EX-11 舊 id 碰撞：兩筆共用 legacy_event_id ive-gda-0110
- 預期 verdict：FAIL；實跑 verdict：FAIL；一致 ✅
- 預期觸發規則（v2 編號，夾具原文）：['R-EV-legacy-unique']
- 實跑觸發規則（v3 編號）：['R-EV-legacy-unique[evt-proto-gda-2027]']
- 備註：預期 FAIL 的負向測試，實跑亦 FAIL，verdict 一致。
### EX-12 時間解析失敗：starts_at_utc 與 date 的 KST 日期不一致
- 預期 verdict：FAIL；實跑 verdict：FAIL；一致 ✅
- 預期觸發規則（v2 編號，夾具原文）：['R-EV-kst-date-consistent']
- 實跑觸發規則（v3 編號）：['R-EV-kst-date-consistent[evt-proto-kst-mismatch]']
- 備註：預期 FAIL 的負向測試，實跑亦 FAIL，verdict 一致。
### EX-13 時間解析失敗：全日程 15:00Z，date 誤寫 UTC 日期
- 預期 verdict：FAIL；實跑 verdict：FAIL；一致 ✅
- 預期觸發規則（v2 編號，夾具原文）：['R-EV-kst-date-consistent']
- 實跑觸發規則（v3 編號）：['R-EV-kst-date-consistent[evt-proto-allday-wrong]']
- 備註：預期 FAIL 的負向測試，實跑亦 FAIL，verdict 一致。

補充夾具 verdict 一致：13/13 案。

## 總結
- artists-v3.json：全部通過
- events-v1.json：全部通過
- 身份夾具：14/14 案 verdict 一致
- 補充活動夾具：13/13 案 verdict 一致
- 總判定：全部一致 ✅

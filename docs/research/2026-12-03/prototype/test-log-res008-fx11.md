# CHASING-RES-008-W1 任務 1 驗證執行輸出

執行時間（UTC）：以檔案寫入時間為準；本腳本只做離線靜態檢查（Layer 1），不呼叫任何外部 API。驗證邏輯重用 validate-res007.py 的 validate_artist_dataset（v3 規則），不複製、不改舊腳本。

## 0. 舊版夾具凍結檢查
- fixtures.json SHA-256：83e028e23305be84b317fcaf7b790777f3f86612f41b1f0bd4cf314c74cd84cb
- 預期值（R07-04 §7.1）：83e028e23305be84b317fcaf7b790777f3f86612f41b1f0bd4cf314c74cd84cb
- 判定：一致，未修改 ✅

## 0b. 新版 dataset 同一性檢查（FX-01～FX-14 須與舊版逐字相同）
- 逐字相同：14 案（FX-01, FX-02, FX-03, FX-04, FX-05, FX-06, FX-07, FX-08, FX-09, FX-10, FX-11, FX-12, FX-13, FX-14）
- 有差異：0 案（無）
- 新增案：FX-15, FX-16
- 判定：全部逐字相同 ✅

## 1. 新版身份夾具（prototype/fixtures/fixtures-v2.json，16 案）
比對對象為預期 verdict（PASS／FAIL）與預期觸發規則集合（v3 基礎編號，字面比對）。預期 FAIL 者為負向測試，實跑 FAIL 即為通過。

### FX-01 同名兩人（虛構）
- 預期 verdict：PASS；實跑 verdict：PASS；一致 ✅
- 預期觸發規則（v3）：['—']
- 實跑觸發規則（v3，基礎編號）：['—']
- 規則集合：一致 ✅
### FX-02 改名（虛構團體改名，artist_id 不變）
- 預期 verdict：PASS；實跑 verdict：PASS；一致 ✅
- 預期觸發規則（v3）：['—']
- 實跑觸發規則（v3，基礎編號）：['—']
- 規則集合：一致 ✅
### FX-03 合併未處理：兩筆 active 紀錄共用同一 MBID
- 預期 verdict：FAIL；實跑 verdict：FAIL；一致 ✅
- 預期觸發規則（v3）：['R-mbid-unique']
- 實跑觸發規則（v3，基礎編號）：['R-mbid-unique']
- 規則集合：一致 ✅
- 備註：預期 FAIL 的負向測試，實跑亦 FAIL，verdict 一致。
### FX-04 合併已處理：被合併筆標 merged、MBID 移入 previous_ids、redirects 指回主筆
- 預期 verdict：PASS；實跑 verdict：PASS；一致 ✅
- 預期觸發規則（v3）：['—']
- 實跑觸發規則（v3，基礎編號）：['—']
- 規則集合：一致 ✅
### FX-05 MBID 與 QID 同時缺失仍可建檔（虛構新出道團體）
- 預期 verdict：PASS；實跑 verdict：PASS；一致 ✅
- 預期觸發規則（v3）：['—']
- 實跑觸發規則（v3，基礎編號）：['—']
- 規則集合：一致 ✅
### FX-06 非法 UUID：版本非 v4（第 3 組首字非 4）
- 預期 verdict：FAIL；實跑 verdict：FAIL；一致 ✅
- 預期觸發規則（v3）：['R-uuid-v4']
- 實跑觸發規則（v3，基礎編號）：['R-uuid-v4']
- 規則集合：一致 ✅
- 備註：預期 FAIL 的負向測試，實跑亦 FAIL，verdict 一致。
### FX-07 重複 uuid：兩筆不同 artist_id 共用同一 uuid
- 預期 verdict：FAIL；實跑 verdict：FAIL；一致 ✅
- 預期觸發規則（v3）：['R-uuid-artist-id-1to1', 'R-uuid-unique']
- 實跑觸發規則（v3，基礎編號）：['R-uuid-artist-id-1to1', 'R-uuid-unique']
- 規則集合：一致 ✅
- 備註：預期 FAIL 的負向測試，實跑亦 FAIL，verdict 一致。
### FX-08 member_of 填入未登錄的 slug（類型錯誤＋懸空參照）
- 預期 verdict：FAIL；實跑 verdict：FAIL；一致 ✅
- 預期觸發規則（v3）：['R-assoc-target-exists', 'R-assoc-uses-uuid']
- 實跑觸發規則（v3，基礎編號）：['R-assoc-target-exists', 'R-assoc-uses-uuid']
- 規則集合：一致 ✅
- 備註：預期 FAIL 的負向測試，實跑亦 FAIL，verdict 一致。
### FX-09 日期格式錯誤：date_of_birth 非 ISO 日曆日期
- 預期 verdict：FAIL；實跑 verdict：FAIL；一致 ✅
- 預期觸發規則（v3）：['R-date-valid']
- 實跑觸發規則（v3，基礎編號）：['R-date-valid']
- 規則集合：一致 ✅
- 備註：預期 FAIL 的負向測試，實跑亦 FAIL，verdict 一致。
### FX-10 members 填 slug 且與 member_of 不一致（v3：三重違規）
- 預期 verdict：FAIL；實跑 verdict：FAIL；一致 ✅
- 預期觸發規則（v3）：['R-assoc-target-exists', 'R-assoc-uses-uuid', 'R-members-bidirectional']
- 實跑觸發規則（v3，基礎編號）：['R-assoc-target-exists', 'R-assoc-uses-uuid', 'R-members-bidirectional']
- 規則集合：一致 ✅
- 備註：預期 FAIL 的負向測試，實跑亦 FAIL，verdict 一致。
### FX-11 members 內 uuid 未登錄（懸空參照）
- 預期 verdict：FAIL；實跑 verdict：FAIL；一致 ✅
- 預期觸發規則（v3）：['R-assoc-target-exists']
- 實跑觸發規則（v3，基礎編號）：['R-assoc-target-exists']
- 規則集合：一致 ✅
- 備註：預期 FAIL 的負向測試，實跑亦 FAIL，verdict 一致。
### FX-12 Event.artist_ids 誤用 MBID 而非藝人 uuid
- 預期 verdict：FAIL；實跑 verdict：FAIL；一致 ✅
- 預期觸發規則（v3）：['R-event-artist-ids-uses-uuid']
- 實跑觸發規則（v3，基礎編號）：['R-event-artist-ids-uses-uuid']
- 規則集合：一致 ✅
- 備註：預期 FAIL 的負向測試，實跑亦 FAIL，verdict 一致。
### FX-13 redirects 自我指向（重定向迴圈）
- 預期 verdict：FAIL；實跑 verdict：FAIL；一致 ✅
- 預期觸發規則（v3）：['R-merge', 'R-merge-previous-ids-complete', 'R-redirect-chain-terminates', 'R-redirect-no-self-loop']
- 實跑觸發規則（v3，基礎編號）：['R-merge', 'R-merge-previous-ids-complete', 'R-redirect-chain-terminates', 'R-redirect-no-self-loop']
- 規則集合：一致 ✅
- 備註：預期 FAIL 的負向測試，實跑亦 FAIL，verdict 一致。
### FX-14 外部 ID 用空字串而非 null
- 預期 verdict：FAIL；實跑 verdict：FAIL；一致 ✅
- 預期觸發規則（v3）：['R-mbid-format', 'R-no-empty-string']
- 實跑觸發規則（v3，基礎編號）：['R-mbid-format', 'R-no-empty-string']
- 規則集合：一致 ✅
- 備註：預期 FAIL 的負向測試，實跑亦 FAIL，verdict 一致。
### FX-15 關聯欄位填入 artist_id slug 即 FAIL（v3：關聯須填 uuid）
- 預期 verdict：FAIL；實跑 verdict：FAIL；一致 ✅
- 預期觸發規則（v3）：['R-assoc-target-exists', 'R-assoc-uses-uuid', 'R-members-bidirectional']
- 實跑觸發規則（v3，基礎編號）：['R-assoc-target-exists', 'R-assoc-uses-uuid', 'R-members-bidirectional']
- 規則集合：一致 ✅
- 備註：預期 FAIL 的負向測試，實跑亦 FAIL，verdict 一致。
### FX-16 關聯欄位填入已登錄的 uuid 且雙向一致（v3 正確寫法）
- 預期 verdict：PASS；實跑 verdict：PASS；一致 ✅
- 預期觸發規則（v3）：['—']
- 實跑觸發規則（v3，基礎編號）：['—']
- 規則集合：一致 ✅

新版夾具 verdict＋規則一致：16/16 案。

## 2. 舊版夾具回歸（prototype/fixtures/fixtures.json，14 案，唯讀）
比對對象為預期 verdict（PASS／FAIL）；expected_failed_rules 為 v2 編號，僅作對照，不作字面比對。

### FX-01 同名兩人（虛構）
- 預期 verdict：PASS；實跑 verdict：PASS；一致 ✅
- 預期觸發規則（v2 編號，夾具原文）：['—']
- 實跑觸發規則（v3，基礎編號）：['—']
### FX-02 改名（虛構團體改名，artist_id 不變）
- 預期 verdict：PASS；實跑 verdict：PASS；一致 ✅
- 預期觸發規則（v2 編號，夾具原文）：['—']
- 實跑觸發規則（v3，基礎編號）：['—']
### FX-03 合併未處理：兩筆 active 紀錄共用同一 MBID
- 預期 verdict：FAIL；實跑 verdict：FAIL；一致 ✅
- 預期觸發規則（v2 編號，夾具原文）：['R-mbid-unique']
- 實跑觸發規則（v3，基礎編號）：['R-mbid-unique']
- 備註：預期 FAIL 的負向測試，實跑亦 FAIL，verdict 一致。
### FX-04 合併已處理：被合併筆標 merged、MBID 移入 previous_ids、redirects 指回主筆
- 預期 verdict：PASS；實跑 verdict：PASS；一致 ✅
- 預期觸發規則（v2 編號，夾具原文）：['—']
- 實跑觸發規則（v3，基礎編號）：['—']
### FX-05 MBID 與 QID 同時缺失仍可建檔（虛構新出道團體）
- 預期 verdict：PASS；實跑 verdict：PASS；一致 ✅
- 預期觸發規則（v2 編號，夾具原文）：['—']
- 實跑觸發規則（v3，基礎編號）：['—']
### FX-06 非法 UUID：版本非 v4（第 3 組首字非 4）
- 預期 verdict：FAIL；實跑 verdict：FAIL；一致 ✅
- 預期觸發規則（v2 編號，夾具原文）：['R-uuid-v4']
- 實跑觸發規則（v3，基礎編號）：['R-uuid-v4']
- 備註：預期 FAIL 的負向測試，實跑亦 FAIL，verdict 一致。
### FX-07 重複 uuid：兩筆不同 artist_id 共用同一 uuid
- 預期 verdict：FAIL；實跑 verdict：FAIL；一致 ✅
- 預期觸發規則（v2 編號，夾具原文）：['R-uuid-artist-id-1to1', 'R-uuid-unique']
- 實跑觸發規則（v3，基礎編號）：['R-uuid-artist-id-1to1', 'R-uuid-unique']
- 備註：預期 FAIL 的負向測試，實跑亦 FAIL，verdict 一致。
### FX-08 member_of 指向不存在的 artist_id
- 預期 verdict：FAIL；實跑 verdict：FAIL；一致 ✅
- 預期觸發規則（v2 編號，夾具原文）：['R-assoc-target-exists']
- 實跑觸發規則（v3，基礎編號）：['R-assoc-target-exists', 'R-assoc-uses-uuid']
- 備註：預期 FAIL 的負向測試，實跑亦 FAIL，verdict 一致。
### FX-09 日期格式錯誤：date_of_birth 非 ISO 日曆日期
- 預期 verdict：FAIL；實跑 verdict：FAIL；一致 ✅
- 預期觸發規則（v2 編號，夾具原文）：['R-date-valid']
- 實跑觸發規則（v3，基礎編號）：['R-date-valid']
- 備註：預期 FAIL 的負向測試，實跑亦 FAIL，verdict 一致。
### FX-10 members 與 member_of 不一致（單向關聯）
- 預期 verdict：FAIL；實跑 verdict：FAIL；一致 ✅
- 預期觸發規則（v2 編號，夾具原文）：['R-members-bidirectional']
- 實跑觸發規則（v3，基礎編號）：['R-assoc-target-exists', 'R-assoc-uses-uuid', 'R-members-bidirectional']
- 備註：預期 FAIL 的負向測試，實跑亦 FAIL，verdict 一致。
### FX-11 關聯欄位誤用 uuid 而非 artist_id slug
- 預期 verdict：FAIL；實跑 verdict：FAIL；一致 ✅
- 預期觸發規則（v2 編號，夾具原文）：['R-assoc-target-exists', 'R-assoc-uses-artist-id']
- 實跑觸發規則（v3，基礎編號）：['R-assoc-target-exists']
- 備註：預期 FAIL 的負向測試，實跑亦 FAIL，verdict 一致。
### FX-12 Event.artist_ids 誤用 MBID 而非 artist_id slug
- 預期 verdict：FAIL；實跑 verdict：FAIL；一致 ✅
- 預期觸發規則（v2 編號，夾具原文）：['R-event-artist-ids-uses-artist-id']
- 實跑觸發規則（v3，基礎編號）：['R-event-artist-ids-uses-uuid']
- 備註：預期 FAIL 的負向測試，實跑亦 FAIL，verdict 一致。
### FX-13 redirects 自我指向（重定向迴圈）
- 預期 verdict：FAIL；實跑 verdict：FAIL；一致 ✅
- 預期觸發規則（v2 編號，夾具原文）：['R-redirect-no-self-loop']
- 實跑觸發規則（v3，基礎編號）：['R-merge', 'R-merge-previous-ids-complete', 'R-redirect-chain-terminates', 'R-redirect-no-self-loop']
- 備註：預期 FAIL 的負向測試，實跑亦 FAIL，verdict 一致。
### FX-14 外部 ID 用空字串而非 null
- 預期 verdict：FAIL；實跑 verdict：FAIL；一致 ✅
- 預期觸發規則（v2 編號，夾具原文）：['R-no-empty-string']
- 實跑觸發規則（v3，基礎編號）：['R-mbid-format', 'R-no-empty-string']
- 備註：預期 FAIL 的負向測試，實跑亦 FAIL，verdict 一致。

舊版夾具 verdict 一致：14/14 案。

## 總結
- 舊版凍結檢查：通過 ✅
- 新版 dataset 同一性：通過 ✅
- 新版夾具（verdict＋規則）：16/16 案一致
- 舊版夾具回歸（verdict）：14/14 案一致
- 總判定：全部通過 ✅

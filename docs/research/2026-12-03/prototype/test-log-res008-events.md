# CHASING-RES-008-W1 任務 4 驗證執行輸出

執行時間（UTC）：以檔案寫入時間為準；本腳本只做離線靜態檢查（Layer 1），不呼叫任何外部 API。

## 1. events-v2.json（Event＋Session UUID 分層隔離原型，16 筆 Event、20 個 Session）
共 385 項檢查，通過 385 項，失敗 0 項。

## 2. 覆蓋清單（逐項核對）
- 多場次：evt-ive-concert-seoul-20261206 下掛 2 個 Session（午場／晚場），event_uuid 繼承 v1 午場筆。
- 延期：evt-ive-fan-concert-20261213 的 Session 為 postponed，previous_dates 保留 2026-12-06，history 附 postponed（old／new date）。
- 取消：Event 層 evt-ive-showcase-20261208（cancelled，全 Session 取消）；Session 層 evt-ive-fansign-seoul-20261221 下午場取消、上午場照常、Event 仍 active。
- 拆分：evt-ive-fanmeeting-seoul-20261222 原 Session（split）拆為 2 個 Session，split_into／split_from 互相指回，共享來源 starship-notice:888；另有 v1 拆分兄弟 E03／E04（共享 starship-notice:777）。
- 合併：evt-ive-m-countdown-20261204-dup（Event＋Session 皆 merged），舊 event_uuid／session_uuid 保留，redirects 指回 E01；E02 併入 v1 晚場筆，舊 event_uuid 留 previous_ids。
- 去重：evt-ive-musicbank-20261218 同一來源 berriz-calendar:2001 重複 intake合併為一筆 Session（history deduped）；E01 兩來源合併為同一場次。
- 改名：E01 previous_titles=[M! Countdown]，history renamed，event_uuid 不變。
- 收藏相容：favorites_compat 5 筆——preserved 1、preserved_via_redirect 2、preserved_via_previous_ids 1、UNKNOWN 1（ive-gda-0110，不得猜測）。

## 總結
- 總判定：全部通過 ✅

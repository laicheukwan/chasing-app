# CHASING-RES-008 完整原型回歸測試日誌（任務 7，協調員執行）

- 執行日期：2026-12-04（UTC）
- 執行者：RES-008 協調員（InstaBox）
- 執行方式：全部離線靜態檢查（Layer 1），不呼叫任何外部 API
- 基線：research/data-sources HEAD e8edd4203a7565a552e758d0e1191840b1db66d9

## 1. validate-res007.py（RES-007 舊有原型回歸）

- artists-v3.json：257/257 通過，0 失敗
- events-v1.json：333/333 通過，0 失敗
- 既有 14 個身份夾具（fixtures.json）：14/14 verdict 一致（PASS 4／FAIL 10，負向 FAIL 計為通過）
- 補充活動夾具（fixtures-events-res007.json，13 案）：13/13 verdict 一致
- 退出碼 0

## 2. validate-res008-fx11.py（任務 1 新版夾具）

- 舊版夾具凍結檢查：fixtures.json SHA-256 83e028e2…cd84cb，與 R07-04 §7.1 實測值一致，未修改
- 新版 dataset 同一性：FX-01～FX-14 與舊版逐字相同 14/14，新增 FX-15、FX-16
- 新版夾具（fixtures-v2.json，16 案）：verdict＋規則字面比對 16/16 一致（PASS 5／FAIL 11）
- 舊版夾具回歸：14/14 verdict 一致
- 退出碼 0

## 3. validate-res008-events.py（任務 4 Event＋Session 原型）

- events-v2.json（16 筆 Event、20 個 Session）：385/385 項檢查通過，0 失敗
- 覆蓋逐項核對：多場次、延期、取消（Event 層／Session 層）、拆分、合併、去重、改名、收藏相容（preserved 1、via_redirect 2、via_previous_ids 1、UNKNOWN 1）
- 退出碼 0

## 4. validate-res008-artists.py（任務 2 Artist Registry v4）

- 238/238 通過，0 失敗（v3 繼承 50 項、格式 9 項、證據交叉核對 88 項、關聯一致性 25 項、分層驗證一致性 66 項）
- Layer 統計：Layer 1 三團皆 100% VERIFIED；Layer 2 IVE 16／12、aespa 10／10、TWICE 19／21（VERIFIED／UNVERIFIED）；Layer 3 三團主平台各 VERIFIED 1
- 退出碼 0

## 5. validate_artists.py（RES-005 原型，116 項）

- 116/116 通過，0 失敗
- 退出碼 0

## 6. 建構可重現性（重跑建構腳本，比對 blob SHA）

| 建構腳本 | 重跑前 blob SHA | 重跑後 blob SHA | 退出碼 | 判定 |
|---|---|---|---|---|
| build_artists_v4.py | 7299f9f9…7890 | 7299f9f9…7890 | 0 | 位元組一致 |
| build_events_v2.py | 29410046…55b9b | 29410046…55b9b | 0 | 位元組一致 |
| build_fixtures_v2.py | 4525e7e3…eda18dc3 | 4525e7e3…eda18dc3 | 0 | 位元組一致 |

## 總結

| 套件 | 檢查數 | 通過 | 失敗 | 退出碼 |
|---|---|---|---|---|
| validate-res007.py | 257＋333＋14＋13＝617 | 617 | 0 | 0 |
| validate-res008-fx11.py | 16＋14＝30 | 30 | 0 | 0 |
| validate-res008-events.py | 385 | 385 | 0 | 0 |
| validate-res008-artists.py | 238 | 238 | 0 | 0 |
| validate_artists.py（RES-005） | 116 | 116 | 0 | 0 |
| 建構可重現性 | 3 | 3 | 0 | 0 |
| **合計** | **1389** | **1389** | **0** | — |

總判定：全部通過。實作缺陷 0 件。

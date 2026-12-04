# DATA-02 T01–T18 離線驗收矩陣

執行環境 Node v24.18.0；命令 node --require ./scripts/data02/no-network.cjs --test scripts/data02/pipeline.test.mjs。結果以最終執行紀錄及獨立審查為準。測試只針對新隔離管線，不對既有解析器、正式Actions、Git推送或外部服務作PASS聲明。

| ID | 離線覆蓋 | 狀態 | 外部部分 |
|---|---|---|---|
| T01 | 200空回應、人工UI欄位保留 | PASS | 真實來源NOT RUN |
| T02 | 403/429/500/timeout、無重試、拒絕後停止 | PASS | 真實網路NOT RUN |
| T03 | 200錯誤封套、無效events、非法日期 | PASS | 正式解析器NOT RUN |
| T04 | 單月成功/另一月失敗，degraded、保留partial、cursor不前進 | PASS | 月份API NOT RUN |
| T05 | 未配置/停用不呼叫transport | PASS | 真實Secrets NOT RUN |
| T06 | curated缺失/壞JSON/重複ID/非法日期；來源零呼叫、前版完整；pending亦阻擋 | PASS | 正式檔案未動 |
| T07 | 同slot及A-B-A非相鄰重跑冪等 | PASS | 真實Actions重跑NOT RUN |
| T08 | 跨藝人、跨日、時間、場館；exact-context理由與同ID衝突 | PASS | 跨語模糊合併未批准，不實作 |
| T09 | 增量後空回應仍保留舊auto及一致cursor | PASS | 真實X NOT RUN |
| T10 | generation/pending/publish/current各點故障；push rejection恢復不重抓 | PASS | Git adapter未接入；真push NOT RUN |
| T11 | 並行排斥；SIGKILL後保留前版且殘鎖fail-closed | PASS | 自動殘鎖恢復未實作 |
| T12 | 獨立watchdog在無run/過期時告警判定 | PASS（模型） | Healthchecks真實投遞NOT RUN |
| T13 | 告警失敗不重抓來源 | PASS（模型） | Email/服務故障NOT RUN |
| T14 | nested error、headers、URL、payload、cursor、已知canary不進snapshot；CLI generic error | PASS | 無真實憑證 |
| T15 | 失敗計額、超限停止、缺政策、損壞ledger、UTCoffset/午夜長run、clock倒退、特殊來源別名 | PASS | 正式限額未批准 |
| T16 | 336h窗口、manual不抵缺席、attempt去重、遲到/untrusted不冒充slot | PASS（模型） | 14日實際觀察NOT RUN |
| T17 | 閏日與未知時間原樣保留 | PASS | 未修改時區產品語義 |
| T18 | source_record/canonical/reason sidecar，UI事件不加artist_id | PASS | D11維持 |

初輪31項：25 PASS／6 FAIL。原因：測試auto與manual完全同情境，依exact-context應合併；修正fixture讓「保留獨立活動」案例具不同標題，未放寬合併斷言。此歷史保留，不宣稱第一次即通過。
後續獨立審查發現UTC分桶、非相鄰slot、秘密資料邊界、同ID情境、pending-curated順序等，均新增回歸並修正。最終完整紀錄另附版本化備份。

最終實作者53/53 PASS、0 FAIL、0 skipped；獨立代理另行53/53 PASS、0 FAIL、0 skipped。

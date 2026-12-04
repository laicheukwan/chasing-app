# DATA-02 隔離實作與接入關卡

D86–D91 依本輪使用者明示批准。研究基線 d36d0d1441baf99aa53b544a4b5446e718a5d960；正式參考 21fc59a255c227e25b87bcf6309c1b48e8a6d543。程式位於 scripts/data02/，未接入正式 fetch-events.mjs、UI、data 或 workflow。這是具體可執行的離線候選，不代表正式採集器缺陷已在線修復。

## 執行邊界

只使用受信任的注入 Mock adapter/transport/publisher，不讀環境憑證，沒有內建 HTTP 或 git push。offline:true 是受信任測試契約，不是防惡意程式的安全沙箱。測試預載 no-network.cjs 封鎖內建 HTTP/TCP/TLS/UDP/DNS/fetch 以防誤用，也不是 OS 層隔離。CLI 僅支援 --offline-fixture 絕對路徑；fixture 是受信任本機 JS，禁止來源及任意不可信外掛。不要以正式資料目錄作 store。

執行：node --require ./scripts/data02/no-network.cjs --test scripts/data02/pipeline.test.mjs

## P0 與來源結果

curated 讀取、JSON、必要欄位、真實日曆日期及重複ID全部在來源請求／pending恢復發布前核查；錯誤非零退出，既有CURRENT維持。curated與prepared快照摘要不同則停止恢復，交PM決定，不自行忽略更正。
固定七來源註冊表：x、ive-site、starship、youtube、instagram、berriz-notices、berriz-calendar。來源回傳標準化 events/cursor；200有效空為no-new，403/429/逾時/schema無效為failed，部分成功為degraded。未配置與停用不作成功率分母。request計數分attempted/succeeded/failed；對原始來源封套的解析adapter尚未接入，不能拿本原型測試宣稱正式HTML/API解析器已驗證。
錯誤只存白名單代碼，不保存原始訊息或headers。來源payload/cursor拒絕敏感欄位、敏感URL與已知秘密值；canary只用合成字串，無真實憑證。任意未識別PII並非本原型能自動證明安全，仍需來源欄位審核。

## 資料、游標與發布交易

不可變generation包含UI envelope、cache、游標、telemetry與provenance。摘要檔寫入並fsync，再記PENDING，呼叫以digest冪等的離線publisher，成功後原子rename CURRENT。CURRENT才是可見版本。publisher失敗不推進本機CURRENT或游標；保留PENDING，下次僅重送相同快照，不重抓來源。遠端已接受但本機崩潰時，publisher必須以digest識別既有發布；本輪Mock已覆蓋，正式Git adapter尚未建立與實測。

events與state沒有在正式平面路徑做跨檔原子替換：正式UI目前讀data/events.json、workflow只git add events/state，故接入須另批publisher把完整bundle及游標/provenance同一commit發布，並保證遠端拒絕不消耗cursor。不能直接把本原型代換正式工作流程。CURRENT store只服務離線測試，不是D11正式資料庫契約。

LOCK以wx排斥並行；不自動刪過期鎖。exception會清理鎖；SIGKILL後殘留鎖會STORE_BUSY並保留前版，已有真實子程序SIGKILL測試。恢復需人工確認持有者已不存在、完整性核對及批准後處理鎖；自動跨主機／網路磁碟鎖恢復NOT IMPLEMENTED。fsync支援以本機檔案系統為限。

## 保留、去重與來源追溯

增量cache按來源及原始ID upsert，空／失敗回應不刪前版活動，cursor只在該來源全部成功時前進；partial可保留成功候選但不前進cursor。來源停用也保留歷史cache，避免未批准的批次刪除。TTL、撤回、刪除權利、來源停用後展示政策列待決策，未擅自實作。
同ID若藝人／日期／時間／地點／platform衝突則停止，包含跨run cache檢查；模糊相鄰日與跨藝人合併已排除。僅同藝人、同日、同完整標題與相同活動情境可exact-context合併，人工優先。其他相似標題保留為獨立活動，人工審核；不宣稱解決跨語辨識。sidecar保存source_id、source_record_id、canonical_id、reason、observed_at與parser_version；UI event不加入正式artist_id/Session UUID。來源原始URL、原始文字完整存取權及永久保存仍須另審。

## Berriz 預算原型

正式數值未批准，沒有預設許可額度。測試自行傳入perRun/perDay，缺失／損壞政策不能呼叫transport。依每次請求時間轉UTC日分桶，日界中途切換亦按實際日計額；時鐘倒退停止。先持久化計額，再呼叫Mock；403/429/逾時同樣扣額，不退還。列表、每則詳情與每月日曆各算一次；來源級預算分開，不以候選數當請求數。每run限額跨午夜不重置。
超限停止來源呼叫；403/429後亦停止後續呼叫；同descriptor再次請求拒絕，不自動重試，不換端點／憑證／IP。clock與descriptor由受信任adapter提供，正式實作須綁定受控時鐘及唯一請求規格，不能由外部輸入變更來源身份。
正式啟用前還須批准兩來源各自每run／每日額度、共享總額、日界、時鐘可信度、Ledger持久位置及人手請求是否納入。同一持久store內並行計額已覆蓋；多個store不共享額度，禁止多instance上線直到有單一權威ledger方案。

## Healthchecks、14日監控與免費額度設計

僅設計及純函數離線模型，未配置帳號、心跳、排程或寄送告警。候選Healthchecks Hobbyist為20 checks、每check100 log entries（官方 https://healthchecks.io/pricing/）；每小時14日336條，start+success則672條，故100條服務歷史不足14日，須每日歸檔完整證據，不能用服務短期留存代替。
來源：https://healthchecks.io/docs/ 說明missing ping的dead-man告警；實際方案/額度於啟用前再查，無付費或多帳號規避。先選一個end-to-end成功心跳與獨立管理者接收通道；若分開來源check仍須核對免費上限及通知權限，心跳URL作秘密，不公開日誌。不得用來源監測名義直接請求Berriz。

14日觀察窗從批准T0起連續336h，UTC hourly slots，grace候選60min、正式SLO待批。只有可信slot、schedule event且截止前完成能填補該slot；manual與同slot多attempt不增加成功數；缺席標missing-unattributed而非dropped。無可信scheduled_for時不得宣稱精確延遲。獨立watchdog在workflow完全沒有運行時仍應告警；模型驗證不等於實際服務可達／通知送達。
告警通道失敗只記delivery-failed，不重跑採集。不自動啟動外部dispatch、不多重cron。14日每日歸檔完整run與source狀態、last_success、請求計數、缺席slot及告警投遞；外部服務實測全NOT RUN。

GitHub公開repo標準runner可免費計算，storage/runner/repo可見性仍須啟用前核實，參考 https://docs.github.com/en/billing/concepts/product-billing/github-actions 。Cloudflare Free候選100000 requests/day、CPU10ms，參考 https://developers.cloudflare.com/workers/platform/pricing/ ；本輪不建立Worker。UptimeRobot Free不承諾heartbeat。YouTube預設search.list每日100次、其餘10000 units/day是DATA-01查得文件現況，啟用前以 https://developers.google.com/youtube/data/determine_quota_cost 及專案實際quota再核。X/Apify不啟用、不付費。

## 待批准語義與接入前關卡

1. 正式限額、共享ledger與計時權威；本輪測試額度不得上線。
2. 活動TTL、撤回及來源停用後的展示，未知值一律保留、不自動刪除。
3. 模糊合併與ID情境更正的人工決策流程；不改D11。
4. 正式解析adapter、Git同commit發布及恢復協定、既有資料初始化與回滾。
5. Healthchecks帳號責任／接收人、T0/grace與來源SLO；正式排程變更另審。
6. 本輪只允許隔離Mock，不因審查通過自動批准推送、接入或部署。

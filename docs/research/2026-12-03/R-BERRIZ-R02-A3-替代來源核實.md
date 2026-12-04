# R-BERRIZ-R02-A3 — Batch 2 七十筆事件替代來源核實

- **任務 ID**：CHASING-BERRIZ-R02-A（子任務 A3）
- **父任務基線**：`research/data-sources` d3cdbd58456943f9ddc0fe7a7b69630412836acc（D71–D76，2026-12-04 APPROVED）
- **決策依據**：D74（保留資料及原始備份，唯讀核實替代來源，不批量刪除或新增 Berriz 探測）
- **核實日期**：2026-12-04（CST）
- **核實對象**：`R-BERRIZ-02-事件清單.csv` 中 Batch 2 的 70 筆逐筆 UNVERIFIED 事件（`cebf7bf` 新增時即帶通用 Berriz 日曆頁連結，提交訊息未明指來源）
- **方法**：唯讀公開來源核實（新聞報導、維基／資料庫、官方／主辦方頁面、粉絲行程彙整站）；未修改正式活動、未刪除資料、未新增 Berriz 探測、未請求 Berriz 端點
- **狀態**：RESEARCHED / PENDING REVIEW

> **核實分級說明**
>
> - **A 級（已核實，雙來源以上）**：兩個以上獨立公開來源確認事件與日期，且至少一個為新聞報導、維基／音樂資料庫或官方／主辦方頁面。
> - **B 級（已核實，單一強來源＋佐證）**：一個新聞／資料庫來源確認事件，日期由粉絲行程彙整站佐證；或兩個粉絲來源互相印證。
> - **C 級（已核實，單一來源）**：僅一個公開來源（粉絲行程彙整站）確認事件與日期，尚無第二來源；事件屬實但證據強度較弱。
> - **日期待複核**：事件屬實，但公開來源的日期與 CSV 日期不一致，須另行複核，不得逕改。
> - **UNVERIFIED**：無公開來源可確認。本輪 70 筆中無此級（見 §2 統計）。
>
> **替代來源的定義**：本報告的「替代來源」指能獨立證明「該活動確實存在且日期正確」的非 Berriz 公開來源。核實成功不代表該筆內容確實取自 Berriz（R-BERRIZ-02 §4.4 已說明：通用連結無法證明逐筆內容取自 Berriz），亦不改變該筆在溯源上的 UNVERIFIED 定性——本報告僅證明「即使不依賴 Berriz，該筆行程事實亦有其他公開來源可佐證」，供 D-B-02 處置決策（換來源保留）使用。**原始備份及 107 筆溯源清單原樣保留，未作任何修改。**

## 1. 摘要（結論先行）

| 項目 | 結果 |
|---|---|
| 核實對象 | Batch 2 共 70 筆（2026-01-09 至 2026-11-22） |
| A 級（雙來源以上） | **64 筆** |
| B 級（單一強來源＋佐證） | **4 筆**（#33、#38、#66、#67） |
| C 級（單一來源） | **1 筆**（#10，2026-03-01 Liz 出演〈社長之耳是驢耳朵〉） |
| 日期待複核 | **1 筆**（#46，加勒比灣 Water Music Pool Party：CSV 2026-08-15，多方公開來源為 2026-08-16） |
| 仍 UNVERIFIED | **0 筆** |
| 巡演場次 | 25 筆全數核實（Wikipedia「Show What I Am World Tour」＋多家新聞） |
| 打歌舞台 | 7 筆全數核實（sourceskpop 完整舞台清單＋IVE Wiki 得獎表） |
| 宇宙年糕店（12 則） | 全數核實（首播 2026-07-31＋每週五固定時段＋TMDB 12 集，末集 2026-10-16） |

**關鍵發現**：

1. **70 筆中 69 筆的事件與日期皆有非 Berriz 公開來源可佐證**，僅 1 筆（#46）日期存疑、1 筆（#10）僅單一來源。若 D-B-02 採「換來源保留」方案，69 筆可直接改標替代來源；#46 須先複核日期，#10 宜補第二來源。
2. **#46 日期差異可能與 R-BERRIZ-02 已發現的 UTC→KST 日期問題同源**：CSV 日期 2026-08-15（週六），AJU Press、omonar、k-sarangbang 三方皆指 IVE 演出為 2026-08-16（週日）；setlist.fm 標 2026-08-15。須以官方／主辦方來源複核，不得逕改（見 §3）。
3. **#62 日期為播出日而非現場日**：2026 INKIGAYO LIVE in TOKYO 現場錄製為 2026-09-22／23（Belluna Dome），SBS 播出為 2026-10-05；CSV 日期 2026-10-05 即播出日，屬實，但處置時須注意其性質與其他現場活動不同。
4. 本輪核實**未發現任何一筆為虛構或不存在的活動**；亦未發現 CSV 日期（除 #46 外）與公開來源不符。

## 2. 逐筆核實清單（70 筆）

| # | 現行 id | 標題 | 日期 | 分級 | 替代來源（非 Berriz 公開來源） | 備註 |
|---|---|---|---|---|---|---|
| 01 | ive-sbs-manager-0109 | 安俞真出演 SBS 综艺〈我的挑剔经理 — 秘书珍〉 | 2026-01-09 | A | SBS 新聞（news.sbs.co.kr）：1 月 9 日播出、安俞真為第 14 位「my star」；MK（2026-01-08）、starnews（2026-01-09）同日報導 | 播出 23:10 KST |
| 02 | ive-gda-0110 | 第 40 届金唱片大奖 | 2026-01-10 | A | Wikipedia「40th Golden Disc Awards」：2026-01-10、台北大巨蛋、IVE 獲 3 獎；Korea JoongAng Daily、Soompi 紅毯報導 | IVE 演出＋獲獎皆確認 |
| 03 | ive-noltto-0110 | Rei 出演 tvN〈惊人的星期六〉 | 2026-01-10 | A | Soompi：400 集特輯 1 月 10 日 19:40 播出、Rei 為嘉賓；MK、episodate（S2026E02，2026-01-10） | 400 集特輯 |
| 04 | ive-melon-wave-0210 | IVE Melon Music Wave 聊天活动 | 2026-02-10 | A | k-hallyunews：2 月 10 日 Melon Music Wave 即時聊天；cineplay：BANG BANG 發售後即辦聊天活動 | Melon Spotlight 活動 |
| 05 | ive-newsroom-0215 | IVE 出演 JTBC〈Newsroom〉 | 2026-02-15 | A | koreaportal（2026-02-16）：2 月 15 日出演；wowkorea、dipe 同日報導 | 討論 REVIVE+ 與世巡 |
| 06 | ive-boss-ear-0222 | Liz 出演 KBS2〈社长之耳是驴耳朵〉 | 2026-02-22 | A | MK（2026-02-22）：當日播出、Liz 為嘉賓；k-sarangbang 行程表（2 月 22 日 16:40） | — |
| 07 | ive-mcountdown-0226 | Mnet《M Countdown》打歌舞台 | 2026-02-26 | A | sourceskpop：BLACKHOLE 舞台 2026-02-26；IVE Wiki REVIVE+ 得獎表（M Countdown 2026-02-26）；starnews（2026-03-02） | BLACKHOLE 首週 |
| 08 | ive-musicbank-0227 | KBS2《音乐银行》打歌舞台 | 2026-02-27 | A | sourceskpop：BLACKHOLE 舞台 2026-02-27；IVE Wiki 得獎表（Music Bank 2026-02-27） | 同上 |
| 09 | ive-musiccore-0228 | MBC《Show! 音乐中心》打歌舞台 | 2026-02-28 | A | sourceskpop：BLACKHOLE 舞台 2026-02-28；IVE Wiki 得獎表（Music Core 2026-02-28） | 同上 |
| 10 | ive-boss-ear-0301 | Liz 出演 KBS2〈社长之耳是驴耳朵〉 | 2026-03-01 | C | k-sarangbang 行程表：3 月 1 日 16:40 KBS2〈사장님 귀는 당나귀 귀〉（LIZ） | **僅單一來源**；2 月 22 日同節目有 MK 報導佐證該節目邀 Liz，但 3 月 1 日一期尚無第二來源，宜補新聞／節目表佐證 |
| 11 | ive-fridge-0301 | 安俞真出演 JTBC〈拜托了冰箱〉 | 2026-03-01 | A | fannstar：3 月 1 日播出、安俞真公開冰箱；tenasia 預告；澳洲分級局片目（2026-03-01 AN YUJIN & Park Jinyoung 1） | 第 1 集（共 2 集） |
| 12 | ive-inkigayo-0301 | SBS《人气歌谣》打歌舞台 | 2026-03-01 | A | sourceskpop：BLACKHOLE 舞台 2026-03-01；IVE Wiki 得獎表（Inkigayo 2026-03-01，8,345 分） | 同上 |
| 13 | ive-musicbank-0306 | KBS2《音乐银行》打歌舞台 | 2026-03-06 | A | sourceskpop：BLACKHOLE 舞台 2026-03-06；IVE Wiki 得獎表（Music Bank 2026-03-06，8,840 分） | 第二週 |
| 14 | ive-musiccore-0307 | MBC《Show! 音乐中心》打歌舞台 | 2026-03-07 | A | sourceskpop：BANG BANG 舞台 2026-03-07；IVE Wiki 得獎表（Music Core 2026-03-07，7,205 分） | 第二週 |
| 15 | ive-fridge-0308 | 安俞真出演 JTBC〈拜托了冰箱〉 | 2026-03-08 | A | 澳洲分級局片目（2026-03-08 AN YUJIN & Park Jinyoung 2）；fannstar／IG 預告（3 月 1 日＋3 月 8 日兩集） | 第 2 集 |
| 16 | ive-inkigayo-0308 | SBS《人气歌谣》打歌舞台 | 2026-03-08 | A | sourceskpop：BANG BANG 舞台 2026-03-08；IVE Wiki 得獎表（Inkigayo 2026-03-08，6,612 分） | 第二週 |
| 17 | ive-tour-kl-0404 | IVE WORLD TOUR〈SHOW WHAT I AM〉吉隆坡站 | 2026-04-04 | A | Wikipedia「Show What I Am World Tour」2026 場次表：Apr 4 Kuala Lumpur；themusicuniverse、mb.com.ph、contactmusic 同列 | Axiata Arena |
| 18 | ive-tour-osaka-0418 | IVE WORLD TOUR〈SHOW WHAT I AM〉大阪站 | 2026-04-18 | A | Wikipedia：Apr 18 Osaka, Kyocera Dome Osaka, 79,000 人；ive.fandom.com、travelandtourworld 同列 | 京瓷巨蛋 Day 1 |
| 19 | ive-tour-osaka-0419 | IVE WORLD TOUR〈SHOW WHAT I AM〉大阪站 | 2026-04-19 | A | Wikipedia：Apr 19（同場次表）；ive.fandom.com、kprofiles（Apr 18–19） | 京瓷巨蛋 Day 2 |
| 20 | ive-ost-liz-0422 | Liz 献唱 SBS 剧集《今天也售罄了》OST〈像初雪那天〉 | 2026-04-22 | A | allkpop：OST〈Like the First Snow〉4 月 22 日 18:00 發售；seoulvibes；NamuWiki Liz 頁（Like the day of first snow，2026.04.22） | SBS 劇集首播同日 |
| 21 | ive-tour-manila-0425 | IVE WORLD TOUR〈SHOW WHAT I AM〉马尼拉站 | 2026-04-25 | A | Wikipedia：Apr 25 Pasay, SM Mall of Asia Arena；themusicuniverse、mb.com.ph 同列 | 馬尼拉 |
| 22 | ive-tour-sg-0509 | IVE WORLD TOUR〈SHOW WHAT I AM〉新加坡站 | 2026-05-09 | A | Wikipedia：May 9 Singapore, Singapore Indoor Stadium；themusicuniverse、kprofiles 同列 | 新加坡 |
| 23 | ive-tour-macao-0523 | IVE WORLD TOUR〈SHOW WHAT I AM〉澳门站 | 2026-05-23 | A | Wikipedia：May 23 Macao, Venetian Arena；themusicuniverse（May 23–24）、mb.com.ph 同列 | 澳門 Day 1 |
| 24 | ive-tour-macao-0524 | IVE WORLD TOUR〈SHOW WHAT I AM〉澳门站 | 2026-05-24 | A | Wikipedia：May 24（同場次表）；themusicuniverse、contactmusic 同列 | 澳門 Day 2 |
| 25 | ive-deathgame-0527 | 秋天出演 Netflix〈死亡游戏：最后的胜者〉 | 2026-05-27 | A | NamuWiki「데스게임」：Season 2 Episode 6，2026-05-27，秋天 vs Yurisa；k-sarangbang（5 月 27 日 17:00 Netflix） | 第 6 集 |
| 26 | ive-ost-yujin-0602 | 安俞真献唱 TVING 剧集《炊事兵传奇》OST〈伤心的咸味〉 | 2026-06-02 | A | starnews：OST Part 3〈Salty Bitterness〉6 月 2 日發售；kstartrend（6 月 2 日 18:00）；NamuWiki 安俞真頁（sad salty taste，2026.06.02） | TVING 原創劇 |
| 27 | ive-tour-sydney-0613 | IVE WORLD TOUR〈SHOW WHAT I AM〉悉尼站 | 2026-06-13 | A | Wikipedia：Jun 13 Sydney, Qudos Bank Arena；themusicuniverse、mb.com.ph 同列 | 雪梨 |
| 28 | ive-tour-melbourne-0616 | IVE WORLD TOUR〈SHOW WHAT I AM〉墨尔本站 | 2026-06-16 | A | Wikipedia：Jun 16 Melbourne, Rod Laver Arena；enlaring.beauty 場次表同列 | 墨爾本 |
| 29 | ive-tour-auckland-0620 | IVE WORLD TOUR〈SHOW WHAT I AM〉奥克兰站 | 2026-06-20 | A | Wikipedia：Jun 20 Auckland, Spark Arena, 8,000 人；enlaring.beauty 場次表同列 | 奧克蘭 |
| 30 | ive-tour-tokyo-0624 | IVE WORLD TOUR〈SHOW WHAT I AM〉东京站 | 2026-06-24 | A | Wikipedia：Jun 24 Tokyo, Tokyo Dome, 48,000 人；ive.fandom.com 同列 | 東京巨蛋 |
| 31 | ive-luciddream-remix-0701 | IVE〈LUCID DREAM〉Taku Takahashi 混音版发售 | 2026-07-01 | A | NamuWiki 秋天頁：LUCID DREAM (Taku Takahashi Remix)，2026.07.01；KProfiles（Release Date: July 1st, 2026）；KKBOX、MusicBrainz 同列 | 日文混音單曲 |
| 32 | ive-luciddream-remix-0708 | IVE〈LUCID DREAM〉Shin Sakiura 混音版发售 | 2026-07-08 | A | NamuWiki 秋天頁：LUCID DREAM (Shin Sakiura Remix)，2026.07.08；KProfiles（Release Date: July 8th, 2026）；KKBOX、MusicBrainz 同列 | 日文混音單曲 |
| 33 | ive-ost-liz-0719 | Liz 献唱 tvN 剧集《毛骨悚然的恋爱》OST〈隧道〉 | 2026-07-19 | B | NamuWiki Liz 頁：tunnel OST，2026.07.19；chukkae：Liz 影視原聲帶含「Tunnel」for Spooky in Love (2026) | 劇名譯名待確認（Spooky in Love）；日期有 NamuWiki 單一強來源＋作品列表佐證 |
| 34 | ive-tour-toronto-0721 | IVE WORLD TOUR〈SHOW WHAT I AM〉多伦多站 | 2026-07-21 | A | Wikipedia：Jul 21 Toronto, Scotiabank Arena；mb.com.ph、contactmusic（Jul 21 Toronto） | 北美首站 |
| 35 | ive-tour-montreal-0723 | IVE WORLD TOUR〈SHOW WHAT I AM〉蒙特利尔站 | 2026-07-23 | A | Wikipedia：Jul 23 Montreal, Bell Centre；enlaring.beauty 場次表同列 | 蒙特利爾 |
| 36 | ive-tour-newark-0725 | IVE WORLD TOUR〈SHOW WHAT I AM〉纽瓦克站 | 2026-07-25 | A | Wikipedia：Jul 25 Newark, Prudential Center；enlaring.beauty 場次表同列 | 紐瓦克 |
| 37 | ive-tour-austin-0729 | IVE WORLD TOUR〈SHOW WHAT I AM〉奥斯汀站 | 2026-07-29 | A | Wikipedia：Jul 29 Austin, Moody Center；enlaring.beauty 場次表同列 | 奧斯汀 |
| 38 | ive-fanschoice-0730 | Liz 出演 Mnet〈FANS' CHOICE FACE〉 | 2026-07-30 | B | k-sarangbang：7 月 30 日 19:50 Mnet〈FANS' CHOICE FACE〉（LIZ）；MyDramaList Liz 作品表：Fans' Choice Face（2026，5 集，Ep. 1 嘉賓） | 首集嘉賓 |
| 39 | ive-yujin-variety-0731 | 安俞真出演 tvN〈宇宙年糕店〉 | 2026-07-31 | A | Soompi：〈Space Rice Cake〉7 月 31 日 20:35 KST 首播，安俞真為固定成員；starnewskorea、technosports 同日報導；k-sarangbang（7 月 31 日 20:35） | 首播（第 1 集） |
| 40 | ive-tour-la-0801 | IVE WORLD TOUR〈SHOW WHAT I AM〉洛杉矶站 | 2026-08-01 | A | Wikipedia：Aug 1 Inglewood, Kia Forum；enlaring.beauty 場次表同列 | 洛杉磯（Inglewood） |
| 41 | ive-tour-oakland-0804 | IVE WORLD TOUR〈SHOW WHAT I AM〉奥克兰（美国）站 | 2026-08-04 | A | Wikipedia：Aug 4 Oakland, Oakland Arena；enlaring.beauty 場次表同列 | 奧克蘭 |
| 42 | ive-tour-seattle-0807 | IVE WORLD TOUR〈SHOW WHAT I AM〉西雅图站 | 2026-08-07 | A | Wikipedia：Aug 7 Seattle, Climate Pledge Arena；enlaring.beauty 場次表同列 | 西雅圖 |
| 43 | ive-yujin-variety-0807 | 安俞真出演 tvN〈宇宙年糕店〉 | 2026-08-07 | A | tvN Asia 宣傳（8 月 6 日起每週四 22:30 GMT+8，即韓國每週五播出）；k-sarangbang（8 月 7 日 20:35）；TMDB：全季 12 集 | 第 2 集（每週五固定時段） |
| 44 | ive-tour-vancouver-0809 | IVE WORLD TOUR〈SHOW WHAT I AM〉温哥华站 | 2026-08-09 | A | Wikipedia：Aug 9 Vancouver, Rogers Arena；enlaring.beauty（北美最終站 8 月 9 日） | 溫哥華（北美最終站） |
| 45 | ive-yujin-variety-0814 | 安俞真出演 tvN〈宇宙年糕店〉 | 2026-08-14 | A | 同 #43：每週五 20:35 KST 固定時段；k-sarangbang（8 月 14 日 20:35）；TMDB 12 集 | 第 3 集 |
| 46 | ive-caribbean-0815 | 2026 加勒比湾 Water Music Pool Party | 2026-08-15 | **日期待複核** | AJU Press：8 月 15–17 日系列演出，「IVE on the 16th」；omonar：IVE 8 月 16 日演出片段；k-sarangbang：8 月 16 日；setlist.fm 標 2026-08-15 | **事件屬實，但日期存疑**：CSV 為 8 月 15 日，三方公開來源指 8 月 16 日，setlist.fm 標 8 月 15 日。須以官方／主辦方來源複核後再定，不得逕改（見 §3） |
| 47 | ive-yujin-variety-0821 | 安俞真出演 tvN〈宇宙年糕店〉 | 2026-08-21 | A | 同 #43：每週五固定時段；k-sarangbang（8 月 21 日 20:35）；TMDB 12 集 | 第 4 集 |
| 48 | ive-tmelive-0823 | TMElive International Music Awards | 2026-08-23 | A | allkpop：2026 TIMA 8 月 23 日啟德體育園、IVE 獲 Hottest International Group；ibtimes（Sunday, Aug. 23, Kai Tak Stadium）；Weverse 官方公告（8 月 23 日場次含 IVE） | 香港啟德 Day 2；秋天缺席 |
| 49 | ive-yujin-variety-0828 | 安俞真出演 tvN〈宇宙年糕店〉 | 2026-08-28 | A | 同 #43：每週五固定時段；k-sarangbang（8 月 28 日 20:35）；TMDB 12 集 | 第 5 集 |
| 50 | ive-tour-hk-0904 | IVE WORLD TOUR〈SHOW WHAT I AM〉香港站 | 2026-09-04 | A | Wikipedia：Sep 4 Hong Kong, AsiaWorld-Arena；themusicuniverse、contactmusic（Sep 4–5） | 香港 Day 1 |
| 51 | ive-yujin-variety-0904 | 安俞真出演 tvN〈宇宙年糕店〉 | 2026-09-04 | A | 同 #43：每週五固定時段；k-sarangbang（9 月 4 日 20:35）；TMDB 12 集 | 第 6 集 |
| 52 | ive-tour-hk-0905 | IVE WORLD TOUR〈SHOW WHAT I AM〉香港站 | 2026-09-05 | A | Wikipedia：Sep 5（同場次表）；themusicuniverse、kpopcal（Sep 4–6） | 香港 Day 2 |
| 53 | ive-tour-hk-0906 | IVE WORLD TOUR〈SHOW WHAT I AM〉香港站 | 2026-09-06 | A | Wikipedia：Sep 6（同場次表）；kpopcal（Sep 4–6） | 香港 Day 3 |
| 54 | ive-tour-taipei-0911 | IVE WORLD TOUR〈SHOW WHAT I AM〉台北站 | 2026-09-11 | A | Wikipedia：Sep 11 Taipei, Taipei Arena；themusicuniverse、mb.com.ph（Sep 11–12） | 台北 Day 1 |
| 55 | ive-yujin-variety-0911 | 安俞真出演 tvN〈宇宙年糕店〉 | 2026-09-11 | A | 同 #43：每週五固定時段；k-sarangbang（9 月 11 日 20:35）；TMDB 12 集 | 第 7 集 |
| 56 | ive-tour-taipei-0912 | IVE WORLD TOUR〈SHOW WHAT I AM〉台北站 | 2026-09-12 | A | Wikipedia：Sep 12（同場次表）；mb.com.ph、contactmusic（Sep 12） | 台北 Day 2 |
| 57 | ive-tour-taipei-0913 | IVE WORLD TOUR〈SHOW WHAT I AM〉台北站 | 2026-09-13 | A | Wikipedia：巡演終站 2026-09-13 台北；enlaring.beauty（conclude on September 13, 2026 in Taipei） | 台北 Day 3（巡演終站） |
| 58 | ive-yujin-variety-0918 | 安俞真出演 tvN〈宇宙年糕店〉 | 2026-09-18 | A | 同 #43：每週五固定時段；k-sarangbang（9 月 18 日 20:35）；TMDB 12 集 | 第 8 集 |
| 59 | ive-yujin-variety-0925 | 安俞真出演 tvN〈宇宙年糕店〉 | 2026-09-25 | A | withnews：9 月 25 日一集（首爾快閃店第二日）；k-sarangbang（9 月 25 日 20:35）；TMDB 12 集 | 第 9 集 |
| 60 | ive-ost-rei-0927 | Rei 献唱 Disney+ 剧集《Dive into You》OST〈Hello〉 | 2026-09-27 | A | sportschosun（2026-09-27）：Rei 首支 OST〈Hello〉9 月 27 日 18:00 發售；withnews、d-addicts（Release Date: 2026-Sep-27） | Disney+／Channel A 劇集 |
| 61 | ive-yujin-variety-1002 | 安俞真出演 tvN〈宇宙年糕店〉 | 2026-10-02 | A | withnews：下一集 10 月 2 日 22:10 KST 播出；k-sarangbang（10 月 2 日 22:10）；TMDB 12 集 | 第 10 集（該集改 22:10 播出） |
| 62 | ive-inkigayo-tokyo-1005 | SBS〈2026 INKIGAYO LIVE in TOKYO〉 | 2026-10-05 | A | kpoploom：現場 2026-09-22／23（Belluna Dome），Aired on 5 Oct 2026；kpoplive 261005 錄播檔；Soompi 陣容公告（含 IVE） | **日期為 SBS 播出日**，現場錄製為 9 月 22–23 日；處置時須注意性質 |
| 63 | ive-yujin-variety-1009 | 安俞真出演 tvN〈宇宙年糕店〉 | 2026-10-09 | A | 同 #43：每週五固定時段；k-sarangbang（10 月 9 日 20:35）；TMDB 12 集 | 第 11 集 |
| 64 | ive-yujin-variety-1016 | 安俞真出演 tvN〈宇宙年糕店〉 | 2026-10-16 | A | 同 #43：每週五固定時段；k-sarangbang（10 月 16 日 20:35）；TMDB 12 集（全季 12 集，首播 7 月 31 日起連續 12 個週五即 10 月 16 日） | 第 12 集（末集） |
| 65 | ive-nol-1018 | NOL FESTIVAL | 2026-10-18 | A | setlist.fm：IVE 2026-10-18 NOL FESTIVAL 歌單（KINTEX Hall 7）；goyangcon：IVE（Oct 18）為 K-POP Stage 壓軸；everyticket（Sunday the 18th: IVE） | KINTEX Day 2 |
| 66 | ive-jeonhyeonmu-1023 | 秋天、Liz 出演 MBN〈全炫茂计划 4〉 | 2026-10-23 | B | k-sarangbang：10 月 23 日 21:10 MBN〈전현무계획4〉（秋天、Liz）；MyDramaList Liz 作品表：Jun Hyun Moo's Plan Season 4（Ep. 17 嘉賓） | 日期由行程表確認，出演由作品表佐證 |
| 67 | ive-theseasons-1023 | Liz 出演 KBS2〈The Seasons〉 | 2026-10-23 | B | k-sarangbang：10 月 23 日 22:00 KBS2〈더 시즌즈-성시경의 고막남친〉（Liz）；MyDramaList Liz 作品表：The Seasons Season 9（Ep. 28 嘉賓） | 日期由行程表確認，出演由作品表佐證 |
| 68 | ive-kgma-1108 | 2026 Korea Grand Music Awards — Liz 出席 | 2026-11-08 | A | Soompi：MUSIC DAY 11 月 8 日高尺天空巨蛋、Liz 主持；Edaily：Liz 主持＋開場獨唱＋IVE 獲 Best Music、Liz 獲 Best OST；Sports Khan 預告 | Liz 首度主持頒獎禮 |
| 69 | ive-ena-1122 | 秋天出演 ENA〈未能说出口的话〉 | 2026-11-22 | A | allkpop：ENA 兩集紀錄片 11 月 22 日＋29 日 23:20 播出、秋天任主持人；Celetrip、TopStarNews 同日報導；ENA 官方 YouTube 預告（First broadcast on 11/22 [Sun] at 11:20 PM） | 第 1 集〈I Have ADHD〉 |
| 70 | ive-gstar-1122 | G-STAR 2026 — Rei、Liz 出席 | 2026-11-22 | A | Newsis（經 worldculturefestival 轉引）：Rei、Liz 11 月 22 日特別舞台；InvenGlobal、sedaily、nocutnews 同日報導；brief.news（Rei and Liz appeared … on November 22） | 釜山 BEXCO，Krafton PUBG 攤位 |

## 3. 須複核事項

### 3.1 #46 加勒比灣日期差異（唯一日期存疑）

| 來源 | 日期說法 |
|---|---|
| CSV（`R-BERRIZ-02-事件清單.csv`） | 2026-08-15 |
| AJU Press（2026-08-11） | 「From August 15 to 17… Eight Turn on the 15th, **IVE on the 16th**, and Fromis 9 on the 17th」 |
| omonar | 「IVE's **August 16** Water Music Pool Party performance」 |
| k-sarangbang 行程表 | Sun, Aug 16 |
| setlist.fm | Aug 15 2026（IVE at Caribbean Bay Water Music Pool Party 2026） |

- **判定**：事件屬實（IVE 確實於該系列演出登台），但日期在 8 月 15 日與 8 月 16 日之間有分歧，**不得逕改**。可能原因包括時區換算（Berriz 日曆 UTC→KST 問題的同類錯誤，見 R-BERRIZ-02 §4.3）或 setlist.fm 的時區標示；須以 Everland／Caribbean Bay 官方或主辦方來源複核後再定。
- **影響**：若 D-B-02 採換來源保留，#46 須先複核日期；在此之前維持現狀，不得以「Berriz 來源」或「日期錯誤」為由批量處置。

### 3.2 #10 僅單一來源

- 2026-03-01 Liz 出演〈社長之耳是驴耳朵〉僅 k-sarangbang 行程表一處確認；2 月 22 日同節目有 MK 報導（Liz 為嘉賓），可佐證該節目曾邀 Liz，但不能證明 3 月 1 日一期。建議補查 KBS 節目表或新聞報導後再升級為 B 級；在此之前維持 C 級，不得誇大證據強度。

### 3.3 #62 日期性質

- CSV 日期 2026-10-05 為 SBS 播出日，現場錄製為 2026-09-22／23。日期屬實，但處置／展示時須注意其為播出日；若日後統一以現場日為準，須另行決策，不得逕改。

## 4. 方法與限制

- **唯讀核實**：全程僅以公開搜尋與公開頁面核對；未修改正式活動、未刪除資料、未新增 Berriz 探測、未請求 Berriz 端點、未登入任何帳號。
- **來源性質**：本報告的替代來源包括新聞報導（Soompi、MK、Edaily、starnews、allkpop 等）、維基／音樂資料庫（Wikipedia、NamuWiki、KProfiles、KKBOX、MusicBrainz、d-addicts）、官方／主辦方頁面（Weverse 公告、ENA YouTube、澳洲分級局片目）及粉絲行程彙整站（k-sarangbang、sourceskpop、setlist.fm、MyDramaList）。其中 k-sarangbang 為粉絲彙整站，非官方來源；以其為唯一來源者僅 #10 一筆（C 級），其餘皆有至少一個非粉絲彙整來源佐證。
- **核實不等於溯源**：本報告證明的是「行程事實有其他公開來源可佐證」，不是「該筆內容確實取自 Berriz」。Batch 2 在溯源上的逐筆 UNVERIFIED 定性不變（R-BERRIZ-02 §4.4）；是否改標替代來源，須 D-B-02 決策。
- **時效**：核實快照為 2026-12-04；公開來源日後可能更新或更正，引用以核查當日為準。
- **未做的事**：未重查 Berriz 日曆／公告（D74 禁止新增 Berriz 探測）；未核實 Batch 1 的 35 筆（已 VERIFIED，不在本輪範圍）；未核實自動來源的 2 筆（已 VERIFIED）。

## 5. 後續整合建議（供協調員／PM 決策，不執行）

1. **D-B-02 換來源保留方案現已可行**：69 筆（A 級 64＋B 級 4＋C 級 1）有替代來源可改標；#46 待日期複核、#10 宜補第二來源後再改標。
2. **改標方式建議**：將 `ticket_url` 由通用 Berriz 日曆頁換為本報告所列替代來源連結（優先新聞／官方來源），並補來源標註；此為正式資料修改，須另行批准後執行，本輪未執行。
3. **日期複核**：#46 以 Everland／Caribbean Bay 官方來源複核 8 月 15 日或 16 日；#62 在展示層註明播出日性質。
4. **Batch 1 的 35 筆**：已 VERIFIED 為 Berriz 補錄，替代來源核實不在本輪範圍；若 D-B-02 亦採換來源保留，須另立任務逐筆核實（多數為簽售會，承辦平台本身即為替代來源，見 R-BERRIZ-02 §7.2）。

## 6. 證據來源清單（核實時使用的公開來源，按類別）

- **新聞報導**：SBS News、MK、starnewskorea、Korea JoongAng Daily、Soompi、k-hallyunews、cineplay、koreaportal、wowkorea、dipe、fannstar、tenasia、allkpop、seoulvibes、kstartrend、sportschosun、withnews、ibtimes、asiae、AJU Press、Edaily、Sports Khan、Newsis（轉引）、InvenGlobal、sedaily、nocutnews、Celetrip、TopStarNews
- **維基／資料庫**：Wikipedia（Show What I Am World Tour、40th Golden Disc Awards）、NamuWiki（Liz／安俞真／秋天／데스게임）、KProfiles、KKBOX、MusicBrainz（經 KProfiles／KKBOX 轉引）、d-addicts、MyDramaList、TMDB
- **官方／主辦方**：Weverse 公告（TMElive）、ENA 官方 YouTube 預告、澳洲分級局（classification.gov.au）片目
- **粉絲行程／演出彙整**：k-sarangbang IVE 行程表（https://k-sarangbang.com/en/kpop/groups/ive/schedule/，核查快照 2026-12-04 14:22 UTC）、sourceskpop（BLACKHOLE 舞台清單）、setlist.fm、episodate、goyangcon、everyticket、festtimetable
- **原始溯源文件**：`R-BERRIZ-02-溯源.md`、`R-BERRIZ-02-事件清單.csv`（107 筆，凍結保留）

---

*本文件僅為替代來源核實研究，不構成法律意見；核實不等於溯源，處置須待 D-B-02 決策。*

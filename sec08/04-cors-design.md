# SEC08-04 — delete-account CORS 本地修正設計

> 任務：V02-SEC-08 第一階段 CORS 設計（SEC08-04 前置設計）
> 性質：**唯讀分析與方案設計**。本文件不修改任何程式碼、migration、Edge Function 或測試；實作由下一階段另一 Agent 執行。
> 基準：Repo `laicheukwan/chasing-app`，分支 `v0.2-accounts-sync`，HEAD `00515f782d4360e6e3db6f66be66718ef4311fc3`（以任務書為準；本機工作目錄非 git 倉庫，未以 `git rev-parse` 核對）；main `c9a49c72`（chasing-bot 例行採集，非衝突）。
> 前置依據：`branch/AGENTS.md`（GitHub-first、低 Token、最小改動、繁體中文註解）；`push-src/V02-SEC-07-IMPACT.md` §8（CORS 評估結論）；`supabase/functions/delete-account/index.ts` 全文（本輪已讀）。
> 唯一 Edge Function：`delete-account`。本設計只改此一檔（`index.ts`），不動 0001–0012、不動其他端點、不部署。

---

## §1 現況問題清單

以下逐項對照 `supabase/functions/delete-account/index.ts` 全文（行號以 HEAD 版為準）。

### 1.1 `Access-Control-Allow-Origin: *`（P1，須收緊）

| 位置 | 現況 |
|---|---|
| `jsonResponse()`（約 L107–118，標頭在 L112） | 全部 JSON 回應（含成功與全部錯誤回應）皆帶 `Access-Control-Allow-Origin: *` |
| OPTIONS 分支（約 L228–238，標頭在 L232） | 預檢回應亦為 `*` |

- `*` 代表任何來源網站的瀏覽器都可讀取本端點回應。對本端點的實質風險為低（見 §6.1：刪除須有效 JWT＋10 分鐘內再驗證；CORS 管的是「瀏覽器准許讀回應」，不是「伺服器准許操作」），但違反使用者已批准的「正式公開前收緊允許來源」政策（SEC-07 §1 第 8 項、§8），且 `*` 會掩蓋來源錯誤——任何來源的預檢都會通過，部署後才發現來源設定錯誤的機會成本高。
- 修正方向：白名單反射（§3），白名單外一律不回 `Allow-Origin`（不回 `*`、不回 `null`、不反射請求來源）。

### 1.2 `Access-Control-Allow-Headers` 缺 `apikey`、`x-client-info`（P1，功能缺口）

- 現況（L113、L233）：只有 `authorization, content-type`。
- supabase-js 經 `functions.invoke` 呼叫時實際會送 `apikey`（publishable key）與 `x-client-info`（`supabase-js/...`）。瀏覽器預檢時 `Access-Control-Request-Headers` 含這兩項、而 `Allow-Headers` 未列出，**預檢會被瀏覽器拒絕，請求根本發不出去**。
- 本機 mock 測試（`dbtest/stage-b/edge-func/handler.mock.test.ts`）只送 `Content-Type`＋`Authorization`，35/35 PASS 覆蓋不到此缺口（SEC-07 §8 同此結論；該檔 README L85 亦記為觀察項未改）。**此為本輪修正最可能直接修掉的真實故障**，不是純粹收緊。
- 修正方向：`Allow-Headers: authorization, x-client-info, apikey, content-type`（§4）。

### 1.3 無 `Vary: Origin`（P2）

- 現況：全檔無任何 `Vary` 標頭。
- 問題：回應的 `Allow-Origin` 將隨請求 `Origin` 而變（反射式）；中間快取若不區分來源，可能把 A 來源的回應（含 `Allow-Origin: A`）提供給 B 來源，造成 B 的瀏覽器誤判或誤放行。`Vary: Origin` 是反射式 CORS 的必要標頭，**全部回應（含錯誤回應、含白名單外來源的回應、含無 `Origin` 標頭的回應）皆須帶**。
- 修正方向：見 §4。注意：白名單外來源的回應也須帶 `Vary: Origin`（只缺 `Allow-Origin`），否則快取仍可能把「無 `Allow-Origin`」與「有 `Allow-Origin`」的版本混淆。

### 1.4 OPTIONS 處理位置正確，但內容須補（P2）

- 正確之處（須保留）：OPTIONS 分支在 `Deno.serve` handler 最開頭（L228），在任何驗證、任何刪除邏輯之前；回 204、無 body；`Allow-Methods: POST, OPTIONS` 正確。
- 須補：`Allow-Headers` 補兩項（§1.2）、補 `Vary: Origin`、補 `Access-Control-Max-Age`（§4，建議 86400 秒＝24 小時）；`Allow-Origin` 改白名單反射。
- 須保留：OPTIONS 不要求 Authorization、不建立任務、不呼叫任何 RPC（現況已是如此；測試 C-17 須鎖住此行為）。

### 1.5 錯誤回應目前走單一 CORS 路徑（正確，須保持為不變量）

- 現況：`errorResponse()`（約 L120–126）一律經 `jsonResponse()` 回應，故 401／403／405／500 皆帶與成功回應相同的 CORS 標頭。這是正確的結構，修正時**不得拆散**——CORS 標頭產生邏輯只能有一個共用函數（§3.3），任何新增的回應路徑都必須走它。
- 須驗證：405（非 POST，L239–241 經 `errorResponse`）與伺服器設定缺失 500（L244–262 經 `errorResponse`）在修正後仍帶正確 CORS 標頭（測試 C-12、C-13）。

### 1.6 其他現況（無問題，列出以免實作時誤改）

- 無 `Access-Control-Allow-Credentials`：正確，**維持不設**。本端點以 `Authorization: Bearer` 驗證，不用 cookie；supabase-js 亦不以 cookie 呼叫 Edge Function。設了 `Allow-Credentials: true` 反而須配精確反射來源且禁用 `*`，現況不設是最簡單且正確的狀態。
- `Allow-Methods` 只出現在 OPTIONS 回應，不出現在實際回應：正確（實際回應不需要 `Allow-Methods`）。
- 無 `Origin` 標頭的請求（curl／Postman／伺服器對伺服器）目前正常執行：正確，**必須保留**（見 §3.4）。CORS 是瀏覽器機制，不得用來擋非瀏覽器呼叫。
- `A02-EDGE-FUNCTION.md` 全文零處提及 CORS（SEC-07 §8 已核查）；`DECISIONS.md` 亦無 CORS 條目。本設計文件即為 CORS 的首份設計依據，實作完成後須由協調員登記決策（不在本輪範圍）。

---

## §2 白名單表（正式／開發分離）

### 2.1 分離原則

- **正式環境白名單（PROD_ORIGINS）**：寫死於程式碼常數，永遠生效，部署到任何環境都生效。
- **開發環境白名單（DEV_ORIGINS）**：寫死於程式碼常數，但**預設關閉**，只有在 Edge Function Secret `ALLOW_DEV_ORIGINS` 明確設為 `"true"` 時才生效。正式部署必須不設此 Secret（或設為 `"false"`）；部署檢查清單須有一項核對此 Secret 不存在／為 `false`（REMOTE TEST REQUIRED，R-04）。
- **禁止預設允許 localhost**：`localhost`／`127.0.0.1` 絕不出現在 PROD_ORIGINS；DEV_ORIGINS 的開關預設為關，程式碼不得以「無此 Secret 即視為開發環境」作預設。
- **自訂網域**：`https://chasing4u.com` **不加入**。該網域尚未啟用（SEC-07 §8、MEMORY 域名待定）；啟用時以獨立小改動加入 PROD_ORIGINS，不得在本輪預先加入「將來可能用」的來源。
- 白名單放程式碼常數為主（SEC-07 §8 建議），不另以 Secret 放整份白名單——白名單是部署審查時須肉眼可見的內容，放 Secret 會使審查者看不到實際允許了誰。唯一放 Secret 的是開發開關（一個布林值），不是名單本身。

### 2.2 正式環境白名單（PROD_ORIGINS）

| # | 來源（精確值） | 依據／用途 |
|---|---|---|
| P-1 | `https://laicheukwan.github.io` | 正式站 GitHub Pages（SEC-07 §8）。Origin 只有 scheme＋host，不含路徑；`https://laicheukwan.github.io/chasing-app/` 頁面的 Origin 即此值 |

- 僅 1 條。不得加入 `http://laicheukwan.github.io`（非 HTTPS）、不得加入 `https://www.laicheukwan.github.io`（不存在的子網域）、不得加入任何 `*.github.io` 萬用來源。

### 2.3 開發環境白名單（DEV_ORIGINS，開關預設關）

| # | 來源（精確值） | 依據／用途 |
|---|---|---|
| D-1 | `http://localhost:8000` | 本機開發。`python http.server` 預設埠 8000，為倉庫內唯一有實證的本機開發方式（`branch/TEST_PLAN.md` L117：localhost＋`python http.server`＋無頭 Chrome 的 SW 真實驗證 R1–R7） |
| D-2 | `http://127.0.0.1:8000` | 同上，以 IP 訪問本機時的同一來源（瀏覽器視 `localhost` 與 `127.0.0.1` 為不同來源，須各列一條） |

- 僅 2 條，皆為 **http**（本機開發伺服器無 TLS），`https://localhost:8000` 不在名單內。
- **未決事項 D-CORS-02（待協調員定案，不得自行擴充）**：是否加入 `http://localhost:5500`／`http://127.0.0.1:5500`（VS Code Live Server 預設埠）。倉庫內無任何文件或測試證明前端以 Live Server 開發，故本設計**不列入**；若協調員確認有此用法，加入只是白名單加兩行，不動驗證邏輯。新增埠號一律以此方式逐條加入，絕不改為「任意埠」。
- 不加入 `http://localhost`（無埠＝80 埠，不在名單內即拒絕）、不加入 `[::1]`（IPv6 loopback；目前無使用實證，日後有需要再逐條加入）。

### 2.4 明確拒絕清單（寫入測試，不得放行）

以下皆須回「無 `Allow-Origin`」（瀏覽器端預檢失敗／讀取被拒），且**伺服器端狀態碼與業務邏輯不受影響**（見 §3.4）：

| 拒絕案例 | 拒絕原因 |
|---|---|
| `https://laicheukwan.github.io.evil.com` | 子網域偽造：host 不同 |
| `https://evil-laicheukwan.github.io` | 前綴偽造：host 不同（`startsWith`／寬鬆前綴比對會誤放行，本設計禁用之） |
| `https://laicheukwan.github.io.attacker.com` | 後綴偽造：host 不同 |
| `http://laicheukwan.github.io` | 正式來源須為 https |
| `https://laicheukwan.github.io:8443` | 非預設埠不在名單內（URL 正規化後 host 相同但埠不同，精確比對即拒絕） |
| `https://laicheukwan.github.io@evil.com` | userinfo 詭計：解析後 host 為 `evil.com` |
| `https://laicheukwan.github.io/`（帶斜線／路徑） | Origin 標頭不應帶路徑；解析後 origin 雖相同，實作須以解析後 origin 比對，不得以原始字串 `startsWith` 放行（見 §3.2 規則 R-5） |
| `null` | 不透明來源（`file://`、沙箱 iframe、被遮蔽的來源）；絕不加入白名單 |
| `*`（字面量出現在 Origin 標頭） | 非合法 Origin，解析失敗即拒絕 |
| `http://localhost:3000`／`:5500`（未列入時）／`:8080` | 開發埠未列入即拒絕；「任意埠」不在設計內 |
| `https://localhost:8000` | 開發來源須為 http |
| `http://localhost.evil.com:8000` | host 不同 |
| 空字串／缺失 | 缺失見 §3.4（非瀏覽器請求，正常執行、不帶 CORS 標頭）；空字串視為解析失敗，拒絕反射 |

---

## §3 驗證邏輯草稿（精確比對規則）

### 3.1 設計要點總覽

1. **解析後比對，不比對原始字串**：以 `new URL(origin)` 解析請求 `Origin`，取其 `.origin`（scheme＋host＋正規化埠）與白名單逐條解析後的 `.origin` 作精確字串相等比對。URL 解析本身處理大小寫正規化（scheme／host 小寫）、預設埠去除（`https://…:443` → 與無埠相同）、尾端斜線與路徑剝離。
2. **禁止寬鬆比對**：禁用 `startsWith`、`includes`、子字串、`indexOf`、寬鬆正則、`*.github.io` 萬用字元、網域後綴比對（`endsWith(".github.io")`）。唯一允許的比對是解析後 origin 的**精確相等**（`===`）。（本條推翻 SEC-07 §8「本機來源採前綴比對（A，建議）」的建議：任務書明確禁止寬鬆前綴比對；本機來源改以 §2.3 明確列出埠號的精確比對取代，見 §2.3 未決事項 D-CORS-02。）
3. **白名單外不反射**：比對失敗時**不回** `Access-Control-Allow-Origin`（不回請求值、不回 `*`、不回 `null`），只回 `Vary: Origin`。瀏覽器見無 `Allow-Origin` 即拒絕讀取，此為正確的預檢失敗信號；不得以 403 回應 OPTIONS（見 §3.4）。
4. **CORS 不得替代身分驗證**：來源檢查只決定「瀏覽器能否讀回應」，絕不決定「請求是否執行」。白名單外來源的 POST 仍照常走完整流程（JWT、再驗證、六步刪除皆不變），只差在回應不帶 `Allow-Origin`。反之，白名單內來源仍須通過全部驗證，CORS 通過不代表授權通過。

### 3.2 驗證規則（逐條，實作須逐條落實）

| 編號 | 規則 |
|---|---|
| R-1 | 讀 `req.headers.get("Origin")`。缺失（`null`）→ 非瀏覽器請求：不走 CORS 反射、不拒絕請求，全部回應仍帶 `Vary: Origin`（§3.4）。 |
| R-2 | `Origin` 為空字串 → 視為無效，不反射。 |
| R-3 | `new URL(origin)` 拋錯（解析失敗，如 `*`、`*` 字面量、非法字元）→ 視為無效，不反射；不得 fallback `*`。 |
| R-4 | 取解析結果的 `.origin`。若為 `"null"`（不透明來源，如 `file://` 產生的 `null`）→ 拒絕反射。 |
| R-5 | 若原始 `Origin` 字串含 userinfo（`@`）、或解析後 origin 與「去掉路徑／查詢／片段後的原始值」不一致，仍以解析後 `.origin` 為準比對——但**不得**以原始字串作任何前綴／包含判斷。實作上只比對 `.origin`，自然免疫 userinfo 與路徑詭計（`https://laicheukwan.github.io@evil.com` 解析後 origin 為 `https://evil.com`，比對即失敗）。 |
| R-6 | 比對集合＝PROD_ORIGINS（恆生效）＋ DEV_ORIGINS（僅當 `Deno.env.get("ALLOW_DEV_ORIGINS") === "true"` 時）。比較前將白名單每條亦經 `new URL(...).origin` 正規化，逐條 `===` 比對。 |
| R-7 | 比對成功 → 回應帶 `Access-Control-Allow-Origin: <解析後 origin>`（回解析後正規化值，不回原始字串；兩者通常相同，正規化值可消除大小寫／預設埠差異）。 |
| R-8 | 比對失敗 → 不帶 `Access-Control-Allow-Origin`；請求繼續正常處理（POST 照常執行，OPTIONS 照常回 204）。 |
| R-9 | `ALLOW_DEV_ORIGINS` 判讀採**精確字串** `=== "true"`；任何其他值（`"1"`、`"yes"`、`"TRUE"`、空字串、缺失）皆視為關閉。不得以 truthy 判斷。 |
| R-10 | 白名單常數寫死於 `index.ts` 檔案頂部（與現有常數區同位置，繁體中文註解）；`ALLOW_DEV_ORIGINS` 為唯一與 CORS 有關的 Secret，且只作開關，不放名單內容。 |

### 3.3 草稿程式碼（示意，非實作；實作 Agent 須依此形狀寫，函數名與註解語言可調整）

```ts
// ---------- CORS ----------
// 正式環境白名單（恆生效）：只列已啟用的正式來源。
// 正式來源一律精確比對；不得加入萬用來源、null、file://。
const PROD_ORIGINS = [
  "https://laicheukwan.github.io",
];

// 開發環境白名單（預設關閉）：只有 ALLOW_DEV_ORIGINS 明確為
// "true" 時才生效；正式部署必須不設此 Secret。
// 埠號逐條列出，不得改為「任意埠」前綴比對。
const DEV_ORIGINS = [
  "http://localhost:8000",
  "http://127.0.0.1:8000",
];

// 是否允許開發來源（精確字串比對，預設關閉）。
function devOriginsEnabled(): boolean {
  return Deno.env.get("ALLOW_DEV_ORIGINS") === "true";
}

// 解析後精確比對：以 URL 解析取 origin 再逐條 === 比對。
// 禁用 startsWith／includes／寬鬆正則／後綴比對。
function isAllowedOrigin(origin: string | null): boolean {
  if (!origin) return false;
  let parsed: URL;
  try {
    parsed = new URL(origin);
  } catch {
    return false; // 解析失敗（如 "*"）即拒絕，不 fallback
  }
  if (parsed.origin === "null") return false; // file:// 等不透明來源
  const allowed = devOriginsEnabled()
    ? [...PROD_ORIGINS, ...DEV_ORIGINS]
    : PROD_ORIGINS;
  return allowed.some((entry) => new URL(entry).origin === parsed.origin);
}

// 單一 CORS 標頭產生點：全部回應（含錯誤回應）皆走此函數。
// 白名單外不回 Allow-Origin；Vary: Origin 全部回應皆帶。
function corsHeaders(req: Request): Record<string, string> {
  const headers: Record<string, string> = { "Vary": "Origin" };
  const origin = req.headers.get("Origin");
  if (origin && isAllowedOrigin(origin)) {
    headers["Access-Control-Allow-Origin"] = new URL(origin).origin;
  }
  return headers;
}
```

接線位置（只改 `index.ts` 內三處，不得新增回應路徑）：

1. `jsonResponse()`：`headers` 改為 `{ "Content-Type": "application/json", ...corsHeaders(req) }`——須把 `req` 傳入 `jsonResponse`／`errorResponse`（現況兩函數皆未收 `req`，簽名須改；或改為在 handler 內統一附加，見備選）。`errorResponse()` 不動本體（它已走 `jsonResponse`，§1.5 不變量）。
   - 備選接線（若實作 Agent 認為改簽名影響面大）：在 handler 最外層以 wrapper 統一附加 CORS 標頭——即 handler 內部仍回原 Response，出口處以 `new Response(res.body, { status, headers: { ...res.headers, ...corsHeaders(req) } })` 合併。但須注意 204 OPTIONS 回應無 body，wrapper 須正確處理。兩種接線擇一，**不得兩種並存**（否則標頭重複／覆蓋規則不明）。
2. OPTIONS 分支（L228–238）：改為白名單反射＋補齊標頭（§4），維持 204、維持在 handler 最開頭、維持不驗證、不建任務。
3. 檔案頂部常數區：加入 `PROD_ORIGINS`／`DEV_ORIGINS`／`devOriginsEnabled`／`isAllowedOrigin`／`corsHeaders`（位置與現有 `REAUTH_MAX_AGE_MS` 等常數同區，繁體中文註解）。

### 3.4 不變量（實作與審查皆須逐條核對）

| 編號 | 不變量 |
|---|---|
| I-1 | OPTIONS 維持在 handler 最開頭，在 JWT、再驗證、Secrets 檢查之前；OPTIONS 不建立任務、不呼叫任何 RPC、不讀取 Secrets 內容作驗證以外的用途。 |
| I-2 | 無 `Origin` 標頭的請求不得被拒絕（curl／Postman／伺服器對伺服器照常執行）；不得因缺 Origin 而回 4xx。 |
| I-3 | 白名單外來源的 POST 不得提前拒絕、不得改狀態碼、不得跳過業務邏輯；唯一差別是回應缺 `Allow-Origin`。 |
| I-4 | 白名單內來源仍須通過全部現有驗證（JWT、再驗證、HMAC 金鑰、publishable key）；CORS 通過不代表授權通過。 |
| I-5 | 錯誤回應（401／403／405／500）與成功回應走同一 CORS 標頭產生邏輯（`corsHeaders`），不得各自拼標頭。 |
| I-6 | `Allow-Credentials` 維持不設；`Allow-Methods` 只出現在 OPTIONS 回應。 |
| I-7 | 刪除六步流程、JWT／再驗證邏輯、HMAC 假名化、守衛與錯誤碼（`ERROR_MESSAGES`）一字不動。 |
| I-8 | `Access-Control-Allow-Origin` 的值只可能是白名單內解析後的 origin，或不存在；永不為 `*`、永不為請求來源的未經比對反射、永不為 `null`。 |

---

## §4 標頭清單

### 4.1 實際回應（POST 成功與全部錯誤回應，經 `jsonResponse`）

| 標頭 | 值 | 備註 |
|---|---|---|
| `Content-Type` | `application/json` | 現況已有，保留 |
| `Access-Control-Allow-Origin` | 白名單內解析後 origin；白名單外／無 Origin 時**不帶此標頭** | 反射式，精確比對（§3） |
| `Vary` | `Origin` | **全部回應皆帶**，含白名單外、錯誤回應、無 Origin 請求 |
| `Access-Control-Allow-Headers` | 不帶 | 實際回應不需要；只出現在 OPTIONS（見 §4.2）。現況 `jsonResponse` 帶 `Allow-Headers` 是多餘但無害的標頭——**修正時移除**，使實際回應與 OPTIONS 的標頭職責分明；若審查認為保留亦可接受，須在實作記錄中說明（最小改動原則下建議移除，因現況值本身不完整，留著會誤導） |
| `Access-Control-Allow-Methods` | 不帶 | 實際回應不需要 |
| `Access-Control-Max-Age` | 不帶 | 只用於 OPTIONS |
| `Access-Control-Allow-Credentials` | 不帶 | 維持不設（§1.6） |

> 注意：§4.1 的 `Allow-Headers` 移除是本設計唯一的「非 SEC-07 原文」標頭調整。SEC-07 §8 只說「補 `Allow-Headers`」，未區分實際回應與預檢回應。按 CORS 規範，`Allow-Headers` 只對預檢有意義；實際回應帶它無作用。本設計建議移除，若實作 Agent 或審查 Agent 認為保留更貼近最小改動，可保留現況值並補齊四項——兩者皆可接受，須擇一並記錄，不得留待部署時再議。

### 4.2 預檢回應（OPTIONS，204，無 body）

| 標頭 | 值 | 備註 |
|---|---|---|
| `Access-Control-Allow-Origin` | 白名單內解析後 origin；白名單外／無 Origin 時**不帶此標頭** | 同 §4.1 |
| `Access-Control-Allow-Headers` | `authorization, x-client-info, apikey, content-type` | 補 `x-client-info`、`apikey`（§1.2）；順序照此寫，與 SEC-07 §8 一致 |
| `Access-Control-Allow-Methods` | `POST, OPTIONS` | 現況已有，保留 |
| `Access-Control-Max-Age` | `86400`（24 小時） | 新增（SEC-07 §8 建議）。預檢快取 24 小時，減少重複預檢；收緊白名單後，已快取的舊預檢最長 24 小時才失效，見 §6.3 |
| `Vary` | `Origin` | 全部 OPTIONS 回應皆帶，含白名單外 |
| `Access-Control-Allow-Credentials` | 不帶 | 維持不設 |

### 4.3 標頭決策備註

- **不補 `Accept`**：supabase-js 的 `functions.invoke` 以 fetch 發送，`Accept` 預設為 `*/*`，屬 CORS 安全列表標頭，不觸發預檢要求；現況缺口僅為 `apikey` 與 `x-client-info`。若遠端真實瀏覽器驗證（R-01）發現預檢仍因其他標頭失敗，再逐項補齊，不得預先猜測加入。
- **`Allow-Headers` 不含 `*`**：萬用標頭只在無憑證請求有意義，且與精確來源策略不一致；逐項列出。
- **`Max-Age` 值 86400**：為建議值（未決事項 D-CORS-03，見 §7）；86400 為常見值，24 小時內來源不變的前提下預檢只需一次。若協調員希望收緊生效更快，可改 3600（1 小時），代價是預檢略增——皆可接受，部署前定案即可。

---

## §5 測試案例表

### 5.1 本地測試前置（測試 harness 須先改，屬測試檔改動，不動 `index.ts`）

現況 `dbtest/stage-b/edge-func/handler.mock.test.ts` 的 `callHandler()` 存在兩處缺口，CORS 測試寫不進去：

1. 不接受 `Origin`（亦不接受 `Access-Control-Request-Headers`／`Access-Control-Request-Method`）：須擴充參數，讓測試能設定請求標頭。
2. 只回傳 `status`／`text`／`json`，不回傳回應標頭：須加回 `headers`（`res.headers`），測試才能斷言 `Allow-Origin`／`Vary` 有無與值。

擴充方式：`callHandler(opts)` 加 `origin?: string`、`requestHeaders?: Record<string,string>`，回傳加 `headers: Headers`。既有 35 項測試不改預期（無 Origin 時行為與現況一致，見 I-2；既有測試須全數重跑確認無破壞）。

測試執行環境：本機 `deno test`＋既有 mock Supabase HTTP 伺服器（`127.0.0.1` 臨時埠），不連遠端、不須真實瀏覽器。`ALLOW_DEV_ORIGINS` 以 `Deno.env.set/delete` 在測試內切換（須注意：`index.ts` 以 `Deno.env.get` 在請求時讀取，測試切換才有效；若實作改為模組載入時讀取一次，測試須改為重載模組——**設計要求實作在每次請求時讀取**，以免開關改動須重部署才生效的誤解；此點列為審查項）。

### 5.2 本地可測案例（deno mock，CORS-01～CORS-17）

| 編號 | 案例 | 請求 | 預期（狀態＋標頭） | 備註 |
|---|---|---|---|---|
| C-01 | 正式來源 POST 快樂路徑 | POST＋有效 JWT＋`Origin: https://laicheukwan.github.io` | 200，`Allow-Origin: https://laicheukwan.github.io`，`Vary: Origin` | 須同時斷言六步照常完成（沿用既有快樂路徑斷言） |
| C-02 | 正式來源 OPTIONS | OPTIONS＋`Origin: https://laicheukwan.github.io`＋`Access-Control-Request-Headers: authorization, x-client-info, apikey, content-type`＋`Access-Control-Request-Method: POST` | 204，`Allow-Origin` 反射，`Allow-Headers` 含四項，`Allow-Methods: POST, OPTIONS`，`Max-Age: 86400`，`Vary: Origin` | 核心預檢案例 |
| C-03 | 開發來源（開關開）POST | `ALLOW_DEV_ORIGINS=true`，POST＋`Origin: http://localhost:8000` | 200，`Allow-Origin: http://localhost:8000`，`Vary: Origin` | 另測 `http://127.0.0.1:8000` 同表 |
| C-04 | 開發來源（開關關）POST | `ALLOW_DEV_ORIGINS` 未設／`"false"`，POST＋`Origin: http://localhost:8000` | 200（業務照常），**無** `Allow-Origin`，有 `Vary: Origin` | 正式環境預設行為；開關預設關的鎖定測試 |
| C-05 | 偽造主機三件套 | POST＋`Origin` 分別為 `https://laicheukwan.github.io.evil.com`、`https://evil-laicheukwan.github.io`、`https://laicheukwan.github.io.attacker.com` | 每次皆：業務狀態碼不變（有有效 JWT 時 200），**無** `Allow-Origin`，有 `Vary` | 寬鬆前綴比對的反例；三者須各為獨立斷言 |
| C-06 | 開發埠號未列入 | POST＋`Origin` 分別為 `http://localhost:3000`、`http://localhost:5500`、`http://localhost:8080`、`http://localhost`（80 埠） | 每次皆：業務狀態碼不變，**無** `Allow-Origin` | 若 D-CORS-02 日後加入 5500，此案例的 5500 行須同步改為允許 |
| C-07 | 開發來源 https | POST＋`Origin: https://localhost:8000` | 業務狀態碼不變，**無** `Allow-Origin` | 開發只允 http |
| C-08 | userinfo 詭計 | POST＋`Origin: https://laicheukwan.github.io@evil.com` | 業務狀態碼不變，**無** `Allow-Origin` | 解析後 host 為 evil.com |
| C-09 | 大小寫與預設埠正規化 | POST＋`Origin` 分別為 `HTTPS://LAICHEUKWAN.GITHUB.IO`、`https://laicheukwan.github.io:443` | 每次皆：`Allow-Origin: https://laicheukwan.github.io`（回**正規化後小寫、無埠**值），`Vary: Origin` | URL 解析正規化的鎖定測試 |
| C-10 | `null` 與 `file://` 來源 | POST＋`Origin: null`；另 `Origin: file://`（若 `new URL("file://")` 可解析，其 `.origin` 為 `"null"`） | 每次皆：業務狀態碼不變，**無** `Allow-Origin` | `null` 絕不加入白名單的鎖定測試 |
| C-11 | 無 Origin（curl 情境） | POST＋有效 JWT，不帶 `Origin` | 200，**無** `Allow-Origin`，有 `Vary: Origin` | I-2：不得因缺 Origin 拒絕 |
| C-12 | 錯誤回應帶 CORS（允許來源） | 允許來源＋(a) 無 token → 401；(b) 再驗證過期 → 403；(c) GET → 405 | 每次皆：狀態碼與錯誤碼不變，`Allow-Origin` 反射，`Vary: Origin` | I-5：錯誤回應與成功回應同一 CORS 邏輯 |
| C-13 | 錯誤回應帶 CORS（拒絕來源） | 拒絕來源＋(a) 無 token → 401；(b) GET → 405 | 每次皆：狀態碼與錯誤碼不變，**無** `Allow-Origin`，有 `Vary: Origin` | 錯誤回應亦須 `Vary`，且不得洩漏白名單 |
| C-14 | 預檢帶 apikey／x-client-info | OPTIONS＋允許來源＋`Access-Control-Request-Headers: apikey, x-client-info` | 204，`Allow-Headers` 含 `apikey` 與 `x-client-info` | §1.2 缺口的直接回歸測試；既有 35 項覆蓋不到 |
| C-15 | 預檢拒絕來源 | OPTIONS＋`Origin: https://evil.example.com`＋預檢標頭 | **204**（不是 403），**無** `Allow-Origin`，有 `Vary: Origin`；且無任何 RPC 呼叫（斷言 mock 未收到 `start_deletion_job` 等） | I-1／I-3：OPTIONS 不驗證、不建任務；瀏覽器以缺 `Allow-Origin` 判斷預檢失敗 |
| C-16 | 預檢無 Origin | OPTIONS，不帶 `Origin` | 204，**無** `Allow-Origin`，有 `Vary: Origin`，無 RPC 呼叫 | |
| C-17 | OPTIONS 不建任務 | OPTIONS＋允許來源＋**不帶** Authorization | 204，無 RPC 呼叫（mock 收到 0 次 `start_deletion_job`） | 既有測試「OPTIONS 回 204」只斷言狀態，此案例補「無副作用」斷言 |

- 既有測試「非 POST 回 405、OPTIONS 回 204」（`handler.mock.test.ts` L322–330）須保留並擴充為 C-12／C-15／C-17，不得刪除原斷言。
- 測試總數影響：新增 CORS-01～17（17 項）為 mock 層測試，不屬 PostgreSQL 回歸 317 項；實作完成後須由協調員更新回歸計畫（Edge Function mock 由 35/35 擴充，目標數由實作 Agent 依最終案例數登記）。

### 5.3 REMOTE TEST REQUIRED（本地 mock 測不到，須真實環境）

| 編號 | 案例 | 方法 | 通過標準 | 備註 |
|---|---|---|---|---|
| R-01 | 真實瀏覽器經 supabase-js 呼叫 | 部署後，於正式站（`https://laicheukwan.github.io`）以真實瀏覽器登入→重新輸入密碼→呼叫刪除（T-V02-03 端到端內執行） | 預檢通過（無 CORS 錯誤）、刪除流程完成、回應可讀 | **最關鍵遠端案例**：§1.2 缺口只能在此驗證；mock 測不到真實瀏覽器預檢行為 |
| R-02 | 真實瀏覽器本機開發呼叫 | 本機 `python http.server` 8000 埠＋`ALLOW_DEV_ORIGINS=true`，真實瀏覽器呼叫已部署的 delete-account | 預檢通過、流程完成 | 驗證 DEV 開關在遠端確實生效；測完須把開關關回 |
| R-03 | curl 預檢矩陣 | 對已部署端點以 curl 送 OPTIONS，分別帶正式來源／本機來源／拒絕來源／`null`／無 Origin | 正式來源反射、本機來源依開關、其餘無 `Allow-Origin`、皆有 `Vary` | 與 C-02／C-15 的遠端對照；curl 只能驗標頭，不能驗瀏覽器預檢 |
| R-04 | 正式部署開發開關為關 | 部署後核對 Dashboard Edge Function Secrets：`ALLOW_DEV_ORIGINS` 不存在或為 `"false"`；再以 curl 帶 `Origin: http://localhost:8000` 送 OPTIONS | 無 `Allow-Origin` | 部署檢查清單項目；須由部署執行者人工核對並記錄，不得只憑程式碼預設推斷 |
| R-05 | `file://` 真實瀏覽器 | 以 `file://` 開啟的本機頁面呼叫已部署端點 | 預檢失敗／回應不可讀（瀏覽器主控台見 CORS 錯誤），伺服器端無任務建立 | 驗證 `null` 來源在真實瀏覽器亦被拒；本地 mock 的 C-10 只能驗解析邏輯 |
| R-06 | 部署後舊預檢快取過期 | 部署後 24 小時內（Max-Age 期間）以曾訪問過舊版（`*`）的瀏覽器重測 R-01 | 預檢仍正確（新白名單生效） | 見 §6.3；若 Max-Age 定為 3600，則窗口為 1 小時 |

- R-01～R-06 皆須待使用者批准部署後才能執行；部署本身未批准（SEC-07 §1、§8）。本輪設計文件不得將其中任何一項標為已驗證。
- T-CORS-01（SEC-07 §10.2「公開前手動核查，NOT RUN」）即為 R-01～R-06 的總稱；實作 Agent 須把 R-01～R-06 登記進 TEST_PLAN.md 對應項目，不得只寫「已測」而不列案例。

### 5.4 不測什麼（明確排除，避免誤解為缺口）

- **Data API／Auth／Storage／Realtime 的 CORS**：由 Supabase 平台統一回 `*`，Dashboard 無開關可收緊（SEC-07 §8）。該處安全只靠 RLS／JWT／Storage 政策，不在本設計範圍內，不得以本輪修正冒充已收緊。
- **非瀏覽器繞過**：curl／Postman 可任意偽造 `Origin` 直接呼叫（見 §6.1），不列入測試通過標準——這是 CORS 的固有性質，不是缺陷。
- **其他 Edge Function**：目前只有 `delete-account` 一個；日後新增 Edge Function 時，須複用同一 `corsHeaders` 形狀（見 §6.4），不得各自拼標頭。

---

## §6 殘留風險

### 6.1 CORS 不防非瀏覽器呼叫（固有性質，非缺陷）

- `Origin` 標頭可由 curl／Postman／任何程式任意偽造；CORS 只約束瀏覽器，不約束伺服器。白名單外來源的攻擊者仍可直接呼叫端點——但呼叫本身須通過有效 JWT＋10 分鐘內再驗證才能刪除**自己的**帳號，拿不到受害者 token 就刪不了受害者帳號。真正的 token 風險在 XSS（惡意腳本在正式站來源內執行即可讀 `localStorage` 的 token），不在 CORS。本設計收緊 CORS 是縱深防禦，不是堵住正在發生的漏洞（SEC-07 §8 風險評級「低」，本設計同意）。

### 6.2 風險評級維持「低」

- 現況 `*` 的實質風險為低（§6.1）；修正後風險更低，但評級不變——因為修正未改變任何身分驗證邏輯，風險的決定因素（JWT＋再驗證＋DB 守衛）本就與 CORS 無關。不得在實作報告中把 CORS 修正寫成「修復高危漏洞」。

### 6.3 預檢快取窗口（Max-Age 引入的新殘留）

- 舊版 OPTIONS 回應無 `Max-Age`，瀏覽器預設快取很短（Chrome 約 5 秒），故舊 `*` 預檢殘留影響極小。
- 新版 `Max-Age: 86400` 一旦部署，瀏覽器會快取新預檢結果 24 小時。此後若白名單再收緊（例如移除某來源），已快取的舊預檢在 24 小時內仍可能放行該來源。緩解：白名單變更屬部署事件，變更後以 R-06 驗證；若需緊急收緊，須接受最長 24 小時窗口，或將 `Max-Age` 降為 3600（見 §4.3 D-CORS-03）。此窗口只影響「瀏覽器能否讀回應」，不影響伺服器端授權。

### 6.4 未來 Edge Function 的複製貼上漂移

- 本設計把 CORS 邏輯寫進 `delete-account/index.ts` 一檔（最小改動，符合本輪範圍）。日後新增第二個 Edge Function 時，若各自複製白名單常數，兩份名單可能漂移（一個加了新網域、另一個沒加）。殘留緩解（不在本輪實作）：日後立項把 `corsHeaders`／白名單抽為共用模組（例如 `supabase/functions/_shared/cors.ts`），或在新增 Function 的檢查清單中加入「CORS 白名單與 delete-account 一致」核對項。本設計文件須作為該核對的依據，不得遺失。

### 6.5 開發開關的人為失誤

- `ALLOW_DEV_ORIGINS` 若在正式部署被誤設為 `"true"`，`localhost:8000` 即在正式環境生效。實質風險仍低（§6.1：localhost 來源的頁面須由攻擊者在本機跑伺服器並誘使受害者訪問，且仍須受害者 token），但違反「正式環境不得預設允許 localhost」的政策。緩解只有 R-04 的部署人工核對＋定期核查（建議納入 F-18 式定期核查：每次部署後核對 Secrets 清單）。程式面無法完全防止人為誤設——開關設計已是「預設關＋精確字串 `"true"`」的最小失誤面，不得再為此加第二層開關（過度設計）。

### 6.6 白名單遺漏導致正式功能中斷

- 若 PROD_ORIGINS 漏列正式站實際使用的來源（例如日後啟用自訂網域 `chasing4u.com` 卻未同步加入），正式站的刪除功能會在瀏覽器端靜默失敗（預檢被拒），而伺服器端日誌完全正常——除錯困難。緩解：自訂網域啟用時，須把「加入 PROD_ORIGINS＋重部署＋R-01 重測」列為啟用檢查清單的必做項；本輪已明確不預加 `chasing4u.com`（§2.1），啟用時不得遺漏此步驟。

### 6.7 `Vary: Origin` 依賴中間快取正確實作

- 若 Supabase 邊緣／CDN 層忽略 `Vary`，反射式 `Allow-Origin` 仍有被跨來源快取的理論可能。本設計無法控制平台快取行為；殘留為低（`Allow-Origin` 標頭本身不含資料，誤快取只影響瀏覽器放行判斷，不洩漏回應內容——回應內容的讀取仍須該來源的瀏覽器持有有效 JWT）。遠端驗收時以 R-03 的 curl 矩陣抽查標頭正確性，不另立快取專項測試。

---

## §7 待協調員／使用者定案事項（本設計不自行定案）

| 編號 | 事項 | 本設計建議 | 影響 |
|---|---|---|---|
| D-CORS-01 | 白名單放程式碼常數＋開發開關放 Secret（§2.1） | 採此方案 | 實作形狀；若改為整份白名單放 Secret，§3.3 草稿須重寫，且部署審查須另訂核對方式 |
| D-CORS-02 | 開發埠是否加入 5500（Live Server） | 不加入，只留 8000（有實證者）；有需要時逐條加 | 影響 DEV_ORIGINS 內容與 C-06 的 5500 行預期 |
| D-CORS-03 | `Access-Control-Max-Age` 值 | 86400（24 小時）；或 3600（1 小時）以縮短收緊生效窗口 | 影響 OPTIONS 標頭與 §6.3 窗口 |
| D-CORS-04 | 實作接線：改 `jsonResponse` 簽名傳 `req`，或 handler 出口 wrapper 統一附加 | 任擇其一，不得並存（§3.3） | 影響實作 diff 大小；wrapper 方案須正確處理 204 無 body |
| D-CORS-05 | §4.1 實際回應的 `Allow-Headers`：移除，或保留並補齊四項 | 移除（職責分明）；保留亦可接受，須記錄 | 影響 `jsonResponse` 的標頭內容 |
| D-CORS-06 | 部署批次：CORS 修正與 delete-account 部署同一批（或先於部署） | 同一批，先於／隨部署執行，不得晚於部署 | 部署本身仍待使用者批准；CORS 不得在部署後才「補做」而讓 `*` 先上線 |
| D-CORS-07 | 回歸計畫更新：Edge Function mock 由 35/35 擴充為 35＋17 項（CORS-01～17） | 由實作 Agent 登記，目標數以最終案例數為準 | 影響 TEST_PLAN.md 與 SEC-08 回歸目標數（原 317 項 PG 回歸不受影響） |

---

## 附錄：本設計與 SEC-07 §8 的差異（誠實記錄）

| SEC-07 §8 原建議 | 本設計 | 差異原因 |
|---|---|---|
| 本機來源採前綴比對（A，建議） | 精確比對，埠號逐條列出（§2.3、§3.2 R-6） | 任務書明確禁止寬鬆前綴比對；前綴比對會放行 `http://localhost:任意埠`，含攻擊者可控的埠 |
| 白名單含「未來 `https://chasing4u.com`（啟用時才加）」 | 不加入，啟用時再加（§2.1） | 任務書明確不擅自加入尚未啟用的自訂網域；本設計把「啟用時加入」列為 §6.6 檢查清單項 |
| OPTIONS 另補 `Access-Control-Max-Age` | 同意，建議值 86400（§4.2，D-CORS-03） | 無差異，僅補值與窗口分析 |
| `Allow-Headers: authorization, x-client-info, apikey, content-type` | 同意，僅用於 OPTIONS（§4.2）；實際回應的 `Allow-Headers` 建議移除（§4.1） | 按 CORS 規範區分標頭職責；差異點列為 D-CORS-05 待定 |
| 白名單放程式碼常數為主 | 同意，開發開關放 Secret（§2.1，D-CORS-01） | 無實質差異，僅把「開關」與「名單」分離說明 |
| 驗證方式皆為 REMOTE TEST REQUIRED | 區分為本地可測（C-01～C-17）與遠端（R-01～R-06）（§5） | 本設計補上本地 mock 可驗證的部分；真實瀏覽器預檢仍只能遠端驗證，SEC-07 結論不變 |

---

*本文件僅為設計，不修改 `index.ts`、不改測試、不推送。實作、測試擴充（C-01～C-17）、回歸計畫更新與部署，皆由後續階段依本文件執行，並以 §7 定案事項為前置。*

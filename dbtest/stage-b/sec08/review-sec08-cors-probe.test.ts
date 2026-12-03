// 獨立 CORS 探針（審查員自寫，不沿用實作員測試檔）。
// 只用 OPTIONS（204）與無 token POST（401）路徑——兩者皆在任何
// Supabase 呼叫之前，故不需 mock 後端即可驗證 CORS 標頭。
let captured: ((req: Request) => Promise<Response>) | null = null;
const realServe = Deno.serve;
(Deno as unknown as { serve: typeof Deno.serve }).serve = ((h: (req: Request) => Promise<Response>) => {
  captured = h;
  return { finished: Promise.resolve(), shutdown: () => Promise.resolve() };
}) as typeof Deno.serve;
await import("/home/hatch/workspace/dev/chasing/v0.2/supabase/functions/delete-account/index.ts");
Deno.serve = realServe;
if (!captured) throw new Error("handler 未攔截到");
const handler: (req: Request) => Promise<Response> = captured as (req: Request) => Promise<Response>;

function check(name: string, cond: boolean, extra = "") {
  console.log(`${cond ? "PASS" : "FAIL"} ${name}${extra ? " | " + extra : ""}`);
  if (!cond) throw new Error("probe failed: " + name);
}
async function call(method: string, origin?: string | null, extraHeaders: Record<string, string> = {}) {
  const headers: Record<string, string> = { ...extraHeaders };
  if (origin !== undefined && origin !== null) headers["Origin"] = origin;
  const res = await handler(new Request("http://127.0.0.1/delete-account", { method, headers }));
  return res;
}

// 1. 正式來源 OPTIONS：反射＋四標頭＋Max-Age＋Vary
{
  const r = await call("OPTIONS", "https://laicheukwan.github.io", {
    "Access-Control-Request-Method": "POST",
    "Access-Control-Request-Headers": "authorization, apikey, x-client-info, content-type",
  });
  check("P1 正式來源 OPTIONS 204", r.status === 204, `status=${r.status}`);
  check("P1 Allow-Origin 反射", r.headers.get("Access-Control-Allow-Origin") === "https://laicheukwan.github.io", r.headers.get("Access-Control-Allow-Origin") ?? "缺");
  check("P1 Allow-Headers 含 apikey 與 x-client-info", (r.headers.get("Access-Control-Allow-Headers") ?? "").includes("apikey") && (r.headers.get("Access-Control-Allow-Headers") ?? "").includes("x-client-info"), r.headers.get("Access-Control-Allow-Headers") ?? "缺");
  check("P1 Max-Age 86400", r.headers.get("Access-Control-Max-Age") === "86400", r.headers.get("Access-Control-Max-Age") ?? "缺");
  check("P1 Vary: Origin", r.headers.get("Vary") === "Origin", r.headers.get("Vary") ?? "缺");
}
// 2. 偽造主機三件套 OPTIONS：204 但無 Allow-Origin，有 Vary
for (const o of ["https://laicheukwan.github.io.evil.com", "https://evil-laicheukwan.github.io", "https://laicheukwan.github.io.attacker.com"]) {
  const r = await call("OPTIONS", o);
  check(`P2 偽造主機 ${o} 無 Allow-Origin`, r.status === 204 && r.headers.get("Access-Control-Allow-Origin") === null, `status=${r.status} ao=${r.headers.get("Access-Control-Allow-Origin")}`);
  check(`P2 偽造主機 ${o} 有 Vary`, r.headers.get("Vary") === "Origin");
}
// 3. userinfo 詭計 + http 降級 + 非預設埠 + null + *
for (const o of ["https://laicheukwan.github.io@evil.com", "http://laicheukwan.github.io", "https://laicheukwan.github.io:8443", "null", "*"]) {
  const r = await call("OPTIONS", o);
  check(`P3 拒絕來源 ${o} 無 Allow-Origin`, r.headers.get("Access-Control-Allow-Origin") === null, `ao=${r.headers.get("Access-Control-Allow-Origin")}`);
}
// 4. 大小寫／預設埠正規化：回小寫無埠值
for (const o of ["HTTPS://LAICHEUKWAN.GITHUB.IO", "https://laicheukwan.github.io:443"]) {
  const r = await call("OPTIONS", o);
  check(`P4 正規化 ${o}`, r.headers.get("Access-Control-Allow-Origin") === "https://laicheukwan.github.io", r.headers.get("Access-Control-Allow-Origin") ?? "缺");
}
// 5. 無 Origin：204，無 Allow-Origin，有 Vary
{
  const r = await call("OPTIONS", undefined);
  check("P5 無 Origin OPTIONS 204 無 Allow-Origin", r.status === 204 && r.headers.get("Access-Control-Allow-Origin") === null);
  check("P5 無 Origin 有 Vary", r.headers.get("Vary") === "Origin");
}
// 6. 開發來源開關關：無 Allow-Origin；開關開：反射；"TRUE" 不開
{
  Deno.env.delete("ALLOW_DEV_ORIGINS");
  let r = await call("OPTIONS", "http://localhost:8000");
  check("P6a 開發來源開關關拒絕", r.headers.get("Access-Control-Allow-Origin") === null);
  Deno.env.set("ALLOW_DEV_ORIGINS", "TRUE");
  r = await call("OPTIONS", "http://localhost:8000");
  check("P6b ALLOW_DEV_ORIGINS=TRUE 不開（精確比對）", r.headers.get("Access-Control-Allow-Origin") === null);
  Deno.env.set("ALLOW_DEV_ORIGINS", "true");
  r = await call("OPTIONS", "http://localhost:8000");
  check("P6c 開發來源開關開反射", r.headers.get("Access-Control-Allow-Origin") === "http://localhost:8000", r.headers.get("Access-Control-Allow-Origin") ?? "缺");
  r = await call("OPTIONS", "http://localhost:5500");
  check("P6d 5500 未列入拒絕", r.headers.get("Access-Control-Allow-Origin") === null);
  r = await call("OPTIONS", "https://localhost:8000");
  check("P6e 開發 https 拒絕", r.headers.get("Access-Control-Allow-Origin") === null);
  Deno.env.delete("ALLOW_DEV_ORIGINS");
}
// 7. 錯誤回應（401 無 token）帶 CORS：允許來源反射、拒絕來源無、無 Origin 有 Vary
// （先補齊伺服器設定環境變數，使流程走到 token 檢查而非 500 設定缺失）
{
  Deno.env.set("SUPABASE_URL", "http://127.0.0.1:1");
  Deno.env.set("SUPABASE_SERVICE_ROLE_KEY", "probe-dummy-service-key");
  Deno.env.set("AUDIT_HMAC_KEY", "probe-dummy-hmac-key");
  Deno.env.set("SUPABASE_PUBLISHABLE_KEY", "probe-dummy-publishable-key");
  const r = await call("POST", "https://laicheukwan.github.io");
  check("P7a 401 允許來源反射", r.status === 401 && r.headers.get("Access-Control-Allow-Origin") === "https://laicheukwan.github.io", `status=${r.status} ao=${r.headers.get("Access-Control-Allow-Origin")}`);
  check("P7a 401 有 Vary", r.headers.get("Vary") === "Origin");
  const r2 = await call("POST", "https://evil.example.com");
  check("P7b 401 拒絕來源無 Allow-Origin", r2.status === 401 && r2.headers.get("Access-Control-Allow-Origin") === null);
  check("P7b 401 拒絕來源有 Vary", r2.headers.get("Vary") === "Origin");
  const r3 = await call("POST", undefined);
  check("P7c 401 無 Origin 不被拒、有 Vary", r3.status === 401 && r3.headers.get("Vary") === "Origin", `status=${r3.status}`);
}
// 8. GET 405 亦帶 CORS（允許來源）
{
  const r = await call("GET", "https://laicheukwan.github.io");
  check("P8 GET 405 允許來源反射", r.status === 405 && r.headers.get("Access-Control-Allow-Origin") === "https://laicheukwan.github.io", `status=${r.status}`);
}
// 9. 實際回應不帶 Allow-Headers（設計 §4.1 移除）且無 Allow-Credentials
{
  const r = await call("POST", "https://laicheukwan.github.io");
  check("P9 實際回應無 Allow-Headers", r.headers.get("Access-Control-Allow-Headers") === null);
  check("P9 無 Allow-Credentials", r.headers.get("Access-Control-Allow-Credentials") === null);
}
console.log("獨立 CORS 探針全部通過");

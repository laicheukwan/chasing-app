// ============================================================
// 審查者獨立探針（B-FINAL-04，2026-12-03）：delete-account
// Edge Function 關鍵行為再驗證，不重用 B-FINAL-03 的測試檔。
// 做法：自建最小 mock Supabase 伺服器＋攔截 Deno.serve 取得
// 真實處理器；金鑰在請求處理時才讀取，故可在測試間開關。
// 執行：deno test --allow-env --allow-net --allow-read
//   dbtest/stage-b/finalqa/review-edge-probes.test.ts
// 探針：(1) 三種金鑰缺失皆 fail-closed 500 且未建立刪除任務；
// (2) body 偽造 avatar_paths／user_id 被忽略，Storage 只刪
// 伺服器端派生路徑；(3) validateAvatarPath 額外遍歷探針
// （原文抽取，非手抄）。
// ============================================================

function assert(cond: unknown, msg: string): asserts cond {
  if (!cond) throw new Error(`assert failed: ${msg}`);
}
function assertEquals<T>(actual: T, expected: T, msg: string): void {
  if (actual !== expected) {
    throw new Error(
      `assertEquals failed: ${msg}\n  actual:   ${JSON.stringify(actual)}\n  expected: ${JSON.stringify(expected)}`,
    );
  }
}

const USER_ID = "aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee";
const OTHER_ID = "ffffffff-1111-2222-3333-444444444444";
const HMAC_KEY = "review-probe-hmac-key";
const SERVICE_KEY = "review-probe-service-role-key";
const PUB_KEY = "review-probe-publishable-key";

let requests: { method: string; path: string; body: string }[] = [];
const mockHandler = async (req: Request): Promise<Response> => {
  const url = new URL(req.url);
  const path = url.pathname;
  let body = "";
  if (req.method !== "GET" && req.method !== "HEAD") {
    body = await req.text().catch(() => "");
  }
  requests.push({ method: req.method, path, body });
  const json = (data: unknown, status = 200) =>
    new Response(JSON.stringify(data), {
      status,
      headers: { "Content-Type": "application/json" },
    });
  if (req.method === "GET" && path === "/auth/v1/user") {
    return json({
      id: USER_ID,
      email: "review-probe@example.invalid",
      last_sign_in_at: new Date(Date.now() - 30_000).toISOString(),
      created_at: new Date().toISOString(),
    });
  }
  if (req.method === "POST" && path === "/auth/v1/logout") return json({});
  if (req.method === "DELETE" && path.startsWith("/auth/v1/admin/users/")) return json({});
  if (req.method === "POST" && path === "/rest/v1/rpc/start_deletion_job") {
    return json({
      job_id: "job-review-1",
      user_id: USER_ID,
      status: "started",
      attempts: 1,
      resumed: false,
      already_completed: false,
    });
  }
  if (req.method === "POST" && path === "/rest/v1/rpc/advance_deletion_job") {
    const b = JSON.parse(body || "{}") as Record<string, unknown>;
    return json({
      ok: true,
      job_id: (b["p_job_id"] as string | undefined) ?? "job-review-1",
      status: (b["p_new_status"] as string | null) ?? null,
      current_status: (b["p_expected_status"] as string | null) ?? null,
      error_code: null,
    });
  }
  if (req.method === "POST" && path === "/rest/v1/rpc/avatar_paths_for_user") {
    return json([`${USER_ID}/avatar.png`]);
  }
  if (req.method === "POST" && path === "/rest/v1/rpc/anonymize_user") {
    return json({ storage_paths_to_delete: [`${USER_ID}/avatar.png`] });
  }
  if (req.method === "GET" && path === "/rest/v1/account_deletion_jobs") {
    return json({ avatar_paths: [] });
  }
  if (req.method === "GET" && path === "/rest/v1/audit_log") return json([]);
  if (req.method === "POST" && path === "/rest/v1/audit_log") {
    return new Response("[]", { status: 201, headers: { "Content-Type": "application/json" } });
  }
  if (req.method === "DELETE" && path === "/storage/v1/object/avatars") return json([]);
  if (req.method === "POST" && path === "/storage/v1/object/list/avatars") return json([]);
  return json({});
};

const mockServer = Deno.serve({ hostname: "127.0.0.1", port: 0 }, mockHandler);
const mockPort = (mockServer.addr as Deno.NetAddr).port;

function setAllKeys(): void {
  Deno.env.set("SUPABASE_URL", `http://127.0.0.1:${mockPort}`);
  Deno.env.set("SUPABASE_SERVICE_ROLE_KEY", SERVICE_KEY);
  Deno.env.set("SUPABASE_PUBLISHABLE_KEY", PUB_KEY);
  Deno.env.set("AUDIT_HMAC_KEY", HMAC_KEY);
  Deno.env.set("AUDIT_HMAC_KEY_VERSION", "1");
}
setAllKeys();

const realServe = Deno.serve;
let capturedHandler: ((req: Request) => Promise<Response>) | null = null;
(Deno as unknown as { serve: unknown }).serve = ((handler: (req: Request) => Promise<Response>) => {
  capturedHandler = handler;
  return { finished: Promise.resolve(), shutdown: async () => {} };
}) as typeof Deno.serve;
await import("../../../supabase/functions/delete-account/index.ts");
Deno.serve = realServe;
assert(capturedHandler !== null, "index.ts 須呼叫 Deno.serve 註冊處理器");

function b64url(s: string): string {
  return btoa(s).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}
function freshJwt(): string {
  const payload = {
    sub: USER_ID,
    amr: [{ method: "password", timestamp: Math.floor(Date.now() / 1000) - 30 }],
  };
  return `${b64url(JSON.stringify({ alg: "none", typ: "JWT" }))}.${b64url(JSON.stringify(payload))}.sig`;
}
async function callHandler(body: unknown): Promise<{ status: number; text: string }> {
  const res = await capturedHandler!(
    new Request("http://localhost/functions/v1/delete-account", {
      method: "POST",
      headers: { "Content-Type": "application/json", "Authorization": `Bearer ${freshJwt()}` },
      body: JSON.stringify(body),
    }),
  );
  return { status: res.status, text: await res.text() };
}
function sawRpc(part: string): boolean {
  return requests.some((r) => r.path.includes(part));
}

// ---------- 探針 1：三種金鑰缺失皆 fail-closed ----------

Deno.test("review：缺 SERVICE_ROLE_KEY 時回 500，且未呼叫 start_deletion_job", async () => {
  requests = [];
  Deno.env.delete("SUPABASE_SERVICE_ROLE_KEY");
  try {
    const r = await callHandler({ idempotency_key: "review-missing-sr" });
    assertEquals(r.status, 500, `缺 service_role 須回 500，實得 ${r.status}：${r.text}`);
    assert(!sawRpc("/rpc/start_deletion_job"), "缺金鑰時不得建立刪除任務");
    assert(!r.text.includes(SERVICE_KEY), "錯誤回應不得洩漏金鑰");
  } finally {
    setAllKeys();
  }
});

Deno.test("review：缺 AUDIT_HMAC_KEY 時回 500，且未呼叫 start_deletion_job", async () => {
  requests = [];
  Deno.env.delete("AUDIT_HMAC_KEY");
  try {
    const r = await callHandler({ idempotency_key: "review-missing-hmac" });
    assertEquals(r.status, 500, `缺 HMAC 金鑰須回 500，實得 ${r.status}：${r.text}`);
    assert(!sawRpc("/rpc/start_deletion_job"), "缺金鑰時不得建立刪除任務");
  } finally {
    setAllKeys();
  }
});

Deno.test("review：缺 PUBLISHABLE_KEY（且無 ANON 後備）時回 500，且未呼叫 start_deletion_job", async () => {
  requests = [];
  Deno.env.delete("SUPABASE_PUBLISHABLE_KEY");
  Deno.env.delete("SUPABASE_ANON_KEY");
  try {
    const r = await callHandler({ idempotency_key: "review-missing-pub" });
    assertEquals(r.status, 500, `缺 publishable 須回 500，實得 ${r.status}：${r.text}`);
    assert(!sawRpc("/rpc/start_deletion_job"), "缺金鑰時不得建立刪除任務");
  } finally {
    setAllKeys();
  }
});

// ---------- 探針 2：body 偽造頭像路徑被忽略 ----------

Deno.test("review：body 偽造 avatar_paths／user_id 被忽略，Storage 只刪伺服器端派生路徑", async () => {
  requests = [];
  const forged = [
    `${OTHER_ID}/avatar.png`,
    "../../etc/passwd",
    `${USER_ID}/../${OTHER_ID}/avatar.png`,
    `${OTHER_ID}/..%2F..%2Fetc/passwd`,
  ];
  const r = await callHandler({
    idempotency_key: "review-forged-path",
    user_id: OTHER_ID,
    avatar_paths: forged,
    avatarPath: `${OTHER_ID}/avatar.png`,
  });
  assertEquals(r.status, 200, `偽造路徑請求須仍以本人身份完成，實得 ${r.status}：${r.text}`);
  const deletes = requests.filter(
    (q) => q.method === "DELETE" && q.path === "/storage/v1/object/avatars",
  );
  assert(deletes.length >= 1, "應至少有一次 Storage 刪除呼叫");
  for (const d of deletes) {
    assert(d.body.includes(`${USER_ID}/avatar.png`), "刪除須含伺服器端派生路徑");
    for (const f of forged) {
      assert(!d.body.includes(f), `Storage 刪除不得含偽造路徑：${f}`);
    }
    assert(!d.body.includes(OTHER_ID), "Storage 刪除不得含他人 UUID");
  }
  // 偽造路徑也不得被送進任何 RPC 參數。
  for (const q of requests) {
    for (const f of forged) {
      assert(!q.body.includes(f), `請求 ${q.method} ${q.path} 不得含偽造路徑：${f}`);
    }
  }
});

// ---------- 探針 3：validateAvatarPath 額外遍歷探針（原文抽取） ----------

const INDEX_SRC = await Deno.readTextFile(
  new URL("../../../supabase/functions/delete-account/index.ts", import.meta.url),
);
function extractFunction(src: string, name: string): string {
  let start = src.indexOf(`function ${name}(`);
  assert(start >= 0, `index.ts 找不到 function ${name}`);
  const brace = src.indexOf("{", start);
  let depth = 0;
  for (let i = brace; i < src.length; i++) {
    if (src[i] === "{") depth++;
    if (src[i] === "}") {
      depth--;
      if (depth === 0) return src.slice(start, i + 1);
    }
  }
  throw new Error(`function ${name} 大括號不配對`);
}
const fnSrc = extractFunction(INDEX_SRC, "validateAvatarPath");
// 剝除簽名型別註記：(userId: string, path: string): boolean → (userId, path)
const stripped = fnSrc
  .replace("function validateAvatarPath(userId: string, path: string): boolean", "function validateAvatarPath(userId, path)");
const validateAvatarPath = new Function(
  `${stripped}; return validateAvatarPath;`,
)() as (userId: string, path: string) => boolean;

Deno.test("review：validateAvatarPath 拒絕額外遍歷／越權／畸形路徑", () => {
  const bad: string[] = [
    `${USER_ID}/../${OTHER_ID}/avatar.png`,
    `${USER_ID}/..%2F..%2Fetc/passwd`,
    `${USER_ID}/sub/dir/avatar.png`,
    `${USER_ID}//avatar.png`,
    `${USER_ID}/avatar.png `,
    `${USER_ID}/avatar..png`,
    `${USER_ID}/`,
    `${USER_ID}/.`,
    `${USER_ID}/..`,
    `${USER_ID}\\avatar.png`,
    `${OTHER_ID}/avatar.png`,
    ` ${USER_ID}/avatar.png`,
    `/avatars/${USER_ID}/avatar.png`,
  ];
  for (const p of bad) {
    assertEquals(validateAvatarPath(USER_ID, p), false, `應拒絕：${JSON.stringify(p)}`);
  }
});

Deno.test("review：validateAvatarPath 接受本人合法單段檔名", () => {
  const good: string[] = [
    `${USER_ID}/avatar.png`,
    `${USER_ID}/a-b_c.d.png`,
    `${USER_ID}/avatar.PNG`,
    `${USER_ID}/a`,
  ];
  for (const p of good) {
    assertEquals(validateAvatarPath(USER_ID, p), true, `應接受：${JSON.stringify(p)}`);
  }
});

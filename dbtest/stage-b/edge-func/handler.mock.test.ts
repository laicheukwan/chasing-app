// ============================================================
// B-FINAL-03：delete-account Edge Function mock 測試
// 做法：攔截 Deno.serve 取得 index.ts 的請求處理器，再以本機
// mock Supabase HTTP 伺服器（127.0.0.1 臨時埠）回應 supabase-js
// 發出的 Auth／PostgREST／Storage 呼叫；全程無真實 Supabase、
// 無真實金鑰、無遠端寫入。
// 執行：deno test --allow-env --allow-net --allow-read dbtest/stage-b/edge-func/
// 覆蓋：六步順序（先撤銷 session 再 anonymize）、重認證、冪等
// 重放／重試、狀態機恢復、錯誤碼、頭像路徑與重試上限、金鑰
// 缺失 fail-closed、回應與日誌無敏感資訊洩漏。
// 限制：mock 不是真實 Supabase；amr／last_sign_in_at 是否在
// 真實重驗證時刷新、Admin API／Storage 真實行為、RLS 守衛，
// 一律列為 REMOTE TEST REQUIRED（見 README.md）。
// ============================================================

function assert(cond: unknown, msg: string): asserts cond {
  if (!cond) throw new Error(`assert failed: ${msg}`);
}

function assertEquals<T>(actual: T, expected: T, msg: string): void {
  if (actual !== expected) {
    throw new Error(`assertEquals failed: ${msg}\n  actual:   ${JSON.stringify(actual)}\n  expected: ${JSON.stringify(expected)}`);
  }
}

// ---------- 測試用假值（皆為虛構，非真實憑證／帳號） ----------

const USER_ID = "11111111-2222-3333-4444-555555555555";
const OTHER_USER_ID = "99999999-8888-7777-6666-555555555555";
const TEST_HMAC_KEY = "bfinal03-test-hmac-key";
const TEST_SERVICE_KEY = "bfinal03-test-service-role-key";
const TEST_PUB_KEY = "bfinal03-test-publishable-key";
const TEST_PASSWORD = "bfinal03-test-password-SECRET";
const SECRETS = [USER_ID, TEST_HMAC_KEY, TEST_SERVICE_KEY, TEST_PUB_KEY, TEST_PASSWORD];

function assertNoLeak(text: string, where: string): void {
  for (const s of SECRETS) {
    assert(!text.includes(s), `${where} 洩漏敏感資訊：${s.slice(0, 12)}…`);
  }
  assert(!text.includes("test-user@example.invalid"), `${where} 洩漏完整聯絡方式`);
}

// ---------- Mock Supabase ----------

interface MockConfig {
  lastSignInAt: string | null;
  jobStatus: string;
  alreadyCompleted: boolean;
  startError: string | null;
  avatarPaths: string[];
  anonymizePaths: string[];
  anonymizeAlreadyDone: boolean;
  avatarRemoveFails: boolean;
  snapshotUnreadable: boolean;
  snapshotPaths: string[];
  auditRows: unknown[];
  signOutFails: boolean;
  anonymizeError: string | null;
  deleteUserError: string | null;
  advanceErrorCode: string | null;
}

function defaultMock(): MockConfig {
  return {
    lastSignInAt: new Date(Date.now() - 30_000).toISOString(),
    jobStatus: "started",
    alreadyCompleted: false,
    startError: null,
    avatarPaths: [`${USER_ID}/avatar.png`],
    anonymizePaths: [`${USER_ID}/avatar.png`],
    anonymizeAlreadyDone: false,
    avatarRemoveFails: false,
    snapshotUnreadable: false,
    snapshotPaths: [],
    auditRows: [],
    signOutFails: false,
    anonymizeError: null,
    deleteUserError: null,
    advanceErrorCode: null,
  };
}

let mock: MockConfig = defaultMock();
let requests: { method: string; path: string; body: string }[] = [];

function resetMock(): void {
  mock = defaultMock();
  requests = [];
}

function reqIndex(pathPart: string, from = 0): number {
  return requests.findIndex((r, i) => i >= from && r.path.includes(pathPart));
}

function reqCount(pathPart: string): number {
  return requests.filter((r) => r.path.includes(pathPart)).length;
}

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
  // Auth：getUser（userClient）——回傳測試使用者（last_sign_in_at 由情境控制）。
  if (req.method === "GET" && path === "/auth/v1/user") {
    return json({
      id: USER_ID,
      email: "test-user@example.invalid",
      last_sign_in_at: mock.lastSignInAt,
      created_at: new Date().toISOString(),
    });
  }
  // Auth Admin signOut：admin.signOut(jwt, "global") 實際打
  // POST /auth/v1/logout?scope=global（見 auth-js GoTrueAdminApi），
  // 非 /admin/users/*；deleteUser 才打 DELETE /admin/users/{id}。
  if (req.method === "POST" && path === "/auth/v1/logout") {
    if (mock.signOutFails) return json({ message: "mock signout failed" }, 401);
    return json({});
  }
  // Auth Admin deleteUser：DELETE /auth/v1/admin/users/{id}。
  if (req.method === "DELETE" && path.startsWith("/auth/v1/admin/users/")) {
    if (mock.deleteUserError) return json({ message: mock.deleteUserError }, 500);
    return json({});
  }
  if (path.startsWith("/auth/v1/admin/") || (req.method === "DELETE" && path === "/auth/v1/user")) {
    return json({});
  }
  if (req.method === "POST" && path === "/rest/v1/rpc/start_deletion_job") {
    if (mock.startError) return json({ message: mock.startError }, 409);
    return json({
      job_id: "job-0001",
      user_id: USER_ID,
      status: mock.jobStatus,
      attempts: 1,
      resumed: false,
      already_completed: mock.alreadyCompleted,
    });
  }
  if (req.method === "POST" && path === "/rest/v1/rpc/advance_deletion_job") {
    const b = JSON.parse(body || "{}") as Record<string, unknown>;
    if (mock.advanceErrorCode) {
      return json({
        ok: false,
        job_id: (b["p_job_id"] as string | undefined) ?? "job-0001",
        status: null,
        current_status: mock.jobStatus,
        error_code: mock.advanceErrorCode,
      });
    }
    return json({
      ok: true,
      job_id: (b["p_job_id"] as string | undefined) ?? "job-0001",
      status: (b["p_new_status"] as string | null) ?? null,
      current_status: (b["p_expected_status"] as string | null) ?? null,
      error_code: null,
    });
  }
  if (req.method === "POST" && path === "/rest/v1/rpc/avatar_paths_for_user") {
    return json(mock.avatarPaths);
  }
  if (req.method === "POST" && path === "/rest/v1/rpc/anonymize_user") {
    if (mock.anonymizeError) return json({ message: mock.anonymizeError }, 400);
    if (mock.anonymizeAlreadyDone) return json({ message: "找不到使用者檔案" }, 400);
    return json({ storage_paths_to_delete: mock.anonymizePaths });
  }
  if (req.method === "GET" && path === "/rest/v1/account_deletion_jobs") {
    if (mock.snapshotUnreadable) return json({ message: "mock row read failed" }, 500);
    // .single() 要求物件回應（Accept: application/vnd.pgrst.object+json）。
    if ((req.headers.get("accept") ?? "").includes("vnd.pgrst.object+json")) {
      return json({ avatar_paths: mock.snapshotPaths });
    }
    return json([{ avatar_paths: mock.snapshotPaths }]);
  }
  if (req.method === "GET" && path === "/rest/v1/audit_log") {
    return json(mock.auditRows);
  }
  if (req.method === "POST" && path === "/rest/v1/audit_log") {
    return new Response("[]", { status: 201, headers: { "Content-Type": "application/json" } });
  }
  // Storage remove：storage-js 以 DELETE 打 /storage/v1/object/{bucket}，
  // body 為 { prefixes: [...] }（見 storage-js StorageFileApi.remove）。
  if (req.method === "DELETE" && path === "/storage/v1/object/avatars") {
    if (mock.avatarRemoveFails) return json({ message: "mock storage failure" }, 500);
    return json([]);
  }
  if (req.method === "POST" && path === "/storage/v1/object/list/avatars") {
    return json([]);
  }
  return json({});
};

// ---------- 啟動 mock 伺服器、攔截 Deno.serve、載入 Edge Function ----------

const mockServer = Deno.serve({ hostname: "127.0.0.1", port: 0 }, mockHandler);
const mockPort = (mockServer.addr as Deno.NetAddr).port;

Deno.env.set("SUPABASE_URL", `http://127.0.0.1:${mockPort}`);
Deno.env.set("SUPABASE_SERVICE_ROLE_KEY", TEST_SERVICE_KEY);
Deno.env.set("SUPABASE_PUBLISHABLE_KEY", TEST_PUB_KEY);
Deno.env.set("AUDIT_HMAC_KEY", TEST_HMAC_KEY);
Deno.env.set("AUDIT_HMAC_KEY_VERSION", "1");

const realServe = Deno.serve;
let capturedHandler: ((req: Request) => Promise<Response>) | null = null;
(Deno as unknown as { serve: unknown }).serve = ((handler: (req: Request) => Promise<Response>) => {
  capturedHandler = handler;
  return { finished: Promise.resolve(), shutdown: async () => {} };
}) as typeof Deno.serve;
await import("../../../supabase/functions/delete-account/index.ts");
Deno.serve = realServe;
assert(capturedHandler !== null, "index.ts 須呼叫 Deno.serve 註冊處理器");

// ---------- 呼叫工具 ----------

function b64url(s: string): string {
  return btoa(s).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

function makeJwt(amrTsSec: number | null, method = "password"): string {
  const payload: Record<string, unknown> = { sub: USER_ID };
  if (amrTsSec !== null) payload["amr"] = [{ method, timestamp: amrTsSec }];
  return `${b64url(JSON.stringify({ alg: "none", typ: "JWT" }))}.${b64url(JSON.stringify(payload))}.sig`;
}

const freshJwt = (): string => makeJwt(Math.floor(Date.now() / 1000) - 30);

interface CallResult {
  status: number;
  text: string;
  json: Record<string, unknown>;
  headers: Headers;
}

async function callHandler(opts: {
  token?: string;
  body?: unknown;
  method?: string;
  // SEC08-04 擴充：CORS 測試須設定 Origin／預檢標頭，並讀取回應標頭。
  origin?: string;
  requestHeaders?: Record<string, string>;
}): Promise<CallResult> {
  const headers: Record<string, string> = { "Content-Type": "application/json" };
  if (opts.token !== undefined) headers["Authorization"] = `Bearer ${opts.token}`;
  if (opts.origin !== undefined) headers["Origin"] = opts.origin;
  if (opts.requestHeaders) Object.assign(headers, opts.requestHeaders);
  const res = await capturedHandler!(
    new Request("http://localhost/functions/v1/delete-account", {
      method: opts.method ?? "POST",
      headers,
      body: opts.body === undefined ? undefined : JSON.stringify(opts.body),
    }),
  );
  const text = await res.text();
  let j: Record<string, unknown> = {};
  try {
    j = JSON.parse(text) as Record<string, unknown>;
  } catch {
    // 非 JSON 回應（如 204）保持空物件。
  }
  return { status: res.status, text, json: j, headers: res.headers };
}

// CORS 斷言小工具：允許來源須反射正規化 origin、帶 Vary；
// 拒絕來源須無 Allow-Origin、仍帶 Vary。
function assertAllowedOrigin(h: Headers, expected: string, where: string): void {
  assertEquals(h.get("Access-Control-Allow-Origin"), expected, `${where} 須反射 Allow-Origin: ${expected}`);
  assertEquals(h.get("Vary"), "Origin", `${where} 須帶 Vary: Origin`);
}

function assertNoAllowOrigin(h: Headers, where: string): void {
  assertEquals(h.get("Access-Control-Allow-Origin"), null, `${where} 不得帶 Allow-Origin`);
  assertEquals(h.get("Vary"), "Origin", `${where} 須帶 Vary: Origin`);
}

const PROD_ORIGIN = "https://laicheukwan.github.io";

// ---------- 六步順序＋快樂路徑 ----------

Deno.test("mock：快樂路徑六步完成，順序為 start→撤銷 session→anonymize→刪 Auth→刪頭像→稽核", async () => {
  resetMock();
  const r = await callHandler({ token: freshJwt(), body: { idempotency_key: "key-happy" } });
  assertEquals(r.status, 200, `快樂路徑須回 200，實得 ${r.status}：${r.text}`);
  assertEquals(r.json["ok"], true, "快樂路徑 ok 須為 true");
  assertEquals(r.json["status"], "completed", "快樂路徑狀態須為 completed");
  assertEquals(r.json["avatar_pending_manual"], false, "快樂路徑頭像不應待人工清理");
  assertNoLeak(r.text, "快樂路徑回應");

  const iStart = reqIndex("/rpc/start_deletion_job");
  const iSignOut = reqIndex("/auth/v1/logout");
  const iAnonymize = reqIndex("/rpc/anonymize_user");
  const iDeleteUser = reqIndex("/auth/v1/admin/");
  const iRemove = reqIndex("/storage/v1/object/avatars");
  assert(iStart >= 0 && iSignOut > iStart, "start 須在撤銷 session 之前");
  assert(iAnonymize > iSignOut, "撤銷 session 須在 anonymize 之前（F-12 預防）");
  assert(iDeleteUser > iAnonymize, "刪 Auth 須在 anonymize 之後");
  assert(iRemove > iDeleteUser, "刪頭像須在刪 Auth 之後");
  assertEquals(reqCount("/rpc/advance_deletion_job"), 5, "六步流程須推進 5 次（sessions／anonymize／auth／avatar／completed）");
});

Deno.test("mock：無冪等鍵時伺服器端產生金鑰，仍可完成", async () => {
  resetMock();
  const r = await callHandler({ token: freshJwt(), body: {} });
  assertEquals(r.status, 200, `無冪等鍵須回 200，實得 ${r.status}：${r.text}`);
  assertEquals(r.json["status"], "completed", "無冪等鍵仍須完成");
});

// ---------- 重認證 ----------

Deno.test("mock：再驗證過期（amr＋last_sign_in_at 皆逾 10 分鐘）回 403，且不建立任務", async () => {
  resetMock();
  mock.lastSignInAt = new Date(Date.now() - 11 * 60_000).toISOString();
  const oldJwt = makeJwt(Math.floor(Date.now() / 1000) - 11 * 60);
  const r = await callHandler({ token: oldJwt, body: { idempotency_key: "key-old" } });
  assertEquals(r.status, 403, `過期再驗證須回 403，實得 ${r.status}：${r.text}`);
  assertEquals(r.json["error"], "REAUTH_REQUIRED", "過期再驗證錯誤碼須為 REAUTH_REQUIRED");
  assertEquals(reqIndex("/rpc/start_deletion_job"), -1, "再驗證失敗不得建立任務（不做任何寫入）");
});

Deno.test("mock：再驗證缺失（無 amr、無 last_sign_in_at）回 403", async () => {
  resetMock();
  mock.lastSignInAt = null;
  const r = await callHandler({ token: makeJwt(null), body: { idempotency_key: "key-none" } });
  assertEquals(r.status, 403, `缺失再驗證須回 403，實得 ${r.status}：${r.text}`);
  assertEquals(r.json["error"], "REAUTH_REQUIRED", "缺失再驗證錯誤碼須為 REAUTH_REQUIRED");
});

Deno.test("mock：無 Authorization token 回 401 REAUTH_REQUIRED", async () => {
  resetMock();
  const r = await callHandler({ body: { idempotency_key: "key-notoken" } });
  assertEquals(r.status, 401, `無 token 須回 401，實得 ${r.status}：${r.text}`);
  assertEquals(r.json["error"], "REAUTH_REQUIRED", "無 token 錯誤碼須為 REAUTH_REQUIRED");
});

Deno.test("mock：非 POST 回 405、OPTIONS 回 204", async () => {
  resetMock();
  const get = await callHandler({ token: freshJwt(), method: "GET" });
  assertEquals(get.status, 405, "GET 須回 405");
  assertEquals(get.json["error"], "JOB_START_FAILED", "GET 錯誤碼須為 JOB_START_FAILED");
  const opt = await callHandler({ method: "OPTIONS" });
  assertEquals(opt.status, 204, "OPTIONS 須回 204");
});

// ---------- 冪等 ----------

Deno.test("mock：已完成任務重放直接回成功，不重跑任何刪除步驟", async () => {
  resetMock();
  mock.jobStatus = "completed";
  mock.alreadyCompleted = true;
  const r = await callHandler({ token: freshJwt(), body: { idempotency_key: "key-done" } });
  assertEquals(r.status, 200, `重放須回 200，實得 ${r.status}：${r.text}`);
  assertEquals(r.json["already_completed"], true, "重放須標示 already_completed");
  assertEquals(reqIndex("/rpc/anonymize_user"), -1, "重放不得重跑 anonymize");
  assertEquals(reqIndex("/auth/v1/admin/"), -1, "重放不得重呼叫 Admin API");
  assertEquals(reqIndex("/storage/v1/object/avatars"), -1, "重放不得重刪頭像");
});

Deno.test("mock：anonymize 回「已匿名化」視為成功、繼續刪 Auth（冪等重試）", async () => {
  resetMock();
  mock.anonymizeAlreadyDone = true;
  const r = await callHandler({ token: freshJwt(), body: { idempotency_key: "key-retry" } });
  assertEquals(r.status, 200, `anonymize 已完成重試須回 200，實得 ${r.status}：${r.text}`);
  assertEquals(r.json["status"], "completed", "anonymize 已完成重試須走到 completed");
  assert(reqIndex("/auth/v1/admin/") >= 0, "anonymize 已完成時仍須刪 Auth");
});

// ---------- 並行／錯誤碼 ----------

Deno.test("mock：進行中任務回 409 DELETION_IN_PROGRESS", async () => {
  resetMock();
  mock.startError = "DELETION_IN_PROGRESS：帳號刪除進行中，請稍候";
  const r = await callHandler({ token: freshJwt(), body: { idempotency_key: "key-other" } });
  assertEquals(r.status, 409, `並行請求須回 409，實得 ${r.status}：${r.text}`);
  assertEquals(r.json["error"], "DELETION_IN_PROGRESS", "並行錯誤碼須為 DELETION_IN_PROGRESS");
});

// ---------- 頭像路徑、重試、狀態機恢復 ----------

Deno.test("mock：前端傳入他人 user_id／頭像路徑一律忽略，只刪 JWT 使用者自己的頭像", async () => {
  resetMock();
  const r = await callHandler({
    token: freshJwt(),
    body: {
      idempotency_key: "key-spoof",
      user_id: OTHER_USER_ID,
      avatar_paths: [`${OTHER_USER_ID}/avatar.png`, `${OTHER_USER_ID}/../secret.png`],
    },
  });
  assertEquals(r.status, 200, `偽造欄位請求須回 200，實得 ${r.status}：${r.text}`);
  assertNoLeak(r.text, "偽造欄位回應");
  assert(!r.text.includes(OTHER_USER_ID), "回應不得含偽造的他人 UUID");
  const removeReq = requests.find((x) => x.path === "/storage/v1/object/avatars");
  assert(removeReq !== undefined, "須呼叫 Storage 刪檔");
  assert(removeReq.body.includes(USER_ID), "刪檔路徑須為 JWT 使用者的路徑");
  assert(!removeReq.body.includes(OTHER_USER_ID), "刪檔路徑不得含他人 UUID／路徑");
});

Deno.test("mock：頭像刪檔失敗重試一次（共 2 次），仍失敗轉 avatar_pending_manual、帳號刪除不撤銷", async () => {
  resetMock();
  mock.avatarRemoveFails = true;
  const r = await callHandler({ token: freshJwt(), body: { idempotency_key: "key-avfail" } });
  assertEquals(r.status, 200, `頭像失敗仍須回 200（帳號已刪），實得 ${r.status}：${r.text}`);
  assertEquals(r.json["status"], "completed", "頭像失敗時帳號刪除本身仍須完成");
  assertEquals(r.json["avatar_pending_manual"], true, "頭像失敗須標示 avatar_pending_manual");
  assertEquals(reqCount("/storage/v1/object/avatars"), 2, "頭像刪檔須恰好嘗試 2 次（首次＋重試一次）");
  const auditInserts = requests.filter(
    (x) => x.path === "/rest/v1/audit_log" && x.body.includes("avatar_delete_failed"),
  );
  assertEquals(auditInserts.length, 1, "頭像失敗須寫一筆 avatar_delete_failed 稽核");
  assertNoLeak(auditInserts[0].body, "avatar_delete_failed 稽核寫入");
  assert(!auditInserts[0].body.includes(USER_ID), "稽核寫入不得含原始 UUID");
});

Deno.test("mock：從 auth_deleted 恢復且快照讀不到時，絕不靜默視為無頭像，轉 avatar_pending_manual", async () => {
  resetMock();
  mock.jobStatus = "auth_deleted";
  mock.snapshotUnreadable = true;
  const r = await callHandler({ token: freshJwt(), body: { idempotency_key: "key-resume" } });
  assertEquals(r.status, 200, `快照未知恢復須回 200，實得 ${r.status}：${r.text}`);
  assertEquals(r.json["avatar_pending_manual"], true, "快照未知時須轉 avatar_pending_manual");
  assertEquals(reqCount("/storage/v1/object/avatars"), 0, "快照未知時不得呼叫刪檔（無法確認是否刪過）");
});

Deno.test("mock：從 auth_deleted 恢復且快照有效時，以任務列快照刪檔（F-R1 重試路徑）", async () => {
  resetMock();
  mock.jobStatus = "auth_deleted";
  mock.snapshotPaths = [`${USER_ID}/old-avatar.png`];
  const r = await callHandler({ token: freshJwt(), body: { idempotency_key: "key-resume2" } });
  assertEquals(r.status, 200, `快照有效恢復須回 200，實得 ${r.status}：${r.text}`);
  assertEquals(r.json["avatar_pending_manual"], false, "快照有效且刪檔成功不應待人工清理");
  const removeReq = requests.find((x) => x.path === "/storage/v1/object/avatars");
  assert(removeReq !== undefined, "恢復時須以快照刪檔");
  assert(removeReq.body.includes("old-avatar.png"), "恢復刪檔須用任務列快照路徑");
  assertEquals(reqIndex("/rpc/anonymize_user"), -1, "恢復時不得重跑 anonymize");
  assertEquals(reqIndex("/rpc/avatar_paths_for_user"), -1, "恢復時不得重跑路徑派生（anonymize 後恆為空）");
});

// ---------- 各步驟錯誤碼（fail-closed：失敗步驟之後不執行） ----------

Deno.test("mock：撤銷 session 失敗回 500 SESSION_REVOKE_FAILED，且不呼叫 anonymize", async () => {
  resetMock();
  mock.signOutFails = true;
  const r = await callHandler({ token: freshJwt(), body: { idempotency_key: "key-signout" } });
  assertEquals(r.status, 500, `撤銷失敗須回 500，實得 ${r.status}：${r.text}`);
  assertEquals(r.json["error"], "SESSION_REVOKE_FAILED", "撤銷失敗錯誤碼須為 SESSION_REVOKE_FAILED");
  assertEquals(reqIndex("/rpc/anonymize_user"), -1, "撤銷失敗不得呼叫 anonymize");
  assertEquals(reqIndex("/auth/v1/admin/"), -1, "撤銷失敗不得刪 Auth");
});

Deno.test("mock：anonymize 非冪等失敗回 500 ANONYMIZE_FAILED，且不刪 Auth、不刪頭像", async () => {
  resetMock();
  mock.anonymizeError = "mock anonymize boom";
  const r = await callHandler({ token: freshJwt(), body: { idempotency_key: "key-anonfail" } });
  assertEquals(r.status, 500, `anonymize 失敗須回 500，實得 ${r.status}：${r.text}`);
  assertEquals(r.json["error"], "ANONYMIZE_FAILED", "anonymize 失敗錯誤碼須為 ANONYMIZE_FAILED");
  assertEquals(reqIndex("/auth/v1/admin/"), -1, "anonymize 失敗不得刪 Auth");
  assertEquals(reqIndex("/storage/v1/object/avatars"), -1, "anonymize 失敗不得刪頭像");
});

Deno.test("mock：刪 Auth 失敗回 500 AUTH_DELETE_FAILED，且不刪頭像（不得重跑 anonymize）", async () => {
  resetMock();
  mock.deleteUserError = "mock foreign key violation";
  const r = await callHandler({ token: freshJwt(), body: { idempotency_key: "key-authfail" } });
  assertEquals(r.status, 500, `刪 Auth 失敗須回 500，實得 ${r.status}：${r.text}`);
  assertEquals(r.json["error"], "AUTH_DELETE_FAILED", "刪 Auth 失敗錯誤碼須為 AUTH_DELETE_FAILED");
  assertEquals(reqCount("/rpc/anonymize_user"), 1, "刪 Auth 失敗不得重跑 anonymize（只呼叫一次）");
  assertEquals(reqIndex("/storage/v1/object/avatars"), -1, "刪 Auth 失敗不得刪頭像");
});

Deno.test("mock：推進衝突只回 409 DELETION_IN_PROGRESS，非法推進回 500 JOB_START_FAILED", async () => {
  resetMock();
  mock.advanceErrorCode = "STATUS_CONFLICT";
  const conflict = await callHandler({ token: freshJwt(), body: { idempotency_key: "key-conflict" } });
  assertEquals(conflict.status, 409, `推進衝突須回 409，實得 ${conflict.status}：${conflict.text}`);
  assertEquals(conflict.json["error"], "DELETION_IN_PROGRESS", "推進衝突錯誤碼須為 DELETION_IN_PROGRESS");

  resetMock();
  mock.advanceErrorCode = "INVALID_TRANSITION";
  const invalid = await callHandler({ token: freshJwt(), body: { idempotency_key: "key-invalid" } });
  assertEquals(invalid.status, 500, `非法推進須回 500，實得 ${invalid.status}：${invalid.text}`);
  assertEquals(invalid.json["error"], "JOB_START_FAILED", "非法推進不得誤報為刪除進行中");
});

// ---------- 金鑰缺失 fail-closed ----------

Deno.test("mock：缺 AUDIT_HMAC_KEY 時 fail-closed，回 500 且不建立任務", async () => {
  resetMock();
  Deno.env.delete("AUDIT_HMAC_KEY");
  try {
    const r = await callHandler({ token: freshJwt(), body: { idempotency_key: "key-nohmac" } });
    assertEquals(r.status, 500, `缺 HMAC 金鑰須回 500，實得 ${r.status}：${r.text}`);
    assertEquals(r.json["error"], "JOB_START_FAILED", "缺 HMAC 金鑰錯誤碼須為 JOB_START_FAILED");
    assertEquals(reqIndex("/rpc/start_deletion_job"), -1, "缺 HMAC 金鑰不得建立任務");
    assertNoLeak(r.text, "缺 HMAC 金鑰回應");
  } finally {
    Deno.env.set("AUDIT_HMAC_KEY", TEST_HMAC_KEY);
  }
});

Deno.test("mock：缺 publishable key 時 fail-closed，不 fallback service_role key", async () => {
  resetMock();
  Deno.env.delete("SUPABASE_PUBLISHABLE_KEY");
  Deno.env.delete("SUPABASE_ANON_KEY");
  try {
    const r = await callHandler({ token: freshJwt(), body: { idempotency_key: "key-nopub" } });
    assertEquals(r.status, 500, `缺 publishable key 須回 500，實得 ${r.status}：${r.text}`);
    assertEquals(r.json["error"], "JOB_START_FAILED", "缺 publishable key 錯誤碼須為 JOB_START_FAILED");
    assertEquals(reqIndex("/rpc/start_deletion_job"), -1, "缺 publishable key 不得建立任務");
  } finally {
    Deno.env.set("SUPABASE_PUBLISHABLE_KEY", TEST_PUB_KEY);
  }
});

Deno.test("mock：缺 service_role key 時 fail-closed，回 500", async () => {
  resetMock();
  Deno.env.delete("SUPABASE_SERVICE_ROLE_KEY");
  try {
    const r = await callHandler({ token: freshJwt(), body: { idempotency_key: "key-nosvc" } });
    assertEquals(r.status, 500, `缺 service_role key 須回 500，實得 ${r.status}：${r.text}`);
    assertEquals(r.json["error"], "JOB_START_FAILED", "缺 service_role key 錯誤碼須為 JOB_START_FAILED");
  } finally {
    Deno.env.set("SUPABASE_SERVICE_ROLE_KEY", TEST_SERVICE_KEY);
  }
});

// ---------- 無洩漏（回應＋日誌） ----------

Deno.test("mock：快樂路徑的日誌不含密碼、token、金鑰、原始 UUID、完整聯絡方式", async () => {
  resetMock();
  const seen: string[] = [];
  const origLog = console.log;
  const origErr = console.error;
  console.log = (...a: unknown[]) => {
    seen.push(a.map(String).join(" "));
  };
  console.error = (...a: unknown[]) => {
    seen.push(a.map(String).join(" "));
  };
  try {
    const r = await callHandler({ token: freshJwt(), body: { idempotency_key: "key-log" } });
    assertEquals(r.status, 200, "日誌檢查前置：快樂路徑須成功");
  } finally {
    console.log = origLog;
    console.error = origErr;
  }
  assert(seen.length > 0, "快樂路徑須有日誌可供檢查");
  for (const line of seen) {
    assertNoLeak(line, "日誌");
    assert(!line.includes(TEST_PASSWORD), "日誌不得含密碼");
  }
  // B-FINAL-03 修復驗證：mock 的 getUser 恆成功（舊 token 仍可驗證），
  // 日誌須如實寫「仍可驗證」，不得寫反為「已失效」。
  assert(
    seen.some((l) => l.includes("still verifies")),
    `getUser 成功時日誌須寫 still verifies，實得：${seen.join(" | ")}`,
  );
  assert(
    !seen.some((l) => l.includes("old token invalidated")),
    "getUser 成功時日誌不得寫 old token invalidated",
  );
});

// ---------- CORS（V02-SEC-08 SEC08-04，設計見 sec08/04-cors-design.md §5.2） ----------
// 本地 deno mock 測試：驗證白名單反射、Vary、OPTIONS 標頭與無副作用。
// 真實瀏覽器預檢與遠端行為不在此覆蓋，列為 REMOTE TEST REQUIRED R-01～R-06。
// 實際回應不得帶 Allow-Headers（D-CORS-05：只用於 OPTIONS），以下
// 快樂路徑與錯誤回應案例一併鎖住此點。

Deno.test("CORS-01：正式來源 POST 快樂路徑，六步照常完成且反射 Allow-Origin", async () => {
  resetMock();
  const r = await callHandler({ token: freshJwt(), body: { idempotency_key: "key-c01" }, origin: PROD_ORIGIN });
  assertEquals(r.status, 200, `C-01 須回 200，實得 ${r.status}：${r.text}`);
  assertEquals(r.json["status"], "completed", "C-01 六步須照常完成");
  assertAllowedOrigin(r.headers, PROD_ORIGIN, "C-01");
  assertEquals(r.headers.get("Access-Control-Allow-Headers"), null, "C-01 實際回應不得帶 Allow-Headers");
});

Deno.test("CORS-02：正式來源 OPTIONS 預檢回 204，標頭齊全", async () => {
  resetMock();
  const r = await callHandler({
    method: "OPTIONS",
    origin: PROD_ORIGIN,
    requestHeaders: {
      "Access-Control-Request-Method": "POST",
      "Access-Control-Request-Headers": "authorization, x-client-info, apikey, content-type",
    },
  });
  assertEquals(r.status, 204, `C-02 須回 204，實得 ${r.status}`);
  assertAllowedOrigin(r.headers, PROD_ORIGIN, "C-02");
  assertEquals(
    r.headers.get("Access-Control-Allow-Headers"),
    "authorization, x-client-info, apikey, content-type",
    "C-02 Allow-Headers 須含四項",
  );
  assertEquals(r.headers.get("Access-Control-Allow-Methods"), "POST, OPTIONS", "C-02 Allow-Methods 須為 POST, OPTIONS");
  assertEquals(r.headers.get("Access-Control-Max-Age"), "86400", "C-02 Max-Age 須為 86400");
});

Deno.test("CORS-03：開發來源（開關開）POST 反射 localhost 與 127.0.0.1", async () => {
  resetMock();
  Deno.env.set("ALLOW_DEV_ORIGINS", "true");
  try {
    for (const dev of ["http://localhost:8000", "http://127.0.0.1:8000"]) {
      resetMock();
      const r = await callHandler({ token: freshJwt(), body: { idempotency_key: "key-c03" }, origin: dev });
      assertEquals(r.status, 200, `C-03 ${dev} 須回 200，實得 ${r.status}：${r.text}`);
      assertAllowedOrigin(r.headers, dev, `C-03 ${dev}`);
    }
  } finally {
    Deno.env.delete("ALLOW_DEV_ORIGINS");
  }
});

Deno.test("CORS-04：開發來源（開關關）POST 業務照常但無 Allow-Origin", async () => {
  resetMock();
  Deno.env.delete("ALLOW_DEV_ORIGINS");
  const off = await callHandler({ token: freshJwt(), body: { idempotency_key: "key-c04a" }, origin: "http://localhost:8000" });
  assertEquals(off.status, 200, `C-04 開關未設須業務照常回 200，實得 ${off.status}：${off.text}`);
  assertNoAllowOrigin(off.headers, "C-04 開關未設");

  resetMock();
  Deno.env.set("ALLOW_DEV_ORIGINS", "false");
  try {
    const f = await callHandler({ token: freshJwt(), body: { idempotency_key: "key-c04b" }, origin: "http://localhost:8000" });
    assertEquals(f.status, 200, `C-04 開關 false 須業務照常回 200，實得 ${f.status}：${f.text}`);
    assertNoAllowOrigin(f.headers, "C-04 開關 false");
  } finally {
    Deno.env.delete("ALLOW_DEV_ORIGINS");
  }
});

Deno.test("CORS-05：偽造主機三件套皆拒絕反射，業務狀態碼不變", async () => {
  const spoofs = [
    "https://laicheukwan.github.io.evil.com",
    "https://evil-laicheukwan.github.io",
    "https://laicheukwan.github.io.attacker.com",
  ];
  for (const origin of spoofs) {
    resetMock();
    const r = await callHandler({ token: freshJwt(), body: { idempotency_key: "key-c05" }, origin });
    assertEquals(r.status, 200, `C-05 ${origin} 業務須照常回 200，實得 ${r.status}：${r.text}`);
    assertNoAllowOrigin(r.headers, `C-05 ${origin}`);
  }
});

Deno.test("CORS-06：開發埠號未列入（3000／5500／8080／無埠）皆拒絕反射", async () => {
  const ports = [
    "http://localhost:3000",
    "http://localhost:5500",
    "http://localhost:8080",
    "http://localhost",
  ];
  for (const origin of ports) {
    resetMock();
    const r = await callHandler({ token: freshJwt(), body: { idempotency_key: "key-c06" }, origin });
    assertEquals(r.status, 200, `C-06 ${origin} 業務須照常回 200，實得 ${r.status}：${r.text}`);
    assertNoAllowOrigin(r.headers, `C-06 ${origin}`);
  }
});

Deno.test("CORS-07：開發來源 https 拒絕反射（開發只允 http，開關開亦然）", async () => {
  resetMock();
  Deno.env.set("ALLOW_DEV_ORIGINS", "true");
  try {
    const r = await callHandler({ token: freshJwt(), body: { idempotency_key: "key-c07" }, origin: "https://localhost:8000" });
    assertEquals(r.status, 200, `C-07 業務須照常回 200，實得 ${r.status}：${r.text}`);
    assertNoAllowOrigin(r.headers, "C-07 https://localhost:8000");
  } finally {
    Deno.env.delete("ALLOW_DEV_ORIGINS");
  }
});

Deno.test("CORS-08：userinfo 詭計拒絕反射（解析後 host 為 evil.com）", async () => {
  resetMock();
  const r = await callHandler({
    token: freshJwt(),
    body: { idempotency_key: "key-c08" },
    origin: "https://laicheukwan.github.io@evil.com",
  });
  assertEquals(r.status, 200, `C-08 業務須照常回 200，實得 ${r.status}：${r.text}`);
  assertNoAllowOrigin(r.headers, "C-08 userinfo 詭計");
});

Deno.test("CORS-09：大小寫與預設埠正規化，回正規化後小寫、無埠值", async () => {
  const cases = [
    "HTTPS://LAICHEUKWAN.GITHUB.IO",
    "https://laicheukwan.github.io:443",
  ];
  for (const origin of cases) {
    resetMock();
    const r = await callHandler({ token: freshJwt(), body: { idempotency_key: "key-c09" }, origin });
    assertEquals(r.status, 200, `C-09 ${origin} 須回 200，實得 ${r.status}：${r.text}`);
    assertAllowedOrigin(r.headers, PROD_ORIGIN, `C-09 ${origin}`);
  }
});

Deno.test("CORS-10：null 與 file:// 來源拒絕反射，業務狀態碼不變", async () => {
  resetMock();
  const n = await callHandler({ token: freshJwt(), body: { idempotency_key: "key-c10a" }, origin: "null" });
  assertEquals(n.status, 200, `C-10 null 業務須照常回 200，實得 ${n.status}：${n.text}`);
  assertNoAllowOrigin(n.headers, "C-10 null");

  resetMock();
  const f = await callHandler({ token: freshJwt(), body: { idempotency_key: "key-c10b" }, origin: "file://" });
  assertEquals(f.status, 200, `C-10 file:// 業務須照常回 200，實得 ${f.status}：${f.text}`);
  assertNoAllowOrigin(f.headers, "C-10 file://");
});

Deno.test("CORS-11：無 Origin（curl 情境）照常執行，無 Allow-Origin、有 Vary", async () => {
  resetMock();
  const r = await callHandler({ token: freshJwt(), body: { idempotency_key: "key-c11" } });
  assertEquals(r.status, 200, `C-11 無 Origin 須回 200，實得 ${r.status}：${r.text}`);
  assertNoAllowOrigin(r.headers, "C-11 無 Origin");
});

Deno.test("CORS-12：錯誤回應帶 CORS（允許來源）：401／403／405 狀態與錯誤碼不變且反射", async () => {
  // (a) 無 token → 401
  resetMock();
  const noToken = await callHandler({ body: { idempotency_key: "key-c12a" }, origin: PROD_ORIGIN });
  assertEquals(noToken.status, 401, `C-12(a) 須回 401，實得 ${noToken.status}`);
  assertEquals(noToken.json["error"], "REAUTH_REQUIRED", "C-12(a) 錯誤碼須為 REAUTH_REQUIRED");
  assertAllowedOrigin(noToken.headers, PROD_ORIGIN, "C-12(a)");

  // (b) 再驗證過期 → 403
  resetMock();
  mock.lastSignInAt = new Date(Date.now() - 11 * 60_000).toISOString();
  const oldJwt = makeJwt(Math.floor(Date.now() / 1000) - 11 * 60);
  const expired = await callHandler({ token: oldJwt, body: { idempotency_key: "key-c12b" }, origin: PROD_ORIGIN });
  assertEquals(expired.status, 403, `C-12(b) 須回 403，實得 ${expired.status}`);
  assertEquals(expired.json["error"], "REAUTH_REQUIRED", "C-12(b) 錯誤碼須為 REAUTH_REQUIRED");
  assertAllowedOrigin(expired.headers, PROD_ORIGIN, "C-12(b)");

  // (c) GET → 405
  resetMock();
  const get = await callHandler({ token: freshJwt(), method: "GET", origin: PROD_ORIGIN });
  assertEquals(get.status, 405, `C-12(c) 須回 405，實得 ${get.status}`);
  assertEquals(get.json["error"], "JOB_START_FAILED", "C-12(c) 錯誤碼須為 JOB_START_FAILED");
  assertAllowedOrigin(get.headers, PROD_ORIGIN, "C-12(c)");
});

Deno.test("CORS-13：錯誤回應帶 CORS（拒絕來源）：401／405 狀態不變、無 Allow-Origin、有 Vary", async () => {
  resetMock();
  const evil = "https://evil.example.com";
  const noToken = await callHandler({ body: { idempotency_key: "key-c13a" }, origin: evil });
  assertEquals(noToken.status, 401, `C-13(a) 須回 401，實得 ${noToken.status}`);
  assertEquals(noToken.json["error"], "REAUTH_REQUIRED", "C-13(a) 錯誤碼須為 REAUTH_REQUIRED");
  assertNoAllowOrigin(noToken.headers, "C-13(a)");

  resetMock();
  const get = await callHandler({ token: freshJwt(), method: "GET", origin: evil });
  assertEquals(get.status, 405, `C-13(b) 須回 405，實得 ${get.status}`);
  assertNoAllowOrigin(get.headers, "C-13(b)");
});

Deno.test("CORS-14：預檢帶 apikey／x-client-info，Allow-Headers 須含兩項", async () => {
  resetMock();
  const r = await callHandler({
    method: "OPTIONS",
    origin: PROD_ORIGIN,
    requestHeaders: {
      "Access-Control-Request-Method": "POST",
      "Access-Control-Request-Headers": "apikey, x-client-info",
    },
  });
  assertEquals(r.status, 204, `C-14 須回 204，實得 ${r.status}`);
  const allowHeaders = r.headers.get("Access-Control-Allow-Headers") ?? "";
  assert(allowHeaders.includes("apikey"), "C-14 Allow-Headers 須含 apikey");
  assert(allowHeaders.includes("x-client-info"), "C-14 Allow-Headers 須含 x-client-info");
  assertAllowedOrigin(r.headers, PROD_ORIGIN, "C-14");
});

Deno.test("CORS-15：預檢拒絕來源回 204（非 403）、無 Allow-Origin、無任何 RPC 呼叫", async () => {
  resetMock();
  const r = await callHandler({
    method: "OPTIONS",
    origin: "https://evil.example.com",
    requestHeaders: {
      "Access-Control-Request-Method": "POST",
      "Access-Control-Request-Headers": "authorization, x-client-info, apikey, content-type",
    },
  });
  assertEquals(r.status, 204, `C-15 須回 204（非 403），實得 ${r.status}`);
  assertNoAllowOrigin(r.headers, "C-15");
  assertEquals(requests.length, 0, "C-15 OPTIONS 不得呼叫任何 RPC／API");
});

Deno.test("CORS-16：預檢無 Origin 回 204、無 Allow-Origin、有 Vary、無 RPC 呼叫", async () => {
  resetMock();
  const r = await callHandler({ method: "OPTIONS" });
  assertEquals(r.status, 204, `C-16 須回 204，實得 ${r.status}`);
  assertNoAllowOrigin(r.headers, "C-16");
  assertEquals(requests.length, 0, "C-16 OPTIONS 不得呼叫任何 RPC／API");
});

Deno.test("CORS-17：OPTIONS 不帶 Authorization 亦回 204，且不建立任務", async () => {
  resetMock();
  const r = await callHandler({ method: "OPTIONS", origin: PROD_ORIGIN });
  assertEquals(r.status, 204, `C-17 須回 204，實得 ${r.status}`);
  assertAllowedOrigin(r.headers, PROD_ORIGIN, "C-17");
  assertEquals(reqIndex("/rpc/start_deletion_job"), -1, "C-17 OPTIONS 不得建立刪除任務");
  assertEquals(requests.length, 0, "C-17 OPTIONS 不得呼叫任何 RPC／API");
});

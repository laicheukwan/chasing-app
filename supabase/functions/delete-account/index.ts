// ============================================================
// CHASING V0.2 / V02-SEC-06 階段 B（B02＋B03）
// delete-account Edge Function：帳號刪除（六步流程）
// 來源：A02-EDGE-FUNCTION.md §2.1～§2.6；migration 0009（B01，S0-L3
// 假名化）與 0010（account_deletion_jobs 狀態機、刪除守衛、頭像路徑驗證）。
//
// 執行順序（不可亂，見 A02 §2.2）：
//   第 1 步 驗證 JWT＋再驗證，建立／恢復刪除任務（started）
//   第 2 步 撤銷全部 session／refresh token（sessions_revoked）
//   第 3 步 anonymize_user（anonymized；已匿名化視為成功）
//   第 4 步 Admin API 刪除 auth.users（auth_deleted）
//   第 5 步 Storage API 刪除 avatars/<user_id>/ 頭像檔案
//     （avatar_cleaned 或 avatar_pending_manual）
//   第 6 步 稽核確認，任務記 completed
//
// 設計前提（A02 §2.6）：資料庫 anonymize 與 Auth API 刪除是兩個
// 系統的兩次操作，不得假設為單一原子交易。每步獨立記錄狀態
// （migration 0010 的 account_deletion_jobs），失敗停在該步驟，
// 以同一冪等鍵重呼叫可安全重試，不重複破壞已處理資料。
//
// 假名化（B01／S0-L3，migration 0009）：anonymize_user 簽名為
//   anonymize_user(p_user_id uuid, p_hmac_key text,
//     p_key_version int default 1)；一參數舊版已在 0009 明確 DROP，
//   不傳金鑰會在金鑰守衛處失敗（fail-closed）。
//   金鑰取自 Edge Function Secrets AUDIT_HMAC_KEY（版本號
//   AUDIT_HMAC_KEY_VERSION，預設 1）；缺金鑰時本函數在任何刪除
//   寫入前即拒絕執行，不得 fallback 舊簽名或跳過假名化。
//   金鑰絕不寫入日誌、絕不進前端、絕不進倉庫。
//   稽核紀錄的行為人／目標一律以假名化識別碼呈現
//   （psn:v<版本>:<HMAC-SHA256 hex>，與 0009 的 audit_pseudonym
//   同算法；本檔案以 WebCrypto 算出，不自造 UUID 形假名）。
//   判斷是否已處理：查 audit_log 是否已有 account_deleted 紀錄
//   （target_pseudonym = 該帳號的假名），不再以 target_id = 原始
//   UUID 判斷（見 B01 成果文件 §9.3）。
//
// 安全規則：
//   - 身份一律以呼叫者 JWT 的 sub 為準；前端傳入的 user_id、
//     頭像路徑一律忽略，絕不接受用戶提供的任意路徑刪除。
//   - service_role key 只放 Edge Function Secrets（環境變數），
//     絕不進前端、絕不進倉庫、絕不記入日誌。
//   - 日誌只記任務 id 與步驟結果，不記密碼、JWT、service_role key、
//     HMAC 金鑰、完整聯絡方式；使用者識別以任務 id 或假名化識別碼
//     代替原始 UUID。
//   - 錯誤回傳只含錯誤碼與友善訊息，不暴露 SQL／資料庫結構。
//
// 部署：本檔案未部署、未實測於遠端；部署與端到端驗收一律標
// REMOTE TEST REQUIRED（見 dbtest/stage-b/b02-results.md）。
// ============================================================

import { createClient } from "jsr:@supabase/supabase-js@2";

// ---------- 常數 ----------

// 再驗證有效期閾值：10 分鐘（A02 §2.6 建議值；STAGE-B-PREP.md §6
// 第 4 項定案）。前端須在呼叫前重新輸入密碼，超過即要求重驗。
const REAUTH_MAX_AGE_MS = 10 * 60 * 1000;
// 任務層級重試上限（含首次），與 migration 0010 預設一致。
const MAX_JOB_ATTEMPTS = 3;
// 頭像刪檔重試上限：首次＋重試一次＝2（A02 §2.5），超過轉人工處理。
const AVATAR_MAX_ATTEMPTS = 2;
// 允許的時鐘偏差（再驗證時間比伺服器時間略早／略晚）。
const CLOCK_SKEW_MS = 60 * 1000;

// ---------- CORS（V02-SEC-08 SEC08-04，設計見 sec08/04-cors-design.md） ----------
// 正式環境白名單（恆生效）：只列已啟用的正式來源。
// 正式來源一律精確比對；不得加入萬用來源、null、file://、
// 未啟用的自訂網域（chasing4u.com 啟用時再以獨立小改動加入）。
const PROD_ORIGINS = [
  "https://laicheukwan.github.io",
];

// 開發環境白名單（預設關閉）：只有 ALLOW_DEV_ORIGINS 明確為
// "true" 時才生效；正式部署必須不設此 Secret。
// 埠號逐條列出，不得改為「任意埠」前綴比對；5500（Live Server）
// 不列入（倉庫內無此用法實證）。
const DEV_ORIGINS = [
  "http://localhost:8000",
  "http://127.0.0.1:8000",
];

// 預檢快取：86400 秒＝24 小時（D-CORS-03 定案）。
const CORS_MAX_AGE = "86400";
// 預檢允許的請求標頭：supabase-js 經 functions.invoke 實際會送
// apikey 與 x-client-info，缺了預檢會被瀏覽器拒絕。
// 只用於 OPTIONS 回應，實際回應不需要此標頭。
const CORS_ALLOW_HEADERS = "authorization, x-client-info, apikey, content-type";

// 是否允許開發來源（精確字串比對，預設關閉）。
// 每次請求時讀取，不得在模組載入時讀取一次，否則開關改動
// 須重部署才生效（設計 §5.1 審查項）。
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
// 回傳解析後正規化值（小寫、去預設埠），不回原始字串。
function corsHeaders(req: Request): Record<string, string> {
  const headers: Record<string, string> = { "Vary": "Origin" };
  const origin = req.headers.get("Origin");
  if (origin && isAllowedOrigin(origin)) {
    headers["Access-Control-Allow-Origin"] = new URL(origin).origin;
  }
  return headers;
}

// ---------- 型別 ----------

type JobStatus =
  | "started"
  | "sessions_revoked"
  | "anonymized"
  | "auth_deleted"
  | "avatar_cleaned"
  | "avatar_pending_manual"
  | "completed"
  | "failed";

interface StartJobResult {
  job_id: string;
  user_id: string;
  status: JobStatus;
  attempts: number;
  resumed: boolean;
  already_completed: boolean;
}

interface AdvanceResult {
  ok: boolean;
  job_id: string;
  status: JobStatus | null;
  current_status: JobStatus | null;
  error_code: string | null;
}

// 前端只顯示友善訊息（A02 §2.3），不暴露 SQL／資料庫結構。
const ERROR_MESSAGES: Record<string, string> = {
  REAUTH_REQUIRED: "請重新輸入密碼確認身份",
  DELETION_IN_PROGRESS: "帳號刪除進行中，請稍候",
  SESSION_REVOKE_FAILED: "刪除失敗，請稍後再試",
  ANONYMIZE_FAILED: "刪除失敗，請稍後再試",
  AUTH_DELETE_FAILED: "刪除未完成，請聯絡管理員",
  AVATAR_DELETE_FAILED: "帳號已刪除，頭像檔案將由管理員清理",
  MAX_ATTEMPTS_EXCEEDED: "重試次數已達上限，請聯絡管理員",
  JOB_START_FAILED: "刪除失敗，請稍後再試",
};

// ---------- 小工具 ----------

function jsonResponse(body: unknown, status: number, req: Request): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      "Content-Type": "application/json",
      ...corsHeaders(req),
    },
  });
}

function errorResponse(code: string, status: number, req: Request): Response {
  return jsonResponse(
    { error: code, message: ERROR_MESSAGES[code] ?? "刪除失敗，請稍後再試" },
    status,
    req,
  );
}

// 解出 JWT payload（不驗簽：token 已由 auth.getUser 驗證過，
// 此處只讀 amr 再驗證時間戳）。
function decodeJwtPayload(token: string): Record<string, unknown> | null {
  try {
    const parts = token.split(".");
    if (parts.length !== 3) return null;
    const base64 = parts[1].replace(/-/g, "+").replace(/_/g, "/");
    const padded = base64 + "=".repeat((4 - (base64.length % 4)) % 4);
    return JSON.parse(atob(padded)) as Record<string, unknown>;
  } catch {
    return null;
  }
}

// 頭像路徑伺服器端驗證（與 migration 0010 的
// validate_avatar_path 同規則，雙重檢查）：
// 格式須為 <user_id>/<檔名>，檔名為單一段，不得含 /、..、反斜線。
function validateAvatarPath(userId: string, path: string): boolean {
  if (!userId || !path) return false;
  const prefix = `${userId}/`;
  if (!path.startsWith(prefix)) return false;
  const filename = path.slice(prefix.length);
  if (filename.length === 0) return false;
  // 檔名不得為單一 . 或 ..（F-R5 修復：'.' 不含 /、..、反斜線與
  // 首尾空白，舊版會通過；avatars/<user_id>/. 並非有效檔案，
  // 與 migration 0010 的 validate_avatar_path 同規則）。
  if (filename === "." || filename === "..") return false;
  if (filename.includes("/") || filename.includes("..") || filename.includes("\\")) {
    return false;
  }
  // 檔名首尾不得含空白（與 migration 0010 的 validate_avatar_path
  // 同規則：首尾空白在不同儲存後端的處理不一致，易造成歧義）。
  if (filename !== filename.trim()) return false;
  return true;
}

// 假名化識別碼（與 0009 的 audit_pseudonym 同算法）：
// HMAC-SHA256（使用者 UUID 字串 UTF-8，HMAC 金鑰 UTF-8），
// 格式 psn:v<版本>:<64 位小寫 hex>。金鑰由呼叫方傳入，
// 本函數不存金鑰、不寫死金鑰。
async function computePseudonym(
  userId: string,
  hmacKey: string,
  keyVersion: number,
): Promise<string> {
  const enc = new TextEncoder();
  const cryptoKey = await crypto.subtle.importKey(
    "raw",
    enc.encode(hmacKey),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const sig = await crypto.subtle.sign("HMAC", cryptoKey, enc.encode(userId));
  const hex = [...new Uint8Array(sig)]
    .map((b) => b.toString(16).padStart(2, "0"))
    .join("");
  return `psn:v${keyVersion}:${hex}`;
}

// ---------- 再驗證檢查 ----------
//
// 判定方式（伺服器端信號為準，前端自稱的時間不採信）：
//   (a) JWT 的 amr 陣列中有 method=password 且 timestamp 在 10 分鐘內；或
//   (b) Auth 使用者的 last_sign_in_at 在 10 分鐘內。
// 前端必須在呼叫前以 signInWithPassword 重新輸入密碼（T-V02-03），
// 該次登入會刷新上述信號。兩者皆無／皆過期 → REAUTH_REQUIRED。
// 注意：amr／last_sign_in_at 是否在重新驗證時刷新，須以遠端實測
// 確認（REMOTE TEST REQUIRED）；若實測發現不刷新，須改以
// Edge Function 內直接驗證密碼的方式處理，不得放寬為信任前端時間。
function isReauthFresh(
  payload: Record<string, unknown> | null,
  lastSignInAt: string | null,
): boolean {
  const now = Date.now();
  const fresh = (ts: number) =>
    ts <= now + CLOCK_SKEW_MS && ts >= now - REAUTH_MAX_AGE_MS;

  // (a) JWT amr：[{ method: "password", timestamp: <秒> }]
  const amr = payload?.["amr"];
  if (Array.isArray(amr)) {
    for (const entry of amr) {
      if (
        entry && typeof entry === "object" &&
        (entry as Record<string, unknown>)["method"] === "password"
      ) {
        const ts = (entry as Record<string, unknown>)["timestamp"];
        if (typeof ts === "number" && fresh(ts * 1000)) return true;
      }
    }
  }
  // (b) last_sign_in_at
  if (lastSignInAt) {
    const ts = Date.parse(lastSignInAt);
    if (!Number.isNaN(ts) && fresh(ts)) return true;
  }
  return false;
}

// ---------- 主流程 ----------

Deno.serve(async (req: Request): Promise<Response> => {
  // CORS 預檢
  if (req.method === "OPTIONS") {
    return new Response(null, {
      status: 204,
      headers: {
        ...corsHeaders(req),
        "Access-Control-Allow-Headers": CORS_ALLOW_HEADERS,
        "Access-Control-Allow-Methods": "POST, OPTIONS",
        "Access-Control-Max-Age": CORS_MAX_AGE,
      },
    });
  }
  if (req.method !== "POST") {
    return errorResponse("JOB_START_FAILED", 405, req);
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!supabaseUrl || !serviceRoleKey) {
    // 伺服器設定缺失：不透露細節，只記步驟結果。
    console.error("delete-account: missing server configuration");
    return errorResponse("JOB_START_FAILED", 500, req);
  }

  // 假名化金鑰（B01／S0-L3）：取自 Edge Function Secrets。
  // 缺金鑰即 fail-closed：在任何刪除寫入前拒絕執行，不得 fallback
  // 舊簽名或跳過假名化（否則稽核會留下無法追溯的斷鏈）。
  // 版本號須為 >= 1 的整數，否則同樣拒絕。
  const hmacKey = Deno.env.get("AUDIT_HMAC_KEY") ?? "";
  const hmacKeyVersion = Number(Deno.env.get("AUDIT_HMAC_KEY_VERSION") ?? "1");
  if (!hmacKey || !Number.isInteger(hmacKeyVersion) || hmacKeyVersion < 1) {
    console.error("delete-account: missing or invalid AUDIT_HMAC_KEY");
    return errorResponse("JOB_START_FAILED", 500, req);
  }

  // ---- 呼叫者 JWT（絕不接受前端傳入的 user_id）----
  const authHeader = req.headers.get("Authorization") ?? "";
  const token = authHeader.startsWith("Bearer ") ? authHeader.slice(7) : "";
  if (!token) {
    return errorResponse("REAUTH_REQUIRED", 401, req);
  }

  // 以使用者 token 驗證身份（F-R3 修復：此 client 只調
  // auth.getUser，不得以 service_role key 作 API key——
  // 否則該 client 的 apikey 標頭即 service_role key，日後若
  // 有人在此 client 上加查詢即繞過 RLS。改用 publishable key
  //（SUPABASE_PUBLISHABLE_KEY，舊名 SUPABASE_ANON_KEY）作縱深防禦；
  // 兩者皆缺時 fail-closed，不 fallback service_role key。
  const publishableKey = Deno.env.get("SUPABASE_PUBLISHABLE_KEY") ??
    Deno.env.get("SUPABASE_ANON_KEY") ?? "";
  if (!publishableKey) {
    console.error("delete-account: missing publishable key");
    return errorResponse("JOB_START_FAILED", 500, req);
  }
  const userClient = createClient(supabaseUrl, publishableKey, {
    global: { headers: { Authorization: `Bearer ${token}` } },
    auth: { autoRefreshToken: false, persistSession: false },
  });
  const { data: userData, error: userError } = await userClient.auth.getUser(token);
  const user = userData?.user;
  if (userError || !user) {
    return errorResponse("REAUTH_REQUIRED", 401, req);
  }
  const userId = user.id;

  // 該帳號的假名化識別碼（B01 算法，WebCrypto HMAC-SHA256）：
  // 稽核寫入／查詢一律用此假名，不用原始 UUID。
  const userPseudonym = await computePseudonym(userId, hmacKey, hmacKeyVersion);

  // service_role client：只在伺服器端使用，執行 RPC／Admin API／Storage。
  const admin = createClient(supabaseUrl, serviceRoleKey, {
    auth: { autoRefreshToken: false, persistSession: false },
  });

  // ---- 請求內容：只取冪等鍵；user_id／頭像路徑一律忽略 ----
  let idempotencyKey: string | undefined;
  try {
    const body = await req.json().catch(() => ({})) as Record<string, unknown>;
    if (typeof body["idempotency_key"] === "string" && body["idempotency_key"]) {
      idempotencyKey = body["idempotency_key"];
    }
    // 注意：body 中的 user_id、avatar_paths 等欄位刻意不讀取。
  } catch {
    // 無法解析請求內容即視為空請求，繼續以伺服器端產生的冪等鍵執行。
  }
  const key = idempotencyKey ?? crypto.randomUUID();

  // ---- 第 1 步：驗證再驗證 → 建立／恢復刪除任務 ----
  const payload = decodeJwtPayload(token);
  const reauthOk = isReauthFresh(payload, user.last_sign_in_at ?? null);
  if (!reauthOk) {
    return errorResponse("REAUTH_REQUIRED", 403, req);
  }
  // reauth_verified_at 以伺服器端確認的時間為準（非前端自稱）。
  const reauthVerifiedAt = new Date().toISOString();

  // 推進任務狀態的小工具：條件 UPDATE 失敗（STATUS_CONFLICT 等）
  // 即回 ok=false，由呼叫端按錯誤碼處理，不拋例外。
  // RPC 連線層錯誤回 ADVANCE_RPC_FAILED（與 RPC 回傳的
  // error_code 區分開，供下方的 advanceErrorResponse 映射）。
  const advance = async (
    jobId: string,
    expected: JobStatus,
    next: JobStatus,
    stage: string,
    stageStatus: string,
    opts: {
      errorCode?: string;
      errorDetail?: string;
      avatarAttempts?: number;
      avatarPaths?: string[];
    } = {},
  ): Promise<AdvanceResult> => {
    const { data, error } = await admin.rpc("advance_deletion_job", {
      p_job_id: jobId,
      p_user_id: userId,
      p_expected_status: expected,
      p_new_status: next,
      p_stage: stage,
      p_stage_status: stageStatus,
      p_error_code: opts.errorCode ?? null,
      p_error_detail: opts.errorDetail ?? null,
      p_avatar_attempts: opts.avatarAttempts ?? null,
      p_avatar_paths: opts.avatarPaths ?? null,
    });
    if (error) {
      console.error("delete-account: advance failed", jobId, error.message);
      return { ok: false, job_id: jobId, status: null, current_status: null, error_code: "ADVANCE_RPC_FAILED" };
    }
    return data as AdvanceResult;
  };

  // 推進失敗的錯誤映射（F-R2 修復）：只有真正的並行衝突
  // （STATUS_CONFLICT）才回 409 DELETION_IN_PROGRESS；
  // INVALID_TRANSITION／INVALID_STAGE／JOB_NOT_FOUND／
  // USER_MISMATCH／AVATAR_MAX_ATTEMPTS_EXCEEDED／
  // INVALID_AVATAR_PATH 等程式錯誤，以及 RPC 連線失敗，
  // 一律回 500 JOB_START_FAILED，不得誤報為「刪除進行中」
  // 以免掩蓋 bug。呼叫端一律以本函數回應推進失敗。
  const advanceErrorResponse = (adv: AdvanceResult): Response => {
    if (adv.error_code === "STATUS_CONFLICT") {
      return errorResponse("DELETION_IN_PROGRESS", 409, req);
    }
    console.error("delete-account: advance rejected", adv.job_id, adv.error_code, adv.current_status);
    return errorResponse("JOB_START_FAILED", 500, req);
  };

  const { data: jobData, error: jobError } = await admin.rpc("start_deletion_job", {
    p_user_id: userId,
    p_idempotency_key: key,
    p_reauth_verified_at: reauthVerifiedAt,
    p_max_attempts: MAX_JOB_ATTEMPTS,
  });
  if (jobError || !jobData) {
    const msg = jobError?.message ?? "";
    console.error("delete-account: start job failed", msg);
    if (msg.includes("DELETION_IN_PROGRESS")) {
      return errorResponse("DELETION_IN_PROGRESS", 409, req);
    }
    if (msg.includes("MAX_ATTEMPTS_EXCEEDED")) {
      return errorResponse("MAX_ATTEMPTS_EXCEEDED", 409, req);
    }
    if (msg.includes("REAUTH_REQUIRED")) {
      return errorResponse("REAUTH_REQUIRED", 403, req);
    }
    return errorResponse("JOB_START_FAILED", 500, req);
  }
  const job = jobData as StartJobResult;
  const jobId = job.job_id;
  console.log("delete-account: job started/resumed", jobId, job.status);

  // 冪等重放：任務已完成，不做任何事，直接回成功。
  if (job.already_completed || job.status === "completed") {
    return jsonResponse({ ok: true, status: "completed", already_completed: true }, 200, req);
  }

  // 依任務目前狀態決定從哪一步繼續（已完成的階段不重跑）。
  let status: JobStatus = job.status;
  // 刪除前快照的頭像路徑（伺服器端派生，anonymize 前先取，
  // 因 anonymize 會刪 storage.objects 資料列）。
  let avatarPaths: string[] = [];

  // ---- 重試恢復：重讀任務列的頭像快照（F-R1 修復，P1）----
  // avatarPaths 是函數內區域變數，每次呼叫重設；首次呼叫若在
  // 第 3 步之後崩潰／失敗（例如第 4 步 AUTH_DELETE_FAILED 後
  // 管理員清理殘留參照再重呼叫，即 A02 §2.6 的 F-12 重試路徑），
  // 任務已停在 anonymized／auth_deleted，但函數內快照已遺失，
  // 舊版第 5 步見空陣列即視為無頭像、靜默跳過刪檔卻推進至
  // avatar_cleaned。修復：重試入口以 service_role 從
  // account_deletion_jobs 讀取第 3 步寫入的 avatar_paths 快照
  // 作為初值；不得以重跑 avatar_paths_for_user 補救——
  // anonymize 已刪 storage.objects 資料列，重跑恆為空。
  // 若任務列讀不到（查詢失敗／無此任務列），或快照非空但逐一
  // 驗證皆不通過，快照狀態為「未知」：無法確認頭像是否刪過，
  // 第 5 步不得靜默視為無頭像，須轉 avatar_pending_manual
  // 並留 avatar_delete_failed 稽核（見第 5 步）。
  // 快照讀到且為空陣列時視為無頭像：快照由第 3 步的 advance
  // 在寫入 anonymized 時一併寫入列中，非空快照必已寫入；
  // 空快照即代表第 3 步當時伺服器端派生的路徑為空。
  // 殘留風險（誠實說明）：若首次呼叫的步驟 2.5 快照與
  // anonymize 回傳皆未取到路徑，快照為空但檔案仍可能存在；
  // 此情形首次呼叫本身亦會靜默跳過，不屬本修復範圍，
  // 以 list_orphan_avatar_prefixes 孤兒掃描為後備發現路徑。
  let avatarSnapshotUnknown = false;
  if (status === "anonymized" || status === "auth_deleted" || status === "avatar_pending_manual") {
    const { data: jobRow, error: jobRowError } = await admin
      .from("account_deletion_jobs")
      .select("avatar_paths")
      .eq("id", jobId)
      .single();
    if (jobRowError || !jobRow) {
      avatarSnapshotUnknown = true;
      console.log("delete-account: avatar snapshot unreadable on resume", jobId, jobRowError?.message ?? "no row");
    } else if (Array.isArray(jobRow.avatar_paths) && jobRow.avatar_paths.length > 0) {
      const snapshotPaths = (jobRow.avatar_paths as string[]).filter((p) => validateAvatarPath(userId, p));
      if (snapshotPaths.length > 0) {
        avatarPaths = snapshotPaths;
      } else {
        // 快照非空但逐一驗證皆不通過：快照不可用，等同未知，
        // 不得視為無頭像（路徑可能存在但格式異常，須人工核對）。
        avatarSnapshotUnknown = true;
        console.log("delete-account: avatar snapshot present but no valid path on resume", jobId);
      }
    }
    // 快照為空陣列：視為無頭像（見上方註解），avatarPaths 保持 []。
  }

  // ---- 第 2 步：撤銷全部 session／refresh token（須在 anonymize 之前）----
  // F-12 預防：先撤銷 session 再 anonymize，消除「anonymize 後、
  // 刪 Auth 前有新寫入」的窗口。scope=global 撤銷該使用者的全部
  // 工作階段；refresh token 撤銷後，使用者無法再取得新的 access token。
  //
  // JWT 殘留權限的處理與限制（重要）：
  //   - 撤銷的是 refresh token／session；已發出的 access token
  //    （JWT）在到期前仍可能通過簽名驗證，PostgREST 的 RLS 只看
  //     JWT 內容、不查 session 是否撤銷，故舊 JWT 理論上仍可呼叫
  //     Data API 直到過期。
  //   - 本流程以 DB 層守衛（migration 0010 的
  //     guard_deletion_in_progress）為第二道防線：刪除進行中，
  //     該帳號的任何 INSERT／UPDATE 寫入皆被拒絕，殘留 JWT 寫不進資料。
  //   - 讀取方面：私人資料在第 3 步即被硬刪除，殘留 JWT 讀不到；
  //     公開內容本就公開可讀，無額外洩漏。
  //   - 因此此處不以「舊 JWT 是否仍能 getUser」作為失敗條件：
  //     撤銷呼叫本身成功即繼續；若 getUser 仍成功，只記錄、不停下。
  if (status === "started") {
    const { error: signOutError } = await admin.auth.admin.signOut(token, "global");
    if (signOutError) {
      await advance(jobId, "started", "failed", "sessions", "failed", {
        errorCode: "SESSION_REVOKE_FAILED",
        errorDetail: "signOut failed",
      });
      return errorResponse("SESSION_REVOKE_FAILED", 500, req);
    }
    // 驗證（僅供記錄，不作為失敗條件，理由見上方註解）。
    // 注意：getUser 成功＝舊 token 仍可驗證（未失效），失敗＝已失效；
    // 兩分支的日誌訊息不得寫反（B-FINAL-03 修復：舊版寫反）。
    const { error: getUserError } = await userClient.auth.getUser(token);
    if (!getUserError) {
      console.log("delete-account: old token still verifies until expiry; DB guard blocks writes", jobId);
    } else {
      console.log("delete-account: old token invalidated", jobId);
    }
    const adv = await advance(jobId, "started", "sessions_revoked", "sessions", "done");
    if (!adv.ok) return advanceErrorResponse(adv);
    status = "sessions_revoked";
  }

  // ---- 步驟 2.5：快照頭像路徑（anonymize 之前，伺服器端派生）----
  // avatar_paths_for_user 只讀 storage.objects 中該帳號的列，
  // 路徑由伺服器端產生；前端傳入的路徑一律忽略。
  if (status === "sessions_revoked") {
    const { data: paths, error: pathsError } = await admin.rpc("avatar_paths_for_user", {
      p_user_id: userId,
    });
    if (!pathsError && Array.isArray(paths)) {
      avatarPaths = (paths as string[]).filter((p) => validateAvatarPath(userId, p));
    } else {
      // 路徑快照失敗不阻擋刪除：anonymize 回傳亦含路徑清單，
      // 步驟 5 再以該清單為準。
      console.log("delete-account: avatar snapshot unavailable, will use anonymize return", jobId);
    }
  }

  // ---- 第 3 步：anonymize_user（B01 三參數簽名，須傳 HMAC 金鑰） ----
  // 回傳「已匿名化」錯誤（S0-08：profiles 列已刪）視為成功、繼續
  // 第 4 步（冪等重試）；其他錯誤停下，不刪 Auth、不刪檔案。
  // 金鑰缺失已在入口處 fail-closed，此處不再 fallback 舊簽名。
  let anonymizeResult: Record<string, unknown> | null = null;
  if (status === "sessions_revoked") {
    const { data, error } = await admin.rpc("anonymize_user", {
      p_user_id: userId,
      p_hmac_key: hmacKey,
      p_key_version: hmacKeyVersion,
    });
    if (error) {
      if (error.message.includes("找不到使用者檔案")) {
        console.log("delete-account: already anonymized, continuing (idempotent)", jobId);
      } else {
        await advance(jobId, "sessions_revoked", "failed", "anonymize", "failed", {
          errorCode: "ANONYMIZE_FAILED",
          errorDetail: error.message.slice(0, 200),
        });
        return errorResponse("ANONYMIZE_FAILED", 500, req);
      }
    } else {
      anonymizeResult = data as Record<string, unknown>;
      // anonymize 回傳的待刪路徑與快照合併（皆為伺服器端派生）。
      const returned = anonymizeResult?.["storage_paths_to_delete"];
      if (Array.isArray(returned)) {
        for (const p of returned as string[]) {
          if (validateAvatarPath(userId, p) && !avatarPaths.includes(p)) {
            avatarPaths.push(p);
          }
        }
      }
    }
    const adv = await advance(jobId, "sessions_revoked", "anonymized", "anonymize", "done", {
      avatarPaths: avatarPaths.length > 0 ? avatarPaths : undefined,
    });
    if (!adv.ok) return advanceErrorResponse(adv);
    status = "anonymized";
  }

  // ---- 第 4 步：Admin API 刪除 auth.users ----
  // 失敗時回 AUTH_DELETE_FAILED，前端顯示「請聯絡管理員」；
  // 不得重跑 anonymize_user（profiles 列已刪，重跑會被守衛拒絕，
  // 且屬預期行為）。管理員手冊見成果文件（殘留參照清理後重呼叫
  // 本函數：anonymize 回「已匿名化」視為成功、繼續刪 Auth）。
  // Auth 帳號已不存在（重試時）視為成功（冪等）。
  if (status === "anonymized") {
    const { error: deleteError } = await admin.auth.admin.deleteUser(userId);
    if (deleteError) {
      const msg = deleteError.message ?? "";
      if (
        msg.toLowerCase().includes("not found") ||
        msg.toLowerCase().includes("user not found")
      ) {
        console.log("delete-account: auth user already gone (idempotent)", jobId);
      } else {
        await advance(jobId, "anonymized", "failed", "auth", "failed", {
          errorCode: "AUTH_DELETE_FAILED",
          errorDetail: msg.slice(0, 200),
        });
        return errorResponse("AUTH_DELETE_FAILED", 500, req);
      }
    }
    const adv = await advance(jobId, "anonymized", "auth_deleted", "auth", "done");
    if (!adv.ok) return advanceErrorResponse(adv);
    status = "auth_deleted";
  }

  // ---- 第 5 步：Storage API 刪除頭像檔案（S0-L4）----
  // 路徑只用伺服器端派生的快照（步驟 2.5／anonymize 回傳，另
  // 重試恢復時重讀任務列快照，見 F-R1 修復；快照讀不到／不可用
  // 時轉 avatar_pending_manual，不得靜默視為無頭像），逐一
  // 以 validateAvatarPath 驗證：bucket 固定 avatars、前綴須為
  // avatars/<JWT sub>/，不符即跳過該路徑並記入錯誤，絕不刪他人檔案。
  // 失敗重試一次（上限兩次嘗試，不無限重試）；仍失敗則記
  // avatar_pending_manual，帳號刪除本身不撤銷，轉管理員人工清理。
  // 驗證限制（誠實說明）：anonymize 已刪 storage.objects 資料列，
  // 故刪後的 list 驗證可能因列已刪而恆為空，不能單獨證明檔案本體
  // 已刪；以 remove() 的回傳為主要成功信號，list 僅作輔助。
  // 遠端驗收 V-B01 須以檔案 URL／Storage API 再確認本體已刪。
  let avatarPendingManual = false;
  if (status === "auth_deleted" || status === "avatar_pending_manual") {
    // 從 avatar_pending_manual 恢復且已達重試上限者，不再重試刪檔，
    // 直接回成功（帳號已刪），頭像留待管理員人工清理。
    // N-R2：此分支可到達的前提在 DB 層——任務須先經
    // avatar_pending_manual → failed（轉換表允許），且 advance
    // 轉 failed 時保留 manual_required（見 0010），start 重試
    // 才回傳 avatar_pending_manual。現行 Edge 沒有任何路徑會把
    // avatar_pending_manual 推進至 failed（第 5–6 步之間崩潰的
    // 殘留任務仍走管理員 mark_avatar_manual_cleaned 路徑），故
    // 觸發該狀態者目前只可能是直接 RPC／日後 Edge 失敗路徑；
    // 分支本身為該情形的正確處理，不得刪除。
    const resumedPending = status === "avatar_pending_manual";
    if (resumedPending) {
      // 任務快照的 avatar_paths 即為待清理路徑；本呼叫不再刪檔。
      avatarPendingManual = true;
    } else if (avatarSnapshotUnknown) {
      // F-R1：重試恢復時任務列快照讀不到／不可用，無法確認頭像
      // 是否刪過。不得靜默視為無頭像、推進至 avatar_cleaned；
      // 轉 avatar_pending_manual 並留 avatar_delete_failed 稽核
      //（目標為假名，不寫原始 UUID），帳號刪除本身不撤銷，
      // 頭像留待管理員按任務列快照人工核對清理。
      await admin.from("audit_log").insert({
        actor_id: null,
        action: "avatar_delete_failed",
        target_type: "user",
        target_id: null,
        target_pseudonym: userPseudonym,
        target_pseudonym_key_version: hmacKeyVersion,
      });
      const adv = await advance(jobId, "auth_deleted", "avatar_pending_manual", "avatar", "manual_required", {
        errorCode: "AVATAR_DELETE_FAILED",
        errorDetail: "avatar snapshot unreadable on resume",
        avatarAttempts: 0,
      });
      if (!adv.ok) return advanceErrorResponse(adv);
      status = "avatar_pending_manual";
      avatarPendingManual = true;
    } else {
      const validPaths = avatarPaths.filter((p) => validateAvatarPath(userId, p));
      let avatarAttempts = 0;
      let avatarOk = validPaths.length === 0; // 無頭像即視為已清理
      let lastError = "";
      while (!avatarOk && avatarAttempts < AVATAR_MAX_ATTEMPTS) {
        avatarAttempts += 1;
        const { error: removeError } = await admin.storage
          .from("avatars")
          .remove(validPaths);
        if (!removeError) {
          avatarOk = true;
        } else {
          lastError = removeError.message ?? "remove failed";
          console.log("delete-account: avatar remove attempt failed", jobId, avatarAttempts, lastError);
        }
      }
      if (avatarOk) {
        // 輔助驗證：list 該前綴（見上方驗證限制說明）。
        const { data: remaining } = await admin.storage.from("avatars").list(`${userId}/`);
        if (remaining && remaining.length > 0) {
          console.log("delete-account: avatar list still shows objects after remove", jobId, remaining.length);
        }
        const adv = await advance(jobId, "auth_deleted", "avatar_cleaned", "avatar", "done", {
          avatarAttempts,
        });
        if (!adv.ok) return advanceErrorResponse(adv);
        status = "avatar_cleaned";
      } else {
        // 記入可重試狀態：錯誤碼＋待清理路徑快照皆在任務列中，
        // 管理員可按手冊清理；帳號刪除不撤銷。
        // 稽核目標以假名化識別碼呈現（S0-L3），不寫原始 UUID。
        await admin.from("audit_log").insert({
          actor_id: null,
          action: "avatar_delete_failed",
          target_type: "user",
          target_id: null,
          target_pseudonym: userPseudonym,
          target_pseudonym_key_version: hmacKeyVersion,
        });
        const adv = await advance(jobId, "auth_deleted", "avatar_pending_manual", "avatar", "manual_required", {
          errorCode: "AVATAR_DELETE_FAILED",
          errorDetail: lastError.slice(0, 200),
          avatarAttempts,
        });
        if (!adv.ok) return advanceErrorResponse(adv);
        status = "avatar_pending_manual";
        avatarPendingManual = true;
      }
    }
  }

  // ---- 第 6 步：稽核確認，任務記 completed ----
  // anonymize_user 已在第 3 步寫入 account_deleted 稽核（actor_id
  // 為 NULL＝服務端操作，目標為假名化識別碼，不寫原始 UUID）；
  // 此處只確認該筆存在（以 target_pseudonym 查詢，見 B01 §9.3），
  // 缺失才補一筆，絕不重複寫入。
  if (status === "avatar_cleaned" || status === "avatar_pending_manual") {
    const { data: auditRows } = await admin
      .from("audit_log")
      .select("id")
      .eq("action", "account_deleted")
      .eq("target_pseudonym", userPseudonym)
      .limit(1);
    if (!auditRows || auditRows.length === 0) {
      await admin.from("audit_log").insert({
        actor_id: null,
        action: "account_deleted",
        target_type: "user",
        target_id: null,
        target_pseudonym: userPseudonym,
        target_pseudonym_key_version: hmacKeyVersion,
      });
    }
    // 從 avatar_pending_manual 完成時，階段保持 manual_required
    //（頭像仍待人工清理；completed 只代表帳號刪除本身完成），
    // 不得謊報為 done；從 avatar_cleaned 完成時階段為 done。
    const adv = await advance(jobId, status, "completed", "avatar",
      avatarPendingManual ? "manual_required" : "done");
    if (!adv.ok) return advanceErrorResponse(adv);
    status = "completed";
  }

  return jsonResponse(
    {
      ok: true,
      status: "completed",
      avatar_pending_manual: avatarPendingManual,
      message: avatarPendingManual
        ? "帳號已刪除，頭像檔案將由管理員清理"
        : "帳號已刪除",
    },
    200,
    req,
  );
});

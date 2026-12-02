// ============================================================
// B-FINAL-03：delete-account Edge Function 純函數隔離測試
// 來源：supabase/functions/delete-account/index.ts（原文抽取，
// 非手抄副本——下方抽取邏輯直接讀取該檔文字，剝除型別註記後
// 以 new Function 求值；若 index.ts 改寫導致抽取失敗，測試會
// 明確 FAIL，不會靜默跳過）。
// 執行：deno test --allow-env --allow-net --allow-read dbtest/stage-b/edge-func/
// 覆蓋：頭像路徑驗證、再驗證 10 分鐘窗口、JWT 解碼、假名化格式、
// 錯誤訊息表（不暴露 SQL／結構）。
// 注意：本檔只測純函數；需真實 Supabase 的端到端見
// handler.mock.test.ts（mock）與 REMOTE TEST REQUIRED 清單。
// ============================================================

// ---------- 極簡斷言（避免引入外部依賴） ----------

function assert(cond: unknown, msg: string): asserts cond {
  if (!cond) throw new Error(`assert failed: ${msg}`);
}

function assertEquals<T>(actual: T, expected: T, msg: string): void {
  if (actual !== expected) {
    throw new Error(`assertEquals failed: ${msg}\n  actual:   ${actual}\n  expected: ${expected}`);
  }
}

// ---------- 從 index.ts 原文抽取純函數 ----------

const INDEX_PATH = new URL(
  "../../../supabase/functions/delete-account/index.ts",
  import.meta.url,
);
const SRC = await Deno.readTextFile(INDEX_PATH);

/** 依函數名抽取完整函數原文（含簽名與本體，以大括號配對定位）。 */
function extractFunction(src: string, name: string): string {
  let start = src.indexOf(`function ${name}(`);
  assert(start >= 0, `index.ts 找不到 function ${name}`);
  // async 函數須保留 async 關鍵字，否則本體內的 await 非法。
  if (src.slice(Math.max(0, start - 6), start) === "async ") start -= 6;
  const brace = src.indexOf("{", start);
  assert(brace > start, `function ${name} 找不到本體`);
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

/** 依常數名抽取 `const X = <算式>;` 的算式（只允許數字與 +-*\/() 空白）。 */
function extractConstNumber(src: string, name: string): number {
  const m = src.match(new RegExp(`const ${name} = ([0-9\\s+\\-*/().]+);`));
  assert(m !== null, `index.ts 找不到 const ${name}`);
  assert(/^[0-9\s+\-*/().]+$/.test(m[1]), `const ${name} 算式含非預期字元`);
  return new Function(`return (${m[1]});`)() as number;
}

/** 依常數名抽取物件字面量原文（大括號配對）。 */
function extractConstObject(src: string, name: string): string {
  const start = src.indexOf(`const ${name}`);
  assert(start >= 0, `index.ts 找不到 const ${name}`);
  const brace = src.indexOf("{", start);
  assert(brace > start, `const ${name} 找不到物件本體`);
  let depth = 0;
  for (let i = brace; i < src.length; i++) {
    if (src[i] === "{") depth++;
    if (src[i] === "}") {
      depth--;
      if (depth === 0) return src.slice(brace, i + 1);
    }
  }
  throw new Error(`const ${name} 大括號不配對`);
}

/**
 * 剝除函數簽名的型別註記（參數型別與回傳型別）。
 * 簽名內不含物件字面量，故可用深度感知方式切分參數。
 */
function stripSignature(fnSrc: string): string {
  const brace = fnSrc.indexOf("{");
  const sig = fnSrc.slice(0, brace);
  const body = fnSrc.slice(brace);
  const open = sig.indexOf("(");
  let depth = 0;
  let close = -1;
  for (let i = open; i < sig.length; i++) {
    if ("([{<".includes(sig[i])) depth++;
    if (")]}>".includes(sig[i])) depth--;
    if (sig[i] === ")" && depth === 0) {
      close = i;
      break;
    }
  }
  assert(close > open, `簽名括號不配對：${sig}`);
  const paramsRaw = sig.slice(open + 1, close);
  // 依頂層逗號切分參數（<>／()／[] 內逗號不切）。
  const params: string[] = [];
  let cur = "";
  let d = 0;
  for (const ch of paramsRaw) {
    if ("([{<".includes(ch)) d++;
    if (")]}>".includes(ch)) d--;
    if (ch === "," && d === 0) {
      params.push(cur);
      cur = "";
    } else {
      cur += ch;
    }
  }
  if (paramsRaw.trim() !== "") params.push(cur);
  const names = params.filter((p) => p.trim() !== "").map((p) => {
    const name = p.split(":")[0].trim();
    assert(/^[A-Za-z_$][A-Za-z0-9_$]*$/.test(name), `參數名異常：${p}`);
    return name;
  });
  const head = sig.slice(0, open + 1);
  return `${head}${names.join(", ")}) ${body}`;
}

/** 剝除本體內的 `as Record<string, unknown>` 型別斷言（原文僅此一種）與箭頭函數參數型別（如 `(ts: number) =>`）。 */
function stripAsCasts(fnSrc: string): string {
  return fnSrc
    .replace(/ as Record<string, unknown>/g, "")
    .replace(/\(\s*([A-Za-z_$][A-Za-z0-9_$]*)\s*:\s*[^()]*?\)\s*=>/g, "($1) =>");
}

const REAUTH_MAX_AGE_MS = extractConstNumber(SRC, "REAUTH_MAX_AGE_MS");
const CLOCK_SKEW_MS = extractConstNumber(SRC, "CLOCK_SKEW_MS");
const MAX_JOB_ATTEMPTS = extractConstNumber(SRC, "MAX_JOB_ATTEMPTS");
const AVATAR_MAX_ATTEMPTS = extractConstNumber(SRC, "AVATAR_MAX_ATTEMPTS");
const ERROR_MESSAGES_SRC = extractConstObject(SRC, "ERROR_MESSAGES");

const pureScope = new Function(
  `const REAUTH_MAX_AGE_MS = ${REAUTH_MAX_AGE_MS};\n` +
    `const CLOCK_SKEW_MS = ${CLOCK_SKEW_MS};\n` +
    `const MAX_JOB_ATTEMPTS = ${MAX_JOB_ATTEMPTS};\n` +
    `const AVATAR_MAX_ATTEMPTS = ${AVATAR_MAX_ATTEMPTS};\n` +
    `const ERROR_MESSAGES = ${ERROR_MESSAGES_SRC};\n` +
    stripAsCasts(stripSignature(extractFunction(SRC, "decodeJwtPayload"))) + "\n" +
    stripAsCasts(stripSignature(extractFunction(SRC, "validateAvatarPath"))) + "\n" +
    stripAsCasts(stripSignature(extractFunction(SRC, "computePseudonym"))) + "\n" +
    stripAsCasts(stripSignature(extractFunction(SRC, "isReauthFresh"))) + "\n" +
    `return { decodeJwtPayload, validateAvatarPath, computePseudonym, isReauthFresh, ERROR_MESSAGES, REAUTH_MAX_AGE_MS, MAX_JOB_ATTEMPTS, AVATAR_MAX_ATTEMPTS };`,
)() as {
  decodeJwtPayload: (token: string) => Record<string, unknown> | null;
  validateAvatarPath: (userId: string, path: string) => boolean;
  computePseudonym: (userId: string, hmacKey: string, keyVersion: number) => Promise<string>;
  isReauthFresh: (payload: Record<string, unknown> | null, lastSignInAt: string | null) => boolean;
  ERROR_MESSAGES: Record<string, string>;
  REAUTH_MAX_AGE_MS: number;
  MAX_JOB_ATTEMPTS: number;
  AVATAR_MAX_ATTEMPTS: number;
};

const { decodeJwtPayload, validateAvatarPath, computePseudonym, isReauthFresh, ERROR_MESSAGES } =
  pureScope;

// ---------- 常數 ----------

Deno.test("常數：再驗證窗口 10 分鐘、任務重試上限 3、頭像重試上限 2", () => {
  assertEquals(pureScope.REAUTH_MAX_AGE_MS, 10 * 60 * 1000, "REAUTH_MAX_AGE_MS 須為 10 分鐘");
  assertEquals(pureScope.MAX_JOB_ATTEMPTS, 3, "MAX_JOB_ATTEMPTS 須為 3");
  assertEquals(pureScope.AVATAR_MAX_ATTEMPTS, 2, "AVATAR_MAX_ATTEMPTS 須為 2");
});

// ---------- 頭像路徑驗證 ----------

const UID = "11111111-2222-3333-4444-555555555555";
const OTHER_UID = "99999999-8888-7777-6666-555555555555";

Deno.test("頭像路徑：伺服器端派生的正確路徑通過", () => {
  assertEquals(validateAvatarPath(UID, `${UID}/avatar.png`), true, "標準路徑應通過");
  assertEquals(validateAvatarPath(UID, `${UID}/a b.png`), true, "檔名內含空白應通過");
  assertEquals(validateAvatarPath(UID, `${UID}/.hidden`), true, "點開頭檔名應通過");
});

Deno.test("頭像路徑：拒絕越權前綴與空路徑", () => {
  assertEquals(validateAvatarPath(UID, `${OTHER_UID}/avatar.png`), false, "他人前綴須拒絕");
  assertEquals(validateAvatarPath(UID, "avatar.png"), false, "無前綴須拒絕");
  assertEquals(validateAvatarPath(UID, `${UID}/`), false, "空檔名須拒絕");
  assertEquals(validateAvatarPath("", `${UID}/avatar.png`), false, "空 userId 須拒絕");
  assertEquals(validateAvatarPath(UID, ""), false, "空路徑須拒絕");
});

Deno.test("頭像路徑：拒絕 .／..／反斜線／子目錄（遍歷防護）", () => {
  assertEquals(validateAvatarPath(UID, `${UID}/.`), false, "檔名 . 須拒絕");
  assertEquals(validateAvatarPath(UID, `${UID}/..`), false, "檔名 .. 須拒絕");
  assertEquals(validateAvatarPath(UID, `${UID}/../x.png`), false, ".. 遍歷須拒絕");
  assertEquals(validateAvatarPath(UID, `${UID}/a/b.png`), false, "子目錄須拒絕");
  assertEquals(validateAvatarPath(UID, `${UID}/a\\b.png`), false, "反斜線須拒絕");
  assertEquals(validateAvatarPath(UID, `${UID}/a..png`), false, "含 .. 的檔名須拒絕（與 migration 0010 同規則）");
});

Deno.test("頭像路徑：拒絕首尾空白檔名", () => {
  assertEquals(validateAvatarPath(UID, `${UID}/ avatar.png`), false, "首空白須拒絕");
  assertEquals(validateAvatarPath(UID, `${UID}/avatar.png `), false, "尾空白須拒絕");
});

// ---------- 再驗證（10 分鐘窗口） ----------

function jwtPayloadWithAmr(tsSec: number | null, method = "password"): Record<string, unknown> {
  if (tsSec === null) return {};
  return { amr: [{ method, timestamp: tsSec }] };
}

Deno.test("再驗證：amr password 在 10 分鐘內通過", () => {
  const nowSec = Math.floor(Date.now() / 1000);
  assertEquals(isReauthFresh(jwtPayloadWithAmr(nowSec - 30), null), true, "30 秒前應通過");
  assertEquals(isReauthFresh(jwtPayloadWithAmr(nowSec - 9 * 60), null), true, "9 分鐘前應通過");
});

Deno.test("再驗證：amr 逾 10 分鐘拒絕", () => {
  const nowSec = Math.floor(Date.now() / 1000);
  assertEquals(isReauthFresh(jwtPayloadWithAmr(nowSec - 11 * 60), null), false, "11 分鐘前須拒絕");
  assertEquals(isReauthFresh(jwtPayloadWithAmr(nowSec - 60 * 60), null), false, "1 小時前須拒絕");
});

Deno.test("再驗證：時鐘偏差容忍 60 秒，超限拒絕", () => {
  const nowSec = Math.floor(Date.now() / 1000);
  assertEquals(isReauthFresh(jwtPayloadWithAmr(nowSec + 30), null), true, "未來 30 秒在偏差內應通過");
  assertEquals(isReauthFresh(jwtPayloadWithAmr(nowSec + 120), null), false, "未來 120 秒須拒絕");
});

Deno.test("再驗證：非 password 的 amr 方法不採信", () => {
  const nowSec = Math.floor(Date.now() / 1000);
  assertEquals(isReauthFresh(jwtPayloadWithAmr(nowSec - 30, "otp"), null), false, "otp 方法須拒絕");
  assertEquals(isReauthFresh(jwtPayloadWithAmr(nowSec - 30, "mfa"), null), false, "mfa 方法須拒絕");
});

Deno.test("再驗證：last_sign_in_at 在 10 分鐘內可作第二信號", () => {
  assertEquals(isReauthFresh(null, new Date(Date.now() - 60_000).toISOString()), true, "1 分鐘前登入應通過");
  assertEquals(isReauthFresh({}, new Date(Date.now() - 11 * 60_000).toISOString()), false, "11 分鐘前登入須拒絕");
  assertEquals(isReauthFresh(null, "not-a-date"), false, "非法日期須拒絕");
});

Deno.test("再驗證：兩信號皆缺失／皆過期即拒絕", () => {
  assertEquals(isReauthFresh(null, null), false, "皆缺失須拒絕");
  assertEquals(isReauthFresh({}, null), false, "空 payload 且無登入時間須拒絕");
  const nowSec = Math.floor(Date.now() / 1000);
  assertEquals(
    isReauthFresh(jwtPayloadWithAmr(nowSec - 11 * 60), new Date(Date.now() - 11 * 60_000).toISOString()),
    false,
    "兩信號皆過期須拒絕",
  );
});

// ---------- JWT 解碼 ----------

function b64url(s: string): string {
  return btoa(s).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

Deno.test("JWT 解碼：有效 token 解出 payload，畸形回 null", () => {
  const token = `${b64url('{"alg":"none"}')}.${b64url('{"sub":"abc","amr":[]}')}.sig`;
  const payload = decodeJwtPayload(token);
  assert(payload !== null, "有效 token 應解出 payload");
  assertEquals(payload["sub"], "abc", "sub 須正確解出");
  assertEquals(decodeJwtPayload("only.two"), null, "兩段 token 須回 null");
  assertEquals(decodeJwtPayload("not-a-jwt"), null, "無點 token 須回 null");
  assertEquals(decodeJwtPayload("a.!!!.c"), null, "非法 base64／JSON 須回 null");
});

// ---------- 假名化 ----------

Deno.test("假名化：格式 psn:v<版本>:<64 位小寫 hex>、同輸入同輸出、不同輸入不同輸出", async () => {
  const psn = await computePseudonym(UID, "test-key", 1);
  assert(/^psn:v1:[0-9a-f]{64}$/.test(psn), `假名格式錯誤：${psn}`);
  assertEquals(await computePseudonym(UID, "test-key", 1), psn, "同一輸入須得同一假名");
  assert(
    (await computePseudonym(OTHER_UID, "test-key", 1)) !== psn,
    "不同使用者須得不同假名",
  );
  assert(
    (await computePseudonym(UID, "other-key", 1)) !== psn,
    "不同金鑰須得不同假名",
  );
  const psnV2 = await computePseudonym(UID, "test-key", 2);
  assert(psnV2.startsWith("psn:v2:"), "版本號須反映在假名前綴");
  assert(!psn.includes(UID), "假名不得含原始 UUID");
});

// ---------- 錯誤訊息表（無洩漏） ----------

Deno.test("錯誤訊息：六個錯誤碼皆有友善訊息，且不含 SQL／結構字樣", () => {
  for (const code of [
    "REAUTH_REQUIRED",
    "DELETION_IN_PROGRESS",
    "SESSION_REVOKE_FAILED",
    "ANONYMIZE_FAILED",
    "AUTH_DELETE_FAILED",
    "AVATAR_DELETE_FAILED",
  ]) {
    const msg = ERROR_MESSAGES[code];
    assert(typeof msg === "string" && msg.length > 0, `${code} 須有友善訊息`);
    assert(!/select|insert|table|column|postgres|supabase/i.test(msg), `${code} 訊息不得暴露 SQL／結構：${msg}`);
  }
});

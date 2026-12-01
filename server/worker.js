// Inkbound account server: a Cloudflare Worker backed by one KV namespace.
//
// Accounts are a username + password. Passwords are stored only as salted
// PBKDF2-SHA256 hashes. Logging in returns a random session token that the
// game keeps and sends as "Authorization: Bearer <token>".
//
// The cloud save is the player's meta profile (unlocks, Lumens, levels,
// achievements, stats). Every upload names the revision it was based on, so
// two devices can never silently overwrite each other: the server answers
// 409 and the game asks the player which copy to keep.
//
// KV keys
//   user:<name>  {salt, hash, iter, created}
//   tok:<token>  <name>                        (expires after TOKEN_TTL)
//   save:<name>  {rev, updated, device, data}
//   rl:<name>    failed-login counter          (expires after RL_WINDOW)

const PBKDF2_ITER = 100000;
const TOKEN_TTL = 60 * 60 * 24 * 180;   // 180 days
const RL_WINDOW = 60 * 15;              // 15 minutes
const RL_MAX = 10;                      // failed logins per window
const MAX_SAVE_BYTES = 512 * 1024;
const NAME_RE = /^[a-z0-9_]{3,20}$/;

const CORS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Methods": "GET, PUT, POST, DELETE, OPTIONS",
  "Access-Control-Allow-Headers": "Content-Type, Authorization",
};

function json(body, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json", ...CORS },
  });
}

function fail(status, error, extra = {}) {
  return json({ ok: false, error, ...extra }, status);
}

function b64(bytes) {
  let s = "";
  for (const b of new Uint8Array(bytes)) s += String.fromCharCode(b);
  return btoa(s);
}

function randomToken(n = 32) {
  const a = new Uint8Array(n);
  crypto.getRandomValues(a);
  return [...a].map((b) => b.toString(16).padStart(2, "0")).join("");
}

async function hashPassword(password, saltB64, iter) {
  const salt = Uint8Array.from(atob(saltB64), (c) => c.charCodeAt(0));
  const key = await crypto.subtle.importKey("raw", new TextEncoder().encode(password), "PBKDF2", false, ["deriveBits"]);
  const bits = await crypto.subtle.deriveBits({ name: "PBKDF2", hash: "SHA-256", salt, iterations: iter }, key, 256);
  return b64(bits);
}

function sameString(a, b) {
  if (typeof a !== "string" || typeof b !== "string" || a.length !== b.length) return false;
  let d = 0;
  for (let i = 0; i < a.length; i++) d |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return d === 0;
}

function cleanName(v) {
  return typeof v === "string" ? v.trim().toLowerCase() : "";
}

function checkPassword(p) {
  if (typeof p !== "string" || p.length < 6) return "Password must be at least 6 characters.";
  if (p.length > 128) return "Password is too long.";
  return "";
}

async function readJson(request) {
  try {
    const text = await request.text();
    if (text.length > MAX_SAVE_BYTES + 4096) return null;
    return text ? JSON.parse(text) : {};
  } catch {
    return null;
  }
}

async function issueToken(env, name) {
  const token = randomToken();
  await env.ACCOUNTS.put(`tok:${token}`, name, { expirationTtl: TOKEN_TTL });
  return token;
}

async function authed(request, env) {
  const h = request.headers.get("Authorization") || "";
  const m = h.match(/^Bearer ([0-9a-f]{64})$/);
  if (!m) return null;
  const name = await env.ACCOUNTS.get(`tok:${m[1]}`);
  if (!name || !(await env.ACCOUNTS.get(`user:${name}`))) return null;
  return { name, token: m[1] };
}

async function verifyLogin(env, name, password) {
  const rlKey = `rl:${name}`;
  const fails = parseInt((await env.ACCOUNTS.get(rlKey)) || "0", 10);
  if (fails >= RL_MAX) return { error: fail(429, "Too many attempts. Try again in a few minutes.") };
  const rec = await env.ACCOUNTS.get(`user:${name}`, "json");
  const hash = rec ? await hashPassword(password, rec.salt, rec.iter) : null;
  if (!rec || !sameString(hash, rec.hash)) {
    await env.ACCOUNTS.put(rlKey, String(fails + 1), { expirationTtl: RL_WINDOW });
    return { error: fail(401, "Wrong username or password.") };
  }
  return { rec };
}

async function saveMeta(env, name) {
  const s = await env.ACCOUNTS.get(`save:${name}`, "json");
  return s ? { rev: s.rev, updated: s.updated, device: s.device || "" } : { rev: 0, updated: 0, device: "" };
}

export async function handle(request, env) {
  const url = new URL(request.url);
  const path = url.pathname.replace(/\/+$/, "");
  const method = request.method;
  if (method === "OPTIONS") return new Response(null, { status: 204, headers: CORS });

  if (path === "" || path === "/v1/health") return json({ ok: true, service: "inkbound-accounts", version: 1 });

  if (path === "/v1/register" && method === "POST") {
    const body = await readJson(request);
    if (!body) return fail(400, "Bad request.");
    const name = cleanName(body.username);
    if (!NAME_RE.test(name)) return fail(400, "Usernames are 3-20 letters, numbers or _.");
    const pwErr = checkPassword(body.password);
    if (pwErr) return fail(400, pwErr);
    if (await env.ACCOUNTS.get(`user:${name}`)) return fail(409, "That username is taken.");
    const saltBytes = new Uint8Array(16);
    crypto.getRandomValues(saltBytes);
    const salt = b64(saltBytes);
    const hash = await hashPassword(body.password, salt, PBKDF2_ITER);
    await env.ACCOUNTS.put(`user:${name}`, JSON.stringify({ salt, hash, iter: PBKDF2_ITER, created: Date.now() }));
    const token = await issueToken(env, name);
    return json({ ok: true, username: name, token, ...(await saveMeta(env, name)) });
  }

  if (path === "/v1/login" && method === "POST") {
    const body = await readJson(request);
    if (!body) return fail(400, "Bad request.");
    const name = cleanName(body.username);
    if (!NAME_RE.test(name) || typeof body.password !== "string") return fail(401, "Wrong username or password.");
    const v = await verifyLogin(env, name, body.password);
    if (v.error) return v.error;
    await env.ACCOUNTS.delete(`rl:${name}`);
    const token = await issueToken(env, name);
    return json({ ok: true, username: name, token, ...(await saveMeta(env, name)) });
  }

  // Everything below needs a session token.
  const who = await authed(request, env);
  if (!who) return fail(401, "Please log in again.");

  if (path === "/v1/logout" && method === "POST") {
    await env.ACCOUNTS.delete(`tok:${who.token}`);
    return json({ ok: true });
  }

  if (path === "/v1/save" && method === "GET") {
    const s = await env.ACCOUNTS.get(`save:${who.name}`, "json");
    if (!s) return json({ ok: true, username: who.name, rev: 0, updated: 0, device: "", data: null });
    return json({ ok: true, username: who.name, ...s });
  }

  if (path === "/v1/save/meta" && method === "GET") {
    return json({ ok: true, username: who.name, ...(await saveMeta(env, who.name)) });
  }

  if (path === "/v1/save" && method === "PUT") {
    const body = await readJson(request);
    if (!body || typeof body.data !== "object" || body.data === null) return fail(400, "Bad save data.");
    const size = JSON.stringify(body.data).length;
    if (size > MAX_SAVE_BYTES) return fail(413, "Save is too large.");
    const cur = await saveMeta(env, who.name);
    const base = Number.isInteger(body.base_rev) ? body.base_rev : -1;
    if (!body.force && base !== cur.rev) return fail(409, "The cloud save changed on another device.", cur);
    const next = { rev: cur.rev + 1, updated: Date.now(), device: String(body.device || "").slice(0, 40), data: body.data };
    await env.ACCOUNTS.put(`save:${who.name}`, JSON.stringify(next));
    return json({ ok: true, rev: next.rev, updated: next.updated });
  }

  if (path === "/v1/password" && method === "POST") {
    const body = await readJson(request);
    if (!body) return fail(400, "Bad request.");
    const v = await verifyLogin(env, who.name, String(body.old_password || ""));
    if (v.error) return v.error;
    const pwErr = checkPassword(body.new_password);
    if (pwErr) return fail(400, pwErr);
    const saltBytes = new Uint8Array(16);
    crypto.getRandomValues(saltBytes);
    const salt = b64(saltBytes);
    const hash = await hashPassword(body.new_password, salt, PBKDF2_ITER);
    await env.ACCOUNTS.put(`user:${who.name}`, JSON.stringify({ ...v.rec, salt, hash, iter: PBKDF2_ITER }));
    return json({ ok: true });
  }

  if (path === "/v1/account" && method === "DELETE") {
    const body = await readJson(request);
    const v = await verifyLogin(env, who.name, String((body && body.password) || ""));
    if (v.error) return v.error;
    await env.ACCOUNTS.delete(`user:${who.name}`);
    await env.ACCOUNTS.delete(`save:${who.name}`);
    await env.ACCOUNTS.delete(`tok:${who.token}`);
    return json({ ok: true });
  }

  return fail(404, "Not found.");
}

export default {
  async fetch(request, env) {
    try {
      return await handle(request, env);
    } catch (e) {
      return fail(500, "Server error.");
    }
  },
};

// Run: node server/test.mjs  (no dependencies; uses an in-memory KV)
import { handle } from "./worker.js";
import assert from "node:assert/strict";

class KV {
  constructor() { this.m = new Map(); }
  async get(k, type) { const v = this.m.get(k); if (v === undefined) return null; return type === "json" ? JSON.parse(v) : v; }
  async put(k, v) { this.m.set(k, v); }
  async delete(k) { this.m.delete(k); }
}
const env = { ACCOUNTS: new KV() };
const base = "https://x.workers.dev";
async function call(method, path, body, token) {
  const headers = { "Content-Type": "application/json" };
  if (token) headers.Authorization = `Bearer ${token}`;
  const r = await handle(new Request(base + path, { method, headers, body: body ? JSON.stringify(body) : undefined }), env);
  return { status: r.status, body: await r.json() };
}

let r = await call("GET", "/v1/health");
assert.equal(r.status, 200);
r = await call("POST", "/v1/register", { username: "ab", password: "secret1" });
assert.equal(r.status, 400, "short username rejected");
r = await call("POST", "/v1/register", { username: "Scribe_1", password: "123" });
assert.equal(r.status, 400, "short password rejected");
r = await call("POST", "/v1/register", { username: "Scribe_1", password: "inkwell!" });
assert.equal(r.status, 200); assert.equal(r.body.username, "scribe_1"); assert.equal(r.body.rev, 0);
const t1 = r.body.token;
assert.ok(!JSON.stringify([...env.ACCOUNTS.m.values()]).includes("inkwell!"), "password never stored");
r = await call("POST", "/v1/register", { username: "scribe_1", password: "another1" });
assert.equal(r.status, 409, "duplicate username");
r = await call("POST", "/v1/login", { username: "scribe_1", password: "wrong!!" });
assert.equal(r.status, 401);
r = await call("POST", "/v1/login", { username: "SCRIBE_1", password: "inkwell!" });
assert.equal(r.status, 200); const t2 = r.body.token; assert.notEqual(t1, t2);
// Saves with revision checks.
r = await call("GET", "/v1/save", null, t1);
assert.equal(r.body.rev, 0); assert.equal(r.body.data, null);
r = await call("PUT", "/v1/save", { base_rev: 0, data: { lumens: 10 }, device: "PC" }, t1);
assert.equal(r.status, 200); assert.equal(r.body.rev, 1);
r = await call("PUT", "/v1/save", { base_rev: 0, data: { lumens: 99 }, device: "Phone" }, t2);
assert.equal(r.status, 409, "stale upload rejected"); assert.equal(r.body.rev, 1); assert.equal(r.body.device, "PC");
r = await call("GET", "/v1/save", null, t2);
assert.deepEqual(r.body.data, { lumens: 10 });
r = await call("PUT", "/v1/save", { base_rev: 0, data: { lumens: 99 }, force: true }, t2);
assert.equal(r.body.rev, 2, "forced upload wins");
r = await call("GET", "/v1/save/meta", null, t1);
assert.equal(r.body.rev, 2);
// Auth failures.
r = await call("GET", "/v1/save", null, "0".repeat(64));
assert.equal(r.status, 401);
// Password change.
r = await call("POST", "/v1/password", { old_password: "nope!!", new_password: "newpass1" }, t1);
assert.equal(r.status, 401);
r = await call("POST", "/v1/password", { old_password: "inkwell!", new_password: "newpass1" }, t1);
assert.equal(r.status, 200);
r = await call("POST", "/v1/login", { username: "scribe_1", password: "newpass1" });
assert.equal(r.status, 200);
// Rate limiting.
for (let i = 0; i < 10; i++) await call("POST", "/v1/login", { username: "scribe_1", password: "bad" + i });
r = await call("POST", "/v1/login", { username: "scribe_1", password: "newpass1" });
assert.equal(r.status, 429, "rate limited");
env.ACCOUNTS.m.delete("rl:scribe_1");
// Logout and delete.
r = await call("POST", "/v1/logout", null, t2);
assert.equal(r.status, 200);
r = await call("GET", "/v1/save", null, t2);
assert.equal(r.status, 401, "logged-out token rejected");
r = await call("DELETE", "/v1/account", { password: "newpass1" }, t1);
assert.equal(r.status, 200);
r = await call("POST", "/v1/login", { username: "scribe_1", password: "newpass1" });
assert.equal(r.status, 401, "deleted account gone");
console.log("server tests passed");

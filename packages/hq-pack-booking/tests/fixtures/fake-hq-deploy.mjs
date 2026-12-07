// A stand-in for `hq deploy <sub> ...` (hq-cli), for tests of `hq-booking.sh deploy`.
// The stub `hq` in booking.test.sh runs it for `hq deploy`. It implements the
// subcommands the launcher calls, with the real CLI's flags, JSON output and
// error lines, and sends the same requests to tests/fixtures/fake-deploy-api.mjs
// at $HQ_DEPLOY_API_URL, so the test can check the request sequence.
//
//   TEST_IDENTITY=login_required   act signed out (the CLI's "Run hq login" error)
//   TEST_HQ_ARGV_LOG=<file>        append each argv as one JSON line
//
// Scope: exactly one of --company <slug> or --personal, like the CLI.

import { appendFileSync, openAsBlob, readFileSync } from "node:fs";

const argv = process.argv.slice(2);
if (process.env.TEST_HQ_ARGV_LOG) appendFileSync(process.env.TEST_HQ_ARGV_LOG, `${JSON.stringify(argv)}\n`);

function die(message) {
  process.stderr.write(`${message}\n`);
  process.exit(1);
}

const pos = [];
const opt = {};
for (let i = 0; i < argv.length; i++) {
  const a = argv[i];
  if (a.startsWith("--")) {
    const key = a.slice(2);
    if (["json", "yes", "personal", "acknowledge-database-billing"].includes(key)) opt[key] = true;
    else opt[key] = argv[++i];
  } else pos.push(a);
}
const [sub, ...args] = pos;
if (Boolean(opt.company) === Boolean(opt.personal)) die("Choose exactly one of --company <slug> or --personal.");
if (process.env.TEST_IDENTITY === "login_required") die("Could not get an HQ sign-in for hq-deploy. Run hq login and retry.");
const base = process.env.HQ_DEPLOY_API_URL;
if (!base) die("HQ_DEPLOY_API_URL is not set (test stand-in).");
const headers = { authorization: "Bearer test-jwt", ...(opt.company ? { "x-org-slug": opt.company } : { "x-hq-deploy-scope": "personal" }) };

async function call(method, path, body) {
  const init = { method, headers: { ...headers } };
  if (body instanceof FormData) init.body = body;
  else if (body !== undefined) {
    init.headers["content-type"] = "application/json";
    init.body = JSON.stringify(body);
  }
  const res = await fetch(base + path, init);
  const json = await res.json().catch(() => null);
  return { status: res.status, json };
}
function okOrDie(r) {
  if (r.status === 401) die("hq-deploy rejected your sign-in. Run hq login and retry.");
  if (r.status < 200 || r.status > 299) die(`hq-deploy rejected the operation (HTTP ${r.status}).`);
  return r.json ?? {};
}
const out = (v) => process.stdout.write(`${JSON.stringify(v)}\n`);
const appRoute = (id) => `/api/apps/${encodeURIComponent(id)}`;

switch (sub) {
  case "list": {
    const body = okOrDie(await call("GET", "/api/apps"));
    out({ company: opt.company ?? null, query: args[0] ?? null, apps: body.apps });
    break;
  }
  case "create": {
    const created = okOrDie(await call("POST", "/api/apps", { name: args[0], type: opt.type ?? "static" }));
    if (!created.id) die("hq-deploy response is missing id.");
    out(created);
    break;
  }
  case "app-info": {
    const r = okOrDie(await call("GET", appRoute(args[0])));
    const meta = { id: r.id, subdomain: r.subdomain };
    for (const k of ["name", "type", "accessMode"]) if (typeof r[k] === "string") meta[k] = r[k];
    for (const k of ["database", "passwordProtected"]) if (typeof r[k] === "boolean") meta[k] = r[k];
    out(meta);
    break;
  }
  case "enable-database": {
    if (!opt["acknowledge-database-billing"]) die("Obtain explicit database billing approval before passing --acknowledge-database-billing.");
    okOrDie(await call("PATCH", appRoute(args[0]), { database: true, databaseBillingAcknowledged: true }));
    out({ appId: args[0], database: true });
    break;
  }
  case "password-gate": {
    const password = readFileSync(opt["password-file"], "utf8").replace(/\r?\n$/, "");
    okOrDie(await call("POST", `${appRoute(args[0])}/access-mode`, { mode: "password", password }));
    out({ app: args[0], mode: "password" });
    break;
  }
  case "access": {
    const mode = opt.mode;
    if (!["company", "selected", "public"].includes(mode)) die("Use --mode company, selected or public.");
    if (mode === "public" && !opt.yes) die(`Refusing to change access for '${args[0]}' without approval. Re-run with --yes to confirm. Nothing was changed.`);
    okOrDie(await call("PUT", `${appRoute(args[0])}/access-policy`, { mode, companyUid: "cmp_test", users: [], groups: [] }));
    out({ company: opt.company, app: args[0], policy: { mode } });
    break;
  }
  case "upload-app": {
    const [appId, archive] = args;
    const form = new FormData();
    form.set("type", "app");
    form.set("file", await openAsBlob(archive, { type: "application/gzip" }), "upload.tar.gz");
    if (opt["acknowledge-database-billing"]) form.set("database_billing_acknowledged", "true");
    const r = await call("POST", `${appRoute(appId)}/deploy`, form);
    const code = r.json?.code ?? r.json?.error?.code;
    if (r.status === 409 && code === "DATABASE_BILLING_ACK_REQUIRED") die("This deployment needs database billing approval. Obtain approval before acknowledging billing.");
    if (r.status !== 200) die("Could not confirm the app upload. Check deployment history before trying again.");
    const { deployId, version, status, statusUrl } = r.json ?? {};
    if (r.json?.appId !== appId || statusUrl !== `${appRoute(appId)}/deploys/${deployId}/status`) die("The deploy service returned an invalid receipt. Check deployment history before trying again.");
    out({ appId, deployId, version, status, statusUrl });
    break;
  }
  default:
    die(`error: unknown command '${sub}' (test stand-in)`);
}

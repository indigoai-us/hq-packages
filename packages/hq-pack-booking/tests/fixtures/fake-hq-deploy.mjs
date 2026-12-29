// A stand-in for `hq deploy <sub> ...` (hq-cli), for tests of `hq-booking.sh deploy`.
// The stub `hq` in booking.test.sh runs it for `hq deploy`. It mirrors the
// subcommands the launcher calls (hq-cli src/commands/deploy-*.ts): the same
// flags, requests, checks, JSON output (pretty-printed where the CLI does) and
// error lines, sent to tests/fixtures/fake-deploy-api.mjs at $HQ_DEPLOY_API_URL
// so the test can check the request sequence.
//
//   TEST_IDENTITY=login_required   act signed out, with the CLI's error lines
//   TEST_COMPANY_UID_FAIL=1        `access` cannot look up the company id
//   TEST_FAIL_PASSWORD_GATE=1      `password-gate` fails after reading the file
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
if (process.env.TEST_IDENTITY === "login_required") {
  // `hq deploy list` hides the identity error behind its generic line.
  die(sub === "list" ? "Deploy list command failed." : "Could not get an HQ sign-in for hq-deploy. Run hq login and try again.");
}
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
const outPretty = (v) => process.stdout.write(`${JSON.stringify(v, null, 2)}\n`); // the CLI's safeJson
const appRoute = (id) => `/api/apps/${encodeURIComponent(id)}`;
const APP_ID = /^(?:[a-f0-9]{8}-(?:[a-f0-9]{4}-){3}[a-f0-9]{12}|app_[A-Za-z0-9_-]+)$/i;

switch (sub) {
  case "list": {
    const body = okOrDie(await call("GET", "/api/apps"));
    outPretty({ company: opt.company ?? null, query: args[0] ?? null, apps: body.apps });
    break;
  }
  case "create": {
    if (!["static", "app", "ssr"].includes(opt.type ?? "static")) die("Provide a name and type static, app or ssr.");
    const created = okOrDie(await call("POST", "/api/apps", { name: args[0], type: opt.type ?? "static" }));
    if (!created.id) die("hq-deploy response is missing id.");
    out(created);
    break;
  }
  case "app-info": {
    const r = okOrDie(await call("GET", appRoute(args[0])));
    if (r.id !== args[0]) die("hq-deploy returned a different app id.");
    if (typeof r.subdomain !== "string" || !r.subdomain) die("hq-deploy response is missing subdomain.");
    const meta = { id: r.id, subdomain: r.subdomain };
    for (const k of ["name", "type", "accessMode"]) if (typeof r[k] === "string") meta[k] = r[k];
    for (const k of ["active", "passwordProtected", "privateMode", "database"]) if (typeof r[k] === "boolean") meta[k] = r[k];
    out(meta);
    break;
  }
  case "enable-database": {
    if (!APP_ID.test(args[0] ?? "")) die("Use the app ID shown by hq deploy list.");
    if (!opt["acknowledge-database-billing"]) die("Obtain explicit database billing approval before passing --acknowledge-database-billing.");
    const r = await call("PATCH", appRoute(args[0]), { database: true, databaseBillingAcknowledged: true });
    if (r.status !== 200) die(`Could not confirm database enablement (HTTP ${r.status}). Check the app's database setting before trying again.`);
    if (r.json?.id !== args[0] || r.json.database !== true) die("The deploy service returned an invalid database setting receipt. Check the app's database setting before trying again.");
    out({ appId: args[0], database: true });
    break;
  }
  case "password-gate": {
    const password = readFileSync(opt["password-file"], "utf8").replace(/\r?\n$/, "");
    if (!password || password.length > 4096) die("Password file must contain 1–4096 characters.");
    if (process.env.TEST_FAIL_PASSWORD_GATE === "1") die("hq-deploy rejected the operation (HTTP 500).");
    okOrDie(await call("POST", `${appRoute(args[0])}/access-mode`, { mode: "password", password }));
    out({ app: args[0], mode: "password" });
    break;
  }
  case "access": {
    const app = args[0];
    const mode = opt.mode;
    if (!["company", "selected", "public"].includes(mode)) die(`Unknown access mode '${mode}'. Use one of: company, selected, public.`);
    if (!APP_ID.test(app ?? "")) die("test stand-in: pass an app id");
    const policy = okOrDie(await call("GET", `${appRoute(app)}/access-policy`));
    const record = okOrDie(await call("GET", appRoute(app)));
    if (record.id !== app || typeof record.passwordProtected !== "boolean") die("Could not verify the app's password protection. Nothing was changed.");
    const companyUid = policy.companyUid || record.companyUid || (process.env.TEST_COMPANY_UID_FAIL === "1" ? "" : "cmp_test");
    if (!companyUid) die(`Could not find the HQ company id for '${opt.company}'. Check --company, run 'hq login', and retry.`);
    const removesPassword = policy.mode === "password" || record.passwordProtected === true;
    const goesPublic = mode === "public" && policy.mode !== "public";
    if ((removesPassword || goesPublic) && !opt.yes) die(`Refusing to change access for '${app}' without approval. Re-run with --yes to confirm. Nothing was changed.`);
    const updated = okOrDie(await call("PUT", `${appRoute(app)}/access-policy`, { mode, companyUid, users: [], groups: [] }));
    outPretty({ company: opt.company, app, policy: { appId: updated.appId, mode: updated.mode, companyUid: updated.companyUid, users: [], groups: [] } });
    break;
  }
  case "upload-app": {
    const [appId, archive] = args;
    if (!APP_ID.test(appId ?? "")) die("Use the app ID shown by hq deploy list.");
    const blob = await openAsBlob(archive, { type: "application/gzip" }).catch(() => null);
    if (!blob) die("Could not read the archive. Check the file path and permissions.");
    if (blob.size > 100 * 1024 * 1024) die("The archive exceeds 100 MiB. Rebuild a smaller archive.");
    const magic = new Uint8Array(await blob.slice(0, 2).arrayBuffer());
    if (magic[0] !== 0x1f || magic[1] !== 0x8b) die("Choose a gzip archive produced by the app build.");
    const form = new FormData();
    form.set("type", "app");
    form.set("file", blob, "upload.tar.gz");
    if (opt["acknowledge-database-billing"]) form.set("database_billing_acknowledged", "true");
    const r = await call("POST", `${appRoute(appId)}/deploy`, form);
    const code = r.json?.code ?? r.json?.error?.code;
    if (r.status === 409 && code === "DATABASE_BILLING_ACK_REQUIRED") die("This deployment needs database billing approval. Obtain approval before acknowledging billing.");
    if (r.status !== 200) die("Could not confirm the app upload. Check deployment history before trying again.");
    const { deployId, version, status, statusUrl } = r.json ?? {};
    if (r.json?.appId !== appId || typeof deployId !== "string" || !/^[A-Za-z0-9_-]+$/.test(deployId)
        || typeof version !== "number" || !Number.isSafeInteger(version) || version < 1
        || typeof status !== "string" || !/^[a-z][a-z0-9_-]*$/.test(status)
        || statusUrl !== `${appRoute(appId)}/deploys/${deployId}/status`) {
      die("The deploy service returned an invalid receipt. Check deployment history before trying again.");
    }
    out({ appId, deployId, version, status, statusUrl });
    break;
  }
  default:
    die(`error: unknown command '${sub}' (test stand-in)`);
}

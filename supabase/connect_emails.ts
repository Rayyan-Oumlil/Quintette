// Connects the real project to the email service, in one run: see "Emails" in docs/setup.md.
//   deno run -A supabase/connect_emails.ts check     shows what is set, changes nothing
//   deno run -A supabase/connect_emails.ts connect   sets everything
// It never opens sign-ups.
import { parse } from "jsr:@std/jsonc@1.0.2";

type Settings = Record<string, unknown>;

/** The sign-in settings of the local server, under the names the real project uses. */
// deno-lint-ignore no-explicit-any
export function wantedSettings(config: any, readTemplate: (path: string) => string): Settings {
  const { email, mfa, rate_limit } = config.auth;
  const settings: Settings = {
    mailer_otp_length: email.otp_length,
    mailer_otp_exp: email.otp_expiry,
    mfa_totp_enroll_enabled: mfa.totp.enroll_enabled,
    mfa_totp_verify_enabled: mfa.totp.verify_enabled,
  };
  for (const kind of ["magic_link", "confirmation"]) {
    settings[`mailer_subjects_${kind}`] = email.template[kind].subject;
    settings[`mailer_templates_${kind}_content`] = readTemplate(email.template[kind].content_path);
  }
  // Only counts once our own email service is connected.
  settings.rate_limit_email_sent = rate_limit.email_sent;
  return settings;
}

export type Smtp = { host: string; user: string; pass: string; from: string; name: string };

/** Port 465, because Supabase functions can't use 25 or 587. */
export const smtpSettings = (s: Smtp): Settings => ({
  smtp_host: s.host,
  smtp_port: "465",
  smtp_user: s.user,
  smtp_pass: s.pass,
  smtp_admin_email: s.from,
  smtp_sender_name: s.name,
});

const quote = (text: string) => `'${text.replaceAll("'", "''")}'`;

export const saveInVault = (name: string, value: string) =>
  `select case when exists (select 1 from vault.secrets where name = ${quote(name)})
  then (select vault.update_secret(id, ${quote(value)})::text from vault.secrets where name = ${quote(name)})
  else vault.create_secret(${quote(value)}, ${quote(name)})::text end;`;

export function need(name: string): string {
  const value = Deno.env.get(name)?.trim();
  if (!value) throw new Error(`${name} is missing`);
  return value;
}

const here = new URL("./", import.meta.url);

/** The real project, through Supabase's management API. */
export function openProject() {
  const url: string = JSON.parse(Deno.readTextFileSync(new URL("../app/env/live.json", here))).SUPABASE_URL;
  const project = `https://api.supabase.com/v1/projects/${new URL(url).hostname.split(".")[0]}`;
  const token = need("SUPABASE_ACCESS_TOKEN");

  async function api(method: string, path: string, body?: unknown) {
    const response = await fetch(project + path, {
      method,
      headers: { authorization: `Bearer ${token}`, "content-type": "application/json" },
      body: body === undefined ? undefined : JSON.stringify(body),
    });
    const text = await response.text();
    // The answer could repeat what we sent, so only its status is shown.
    if (!response.ok) throw new Error(`${method} ${path} answered ${response.status}`);
    return text ? JSON.parse(text) : null;
  }
  const sql = (query: string) => api("POST", "/database/query", { query });
  return { url, api, sql };
}

/** The function and the database share a password. Running this again keeps it. */
export async function sharedKey(sql: (query: string) => Promise<{ key: string }[]>, name: string): Promise<string> {
  const saved = await sql(`select decrypted_secret as key from vault.decrypted_secrets where name = ${quote(name)};`);
  const key = saved[0]?.key ??
    Array.from(crypto.getRandomValues(new Uint8Array(32)), (b) => b.toString(16).padStart(2, "0")).join("");
  if (Deno.env.get("GITHUB_ACTIONS")) console.log(`::add-mask::${key}`);
  return key;
}

/** Asks a function if its service accepts us. New secrets take a moment to reach it. */
export async function askReady(sender: string, key: string): Promise<{ ready: boolean; answer: string }> {
  let answer = "";
  for (let tries = 0; tries < 12; tries++) {
    const response = await fetch(`${sender}?check`, { method: "POST", headers: { "x-key": key } });
    answer = response.ok ? await response.text() : `status ${response.status}`;
    if (response.ok && JSON.parse(answer).ready) return { ready: true, answer };
    await new Promise((done) => setTimeout(done, 5000));
  }
  return { ready: false, answer };
}

export async function main(mode: string) {
  const { url, api, sql } = openProject();

  const wanted = wantedSettings(
    parse(Deno.readTextFileSync(new URL("config.jsonc", here))),
    (path) => Deno.readTextFileSync(new URL(`../${path}`, here)),
  );

  if (mode === "connect") {
    const smtp: Smtp = {
      host: need("SMTP_HOST"),
      user: need("SMTP_USER"),
      pass: need("SMTP_PASS"),
      from: need("EMAIL_FROM"),
      name: need("SENDER_NAME"),
    };
    if (!/^[^\s@<>]+@[^\s@<>]+$/.test(smtp.from)) throw new Error("EMAIL_FROM must be only an address");

    const key = await sharedKey(sql, "send_emails_key");
    await api("POST", "/secrets", Object.entries({
      SEND_EMAILS_KEY: key,
      SMTP_HOST: smtp.host,
      SMTP_PORT: "465",
      SMTP_USER: smtp.user,
      SMTP_PASS: smtp.pass,
      EMAIL_FROM: `${smtp.name} <${smtp.from}>`,
      APP_URL: need("APP_URL"),
      TEAM_URL: need("TEAM_URL"),
    }).map(([name, value]) => ({ name, value })));

    // Sign-in codes only move to the email service once it accepts our password.
    const sender = `${url}/functions/v1/send-emails`;
    const { ready, answer } = await askReady(sender, key);
    if (!ready) {
      throw new Error(`The email service did not accept us (${answer}). Sign-in emails were not changed.`);
    }
    await sql(saveInVault("send_emails_url", sender) + "\n" + saveInVault("send_emails_key", key));
    await api("PATCH", "/config/auth", { ...smtpSettings(smtp), ...wanted });
    console.log("Connected. Sign-ups were not touched.\n");
  }

  const live = await api("GET", "/config/auth");
  for (const [name, value] of Object.entries(wanted)) {
    const same = String(live[name]).trim() === String(value).trim();
    console.log(`${same ? "ok     " : "NOT SET"} ${name}`);
  }
  console.log(`${live.smtp_host ? "ok     " : "NOT SET"} email service: ${live.smtp_host || "Supabase's own, for tests only"}`);
  const secrets = new Set((await api("GET", "/secrets")).map((s: { name: string }) => s.name));
  for (const name of ["SEND_EMAILS_KEY", "SMTP_HOST", "SMTP_PORT", "SMTP_USER", "SMTP_PASS", "EMAIL_FROM", "APP_URL", "TEAM_URL"]) {
    console.log(`${secrets.has(name) ? "ok     " : "NOT SET"} secret ${name}`);
  }
  const vault = await sql("select name from vault.secrets where name in ('send_emails_url', 'send_emails_key');");
  console.log(`${vault.length === 2 ? "ok     " : "NOT SET"} the database can wake send-emails`);
  console.log(`Sign-ups are ${live.disable_signup ? "closed" : "OPEN"}.`);
}

if (import.meta.main) {
  const mode = Deno.args[0];
  if (mode !== "check" && mode !== "connect") throw new Error("Say check or connect");
  await main(mode);
}

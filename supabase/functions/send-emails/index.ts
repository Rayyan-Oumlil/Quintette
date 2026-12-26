// Sends the emails that are due. The database calls this every minute when there
// is something to send, and decides what: see 20261225100000_emails.sql.
import nodemailer from "npm:nodemailer@7.0.11";
import { compose, type Email } from "./texts.ts";

const env = (name: string) => {
  const value = Deno.env.get(name);
  if (!value) throw new Error(`${name} is not set`);
  return value;
};

/** New projects have named secret keys. Older ones, and the local server, have one. */
const databaseKey = () => {
  const named = Deno.env.get("SUPABASE_SECRET_KEYS");
  return named ? JSON.parse(named).default as string : env("SUPABASE_SERVICE_ROLE_KEY");
};

async function call(name: string, body: unknown): Promise<Response> {
  const key = databaseKey();
  const headers: Record<string, string> = { apikey: key, "content-type": "application/json" };
  if (key.startsWith("eyJ")) headers.authorization = `Bearer ${key}`;
  const response = await fetch(`${env("SUPABASE_URL")}/rest/v1/rpc/${name}`, {
    method: "POST",
    headers,
    body: JSON.stringify(body),
  });
  if (!response.ok) throw new Error(`${name} answered ${response.status}`);
  return response;
}

async function sameKey(given: string, expected: string): Promise<boolean> {
  const hash = async (s: string) => new Uint8Array(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(s)));
  const [a, b] = await Promise.all([hash(given), hash(expected)]);
  return a.reduce((diff, byte, i) => diff | (byte ^ b[i]), 0) === 0;
}

Deno.serve(async (request) => {
  if (!await sameKey(request.headers.get("x-key") ?? "", env("SEND_EMAILS_KEY"))) {
    return new Response(null, { status: 401 });
  }
  const links = { app: env("APP_URL"), team: env("TEAM_URL") };
  const from = env("EMAIL_FROM");
  const port = Number(env("SMTP_PORT"));
  const user = Deno.env.get("SMTP_USER");
  const smtp = nodemailer.createTransport({
    host: env("SMTP_HOST"),
    port,
    secure: port === 465,
    connectionTimeout: 10_000,
    socketTimeout: 20_000,
    ...(user && { auth: { user, pass: env("SMTP_PASS") } }),
  });

  // Asked by connect_emails.ts: can we sign in to the email service? Nothing is sent.
  if (new URL(request.url).searchParams.has("check")) {
    try {
      await smtp.verify();
      return Response.json({ ready: true });
    } catch (error) {
      return Response.json({ ready: false, error: (error as { code?: string }).code ?? (error as Error).name });
    } finally {
      smtp.close();
    }
  }

  let sent = 0;
  let failed = 0;
  const emails: Email[] = await (await call("claim_emails", { p_limit: 40 })).json();
  for (const email of emails) {
    try {
      await smtp.sendMail({ from, to: email.to, ...compose(email, links) });
      await call("email_sent", { p_id: email.id });
      sent++;
    } catch (error) {
      // It comes back in a few minutes. The address stays out of the logs.
      failed++;
      const code = (error as { code?: string }).code ?? (error as Error).name;
      console.error(`${email.kind} ${email.id} not sent: ${code}`);
    }
  }
  smtp.close();
  return Response.json({ sent, failed });
});

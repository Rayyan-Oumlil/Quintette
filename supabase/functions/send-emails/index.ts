// Sends the emails that are due. The database calls this every minute when there
// is something to send, and decides what: see 20261225100000_emails.sql.
import nodemailer from "npm:nodemailer@7.0.11";
import { call, env, sameKey } from "../_shared/server.ts";
import { compose, type Email } from "./texts.ts";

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

// Sends the notifications that are due to iPhones. The database calls this every
// minute when there is something to send: see 20261226140000_phone_notifications.sql.
import { call, env, sameKey } from "../_shared/server.ts";
import { send, sign } from "./apple.ts";
import type { Push } from "./texts.ts";

Deno.serve(async (request) => {
  if (!await sameKey(request.headers.get("x-key") ?? "", env("SEND_PUSHES_KEY"))) {
    return new Response(null, { status: 401 });
  }
  const [key, keyId, teamId] = [env("APNS_KEY"), env("APNS_KEY_ID"), env("APNS_TEAM_ID")];
  const apple = {
    url: Deno.env.get("APNS_URL") ?? "https://api.push.apple.com",
    topic: Deno.env.get("APNS_TOPIC") ?? "ca.campusmeetups.campusMeetups",
  };

  // Asks Apple about a phone that does not exist. Only a proof it accepts gets that far.
  if (new URL(request.url).searchParams.has("check")) {
    const auth = await sign(key, keyId, teamId);
    const nobody: Push = { id: "check", kind: "reply", locale: "fr", time_zone: "UTC", starts_at: null, deadline: null, tokens: null };
    const answer = await send(nobody, "0".repeat(64), { ...apple, auth });
    if (answer === "gone") await call("save_push_auth", { p_token: auth });
    return Response.json({ ready: answer === "gone", answer });
  }

  const { pushes, auth: saved }: { pushes: Push[]; auth: string | null } =
    await (await call("claim_pushes", { p_limit: 100 })).json();
  let auth = saved;
  if (!auth) {
    auth = await sign(key, keyId, teamId);
    await call("save_push_auth", { p_token: auth });
  }
  const to = { ...apple, auth };

  let sent = 0;
  let failed = 0;
  for (const push of pushes) {
    try {
      const tokens = push.tokens ?? [];
      const results = await Promise.all(tokens.map((token) => send(push, token, to)));
      const problem = results.find((r) => r !== "sent" && r !== "gone");
      // One phone that heard it is enough: another try would reach it twice.
      if (problem && !results.includes("sent")) throw new Error(problem);
      await call("push_sent", { p_id: push.id, p_gone: tokens.filter((_, i) => results[i] === "gone") });
      sent++;
    } catch (error) {
      // It comes back in a few minutes. The phone's address stays out of the logs.
      failed++;
      const message = (error as Error).message;
      console.error(`${push.kind} ${push.id} not sent: ${/^\w+$/.test(message) ? message : (error as Error).name}`);
    }
  }
  return Response.json({ sent, failed });
});

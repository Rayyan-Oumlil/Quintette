// Connects the real project to Apple's notifications, in one run: see "Notifications" in docs/setup.md.
//   deno run -A supabase/connect_notifications.ts check     shows what is set, changes nothing
//   deno run -A supabase/connect_notifications.ts connect   sets everything
import { askReady, need, openProject, saveInVault, sharedKey } from "./connect_emails.ts";

const secrets = ["SEND_PUSHES_KEY", "APNS_KEY", "APNS_KEY_ID", "APNS_TEAM_ID"];

export async function main(mode: string) {
  const { url, api, sql } = openProject();

  if (mode === "connect") {
    const apple = { APNS_KEY: need("APNS_KEY"), APNS_KEY_ID: need("APNS_KEY_ID"), APNS_TEAM_ID: need("APNS_TEAM_ID") };
    if (!apple.APNS_KEY.includes("BEGIN PRIVATE KEY")) throw new Error("APNS_KEY must be all the text of the .p8 file");

    const key = await sharedKey(sql, "send_pushes_key");
    await api("POST", "/secrets", Object.entries({ SEND_PUSHES_KEY: key, ...apple }).map(([name, value]) => ({ name, value })));

    // The database only starts to send once Apple accepts the key.
    const sender = `${url}/functions/v1/send-pushes`;
    const { ready, answer } = await askReady(sender, key);
    if (!ready) throw new Error(`Apple did not accept us (${answer}). No notification will be sent.`);
    await sql(saveInVault("send_pushes_url", sender) + "\n" + saveInVault("send_pushes_key", key));
    console.log("Connected.\n");
  }

  const set = new Set((await api("GET", "/secrets")).map((s: { name: string }) => s.name));
  for (const name of secrets) console.log(`${set.has(name) ? "ok     " : "NOT SET"} secret ${name}`);
  const vault = await sql("select name from vault.secrets where name in ('send_pushes_url', 'send_pushes_key');");
  console.log(`${vault.length === 2 ? "ok     " : "NOT SET"} the database can wake send-pushes`);
}

if (import.meta.main) {
  const mode = Deno.args[0];
  if (mode !== "check" && mode !== "connect") throw new Error("Say check or connect");
  await main(mode);
}

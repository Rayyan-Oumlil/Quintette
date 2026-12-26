import { parse } from "jsr:@std/jsonc@1.0.2";
import { saveInVault, smtpSettings, wantedSettings } from "./connect_emails.ts";

const read = (path: string) => Deno.readTextFileSync(new URL(`../${path}`, import.meta.url));
const settings = wantedSettings(parse(read("supabase/config.jsonc")), read);

function equal(actual: unknown, expected: unknown) {
  if (actual !== expected) throw new Error(`got ${JSON.stringify(actual)}, wanted ${JSON.stringify(expected)}`);
}

Deno.test("the code has the length the app asks for, and the time the email says", () => {
  equal(settings.mailer_otp_length, 6);
  equal(settings.mailer_otp_exp, 600);
});

Deno.test("both sign-in emails carry the code in two languages, and no link", () => {
  for (const kind of ["magic_link", "confirmation"]) {
    equal(String(settings[`mailer_subjects_${kind}`]).includes("{{ .Token }}"), true);
    const body = String(settings[`mailer_templates_${kind}_content`]);
    equal(body.includes("{{ .Token }}"), true);
    equal(body.includes("10 minutes et") && body.includes("10 minutes and"), true);
    // Mail scanners open links, which can use up a sign-in.
    equal(/href|URL/.test(body), false);
  }
});

Deno.test("nothing here can open sign-ups or change the site's address", () => {
  const all = { ...settings, ...smtpSettings({ host: "h", user: "u", pass: "p", from: "a@b.c", name: "n" }) };
  for (const name of Object.keys(all)) equal(/signup|site_url|uri_allow|hook/.test(name), false);
  equal(Object.values(all).includes(undefined), false);
});

Deno.test("a quote in a secret stays inside the text", () => {
  equal(saveInVault("n", "a'b").includes("'a''b'"), true);
});

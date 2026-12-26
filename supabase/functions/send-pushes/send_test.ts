import { send, sign } from "./apple.ts";
import { compose, type Push } from "./texts.ts";

const push = (over: Partial<Push>): Push => ({
  id: "1",
  kind: "invited",
  locale: "fr",
  time_zone: "America/Toronto",
  starts_at: "2026-07-16T21:30:00Z",
  deadline: "2026-07-14T16:00:00Z",
  tokens: ["aa"],
  ...over,
});
const equal = (actual: unknown, expected: unknown) => {
  if (JSON.stringify(actual) !== JSON.stringify(expected)) {
    throw new Error(`got ${JSON.stringify(actual)}, wanted ${JSON.stringify(expected)}`);
  }
};

Deno.test("every kind has words in both languages that fit a locked screen", () => {
  for (const kind of ["invited", "answer_soon", "reconfirm", "feedback", "no_group", "city_open", "cancelled", "reply", "message"]) {
    for (const locale of ["fr", "en"]) {
      const { title, body } = compose(push({ kind, locale }));
      if (/undefined|null|NaN/.test(title + body) || title.length > 32 || body.length > 110) {
        throw new Error(`${kind} ${locale}: ${title} / ${body}`);
      }
    }
  }
  equal(compose(push({})).body, "Jeudi 16 juillet, 17\u00a0h\u00a030. Dis si tu viens avant mardi 14 juillet, 12\u00a0h.");
});

Deno.test("an answer to a report does not mention a report", () => {
  for (const locale of ["fr", "en"]) {
    const { title, body } = compose(push({ kind: "reply", locale }));
    if (/signal|report/i.test(title + body)) throw new Error(body);
  }
});

Deno.test("the proof for Apple can be checked with the public key", async () => {
  const pair = await crypto.subtle.generateKey({ name: "ECDSA", namedCurve: "P-256" }, true, ["sign", "verify"]);
  const der = new Uint8Array(await crypto.subtle.exportKey("pkcs8", pair.privateKey));
  const lines = btoa(String.fromCharCode(...der)).match(/.{1,64}/g)!;
  const bytes = (s: string) => Uint8Array.from(atob(s.replaceAll("-", "+").replaceAll("_", "/")), (c) => c.charCodeAt(0));
  // As in the file, and as some dashboards save it, on one line.
  for (const newline of ["\n", "\\n"]) {
    const pem = ["-----BEGIN PRIVATE KEY-----", ...lines, "-----END PRIVATE KEY-----"].join(newline);
    const [head, claims, signature] = (await sign(pem, "KEY1", "TEAM1", 1_800_000_000_000)).split(".");
    equal(JSON.parse(atob(head)), { alg: "ES256", kid: "KEY1" });
    equal(JSON.parse(atob(claims)), { iss: "TEAM1", iat: 1_800_000_000 });
    const text = new TextEncoder().encode(`${head}.${claims}`);
    equal(await crypto.subtle.verify({ name: "ECDSA", hash: "SHA-256" }, pair.publicKey, bytes(signature), text), true);
  }
});

Deno.test("Apple's answers", async () => {
  let answer = new Response(null);
  let seen: { path: string; headers: Headers } | undefined;
  const server = Deno.serve({ port: 0, onListen: () => {} }, (r) => {
    seen = { path: new URL(r.url).pathname, headers: new Headers(r.headers) };
    return answer;
  });
  const to = { url: `http://localhost:${server.addr.port}`, topic: "app", auth: "x" };
  const now = Date.parse("2026-07-14T12:00:00Z");
  equal(await send(push({}), "aa", to, now), "sent");
  equal(seen!.path, "/3/device/aa");
  equal(seen!.headers.get("apns-topic"), "app");
  equal(seen!.headers.get("apns-expiration"), String(Date.parse("2026-07-14T16:00:00Z") / 1000));
  answer = Response.json({ reason: "Unregistered" }, { status: 410 });
  equal(await send(push({}), "aa", to, now), "gone");
  answer = Response.json({ reason: "TooManyRequests" }, { status: 429 });
  equal(await send(push({}), "aa", to, now), "TooManyRequests");
  answer = new Response("oops", { status: 503 });
  equal(await send(push({}), "aa", to, now), "503");
  await server.shutdown();
});

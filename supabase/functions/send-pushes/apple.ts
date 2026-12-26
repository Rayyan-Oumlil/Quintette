// Talks to the Apple Push Notification service (APNs), over HTTP/2.
import { compose, type Push } from "./texts.ts";

const base64url = (data: Uint8Array | string) => {
  const bytes = typeof data === "string" ? new TextEncoder().encode(data) : data;
  return btoa(String.fromCharCode(...bytes)).replaceAll("+", "-").replaceAll("/", "_").replaceAll("=", "");
};

/** Signs the proof that the notifications come from us. Apple accepts it for an hour. */
export async function sign(key: string, keyId: string, teamId: string, now = Date.now()): Promise<string> {
  const der = Uint8Array.from(atob(key.replace(/-----[^-]+-----|\s|\\n/g, "")), (c) => c.charCodeAt(0));
  const p8 = await crypto.subtle.importKey("pkcs8", der, { name: "ECDSA", namedCurve: "P-256" }, false, ["sign"]);
  const text = `${base64url(JSON.stringify({ alg: "ES256", kid: keyId }))}.${
    base64url(JSON.stringify({ iss: teamId, iat: Math.floor(now / 1000) }))
  }`;
  const signature = await crypto.subtle.sign({ name: "ECDSA", hash: "SHA-256" }, p8, new TextEncoder().encode(text));
  return `${text}.${base64url(new Uint8Array(signature))}`;
}

/** Apple's words for a phone that no longer has the app, or never had this one. */
const gone = new Set(["Unregistered", "ExpiredToken", "BadDeviceToken", "DeviceTokenNotForTopic"]);

export type Result = "sent" | "gone" | string;

export async function send(
  push: Push,
  token: string,
  to: { url: string; topic: string; auth: string },
  now = Date.now(),
): Promise<Result> {
  const { title, body, tab } = compose(push);
  // Late news is not delivered: a phone that was off does not hear about a seat that is gone.
  const until = push.deadline ?? push.starts_at;
  const expires = Math.min(until ? Date.parse(until) : Infinity, now + 24 * 60 * 60 * 1000);
  const response = await fetch(`${to.url}/3/device/${token}`, {
    method: "POST",
    headers: {
      authorization: `bearer ${to.auth}`,
      "apns-topic": to.topic,
      "apns-push-type": "alert",
      "apns-priority": "10",
      "apns-expiration": String(Math.floor(Math.max(expires, now) / 1000)),
      // A second try replaces the first instead of showing twice.
      "apns-collapse-id": push.id,
    },
    body: JSON.stringify({ aps: { alert: { title, body }, sound: "default" }, tab }),
  });
  const reason = response.ok ? "" : (await response.json().catch(() => ({}))).reason ?? String(response.status);
  await response.body?.cancel().catch(() => {});
  return response.ok ? "sent" : gone.has(reason) ? "gone" : reason;
}

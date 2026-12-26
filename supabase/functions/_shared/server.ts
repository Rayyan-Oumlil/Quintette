// What the functions that the database wakes have in common.

export const env = (name: string) => {
  const value = Deno.env.get(name);
  if (!value) throw new Error(`${name} is not set`);
  return value;
};

/** New projects have named secret keys. Older ones, and the local server, have one. */
const databaseKey = () => {
  const named = Deno.env.get("SUPABASE_SECRET_KEYS");
  return named ? JSON.parse(named).default as string : env("SUPABASE_SERVICE_ROLE_KEY");
};

/** Calls a database function that only the server may use. */
export async function call(name: string, body: unknown): Promise<Response> {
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

/** Compares without telling, by the time it takes, how much of the key was right. */
export async function sameKey(given: string, expected: string): Promise<boolean> {
  const hash = async (s: string) => new Uint8Array(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(s)));
  const [a, b] = await Promise.all([hash(given), hash(expected)]);
  return a.reduce((diff, byte, i) => diff | (byte ^ b[i]), 0) === 0;
}

/** « jeudi 9 juillet, 17 h 30 », "Thursday, July 9, 5:30 pm" in the city's time. */
export function moment(iso: string, locale: string, timeZone: string): string {
  const at = new Date(iso);
  const tag = locale === "en" ? "en-CA" : "fr-CA";
  const day = new Intl.DateTimeFormat(tag, { weekday: "long", month: "long", day: "numeric", timeZone }).format(at);
  const parts = new Intl.DateTimeFormat("en-CA", { hour: "numeric", minute: "2-digit", hourCycle: "h23", timeZone })
    .formatToParts(at);
  const part = (type: string) => Number(parts.find((p) => p.type === type)!.value);
  const [hour, minute] = [part("hour"), part("minute")];
  const mm = String(minute).padStart(2, "0");
  if (locale !== "en") return `${day}, ${hour}\u00a0h${minute ? `\u00a0${mm}` : ""}`;
  return `${day}, ${hour % 12 || 12}${minute ? `:${mm}` : ""}\u00a0${hour < 12 ? "am" : "pm"}`;
}

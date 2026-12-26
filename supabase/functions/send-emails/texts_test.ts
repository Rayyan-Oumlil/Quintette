import { moment } from "../_shared/moment.ts";
import { compose, type Email } from "./texts.ts";

const links = { app: "https://app.example/?a=1&b=2", team: "https://team.example" };
const email = (over: Partial<Email>): Email => ({
  id: "1",
  kind: "invited",
  to: "a@example.com",
  locale: "fr",
  time_zone: "America/Toronto",
  starts_at: "2026-07-16T21:30:00Z",
  deadline: "2026-07-14T16:00:00Z",
  amount: null,
  urgent: null,
  ...over,
});

function equal(actual: unknown, expected: unknown) {
  if (actual !== expected) throw new Error(`got ${JSON.stringify(actual)}, wanted ${JSON.stringify(expected)}`);
}
function has(text: string, part: string, wanted = true) {
  if (text.includes(part) !== wanted) throw new Error(`${wanted ? "missing" : "unexpected"} ${part} in ${text}`);
}

Deno.test("times are the city's, in the person's language", () => {
  equal(moment("2026-07-16T21:30:00Z", "fr", "America/Toronto"), "jeudi 16 juillet, 17\u00a0h\u00a030");
  equal(moment("2026-07-16T21:30:00Z", "en", "America/Toronto"), "Thursday, July 16, 5:30\u00a0pm");
  equal(moment("2026-07-14T16:00:00Z", "fr", "America/Toronto"), "mardi 14 juillet, 12\u00a0h");
  equal(moment("2026-07-14T16:00:00Z", "en", "America/Vancouver"), "Tuesday, July 14, 9\u00a0am");
});

Deno.test("every kind has words in both languages", () => {
  for (const kind of ["invited", "answer_soon", "reconfirm", "feedback", "no_group", "city_open", "cancelled", "suspended", "paused", "unused", "reply", "report", "report_late", "approve", "approve_late"]) {
    for (const locale of ["fr", "en"]) {
      const { subject, text, html } = compose(email({ kind, locale, amount: 2 }), links);
      if (!subject || /undefined|null|NaN/.test(subject + text + html)) throw new Error(`${kind} ${locale}: ${text}`);
    }
  }
});

Deno.test("each email leads to the right page", () => {
  const student = compose(email({}), links);
  has(student.text, links.app);
  has(student.html, 'href="https://app.example/?a=1&amp;b=2"');
  has(compose(email({ kind: "report", urgent: true }), links).text, links.team);
});

Deno.test("only reminders can be turned off", () => {
  has(compose(email({}), links).text, "réglages");
  has(compose(email({ kind: "cancelled" }), links).text, "réglages", false);
});

Deno.test("an answer to a report does not mention a report", () => {
  for (const locale of ["fr", "en"]) {
    const { subject, text } = compose(email({ kind: "reply", locale }), links);
    if (/signal|report/i.test(subject + text)) throw new Error(text);
  }
});

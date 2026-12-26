/** What the database hands out for one email. It holds no name and no address of a place. */
export type Email = {
  id: string;
  kind: string;
  to: string;
  locale: string;
  time_zone: string;
  starts_at: string | null;
  deadline: string | null;
  amount: number | null;
  urgent: boolean | null;
};

export type Links = { app: string; team: string };

type Text = { subject: string; lines: string[]; button: string };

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

function student(e: Email): Text {
  const en = e.locale === "en";
  const when = (iso: string | null) => (iso ? moment(iso, e.locale, e.time_zone) : "");
  const starts = when(e.starts_at);
  const deadline = when(e.deadline);
  switch (e.kind) {
    case "invited":
      return en
        ? {
          subject: "Your table is ready",
          lines: [`A small group is waiting for you: ${starts}.`, `Say if you are coming before ${deadline}. After that, your seat goes to someone else.`],
          button: "Answer",
        }
        : {
          subject: "Ta table est prête",
          lines: [`Un petit groupe t’attend: ${starts}.`, `Dis si tu viens avant ${deadline}. Après, ta place va à quelqu’un d’autre.`],
          button: "Répondre",
        };
    case "answer_soon":
      return en
        ? { subject: "Are you coming?", lines: [`Your seat for ${starts} is only held until ${deadline}.`], button: "Answer" }
        : { subject: "Est-ce que tu viens?", lines: [`Ta place pour ${starts} est gardée jusqu’à ${deadline}.`], button: "Répondre" };
    case "reconfirm":
      return en
        ? {
          subject: "Still coming tomorrow?",
          lines: [`Your meetup is ${starts}.`, `Confirm before ${deadline}, or your seat is given away. If you can’t make it, say so: no hard feelings.`],
          button: "Confirm",
        }
        : {
          subject: "Tu viens toujours demain?",
          lines: [`Ta sortie est ${starts}.`, `Confirme avant ${deadline}, sinon ta place est libérée. Si tu ne peux plus venir, dis-le: ce n’est pas grave.`],
          button: "Confirmer",
        };
    case "feedback":
      return en
        ? {
          subject: "How was it?",
          lines: ["Two quick questions about your meetup. Your answers stay private: two people only learn they want to meet again if both said so."],
          button: "Answer",
        }
        : {
          subject: "C’était comment?",
          lines: ["Deux petites questions sur ta sortie. Tes réponses restent privées: deux personnes apprennent qu’elles veulent se revoir seulement si les deux l’ont dit."],
          button: "Répondre",
        };
    case "no_group":
      return en
        ? { subject: "No group this week", lines: ["We couldn’t form a group at the times you picked. You go first next time."], button: "Open the app" }
        : { subject: "Pas de groupe cette semaine", lines: ["On n’a pas pu former de groupe aux moments que tu as choisis. Tu passes en priorité la prochaine fois."], button: "Ouvrir l’app" };
    case "city_open":
      return en
        ? { subject: "Your city is open", lines: ["Groups are starting in your city.", "Next week’s times appear every Thursday. Pick the ones that suit you before Sunday evening."], button: "Open the app" }
        : { subject: "Ta ville est ouverte", lines: ["Les groupes commencent dans ta ville.", "Les moments de la semaine suivante apparaissent chaque jeudi. Choisis ceux qui te vont avant dimanche soir."], button: "Ouvrir l’app" };
    case "cancelled":
      return en
        ? { subject: "Your meetup is cancelled", lines: [`Too few people could come ${starts}, so this meetup won’t happen. Please don’t go.`, "You go first next time."], button: "Open the app" }
        : { subject: "Ta sortie est annulée", lines: [`Trop peu de personnes pouvaient venir ${starts}. La sortie n’a pas lieu: ne te déplace pas.`, "Tu passes en priorité la prochaine fois."], button: "Ouvrir l’app" };
    case "suspended":
      return en
        ? { subject: "Your account is suspended", lines: ["Someone from the team paused your groups. You no longer have a seat at any coming meetup, so please don’t go."], button: "Open the app" }
        : { subject: "Ton compte est suspendu", lines: ["Une personne de l’équipe a mis tes groupes en pause. Tu n’as plus de place aux sorties à venir: ne te déplace pas."], button: "Ouvrir l’app" };
    case "paused":
      return en
        ? { subject: "Your groups are paused", lines: [`You missed two meetups without telling the group, so your groups are paused until ${deadline}.`, "If that is wrong, you can say so in the app, under your past meetups."], button: "Open the app" }
        : { subject: "Tes groupes sont en pause", lines: [`Tu as manqué deux sorties sans prévenir. Tes groupes sont en pause jusqu’au ${deadline}.`, "Si c’est une erreur, tu peux le dire dans l’app, dans tes sorties passées."], button: "Ouvrir l’app" };
    case "unused":
      return en
        ? { subject: "Your account will be deleted", lines: [`You haven’t used the app for almost a year. Your account and your data will be deleted after ${deadline}.`, "To keep them, just open the app and sign in before then."], button: "Keep my account" }
        : { subject: "Ton compte va être supprimé", lines: [`Tu n’as pas utilisé l’app depuis presque un an. Ton compte et tes données seront supprimés après le ${deadline}.`, "Pour les garder, ouvre l’app et connecte-toi avant cette date."], button: "Garder mon compte" };
    case "reply":
      // Someone else may see this inbox, so it does not say that a report was made.
      return en
        ? { subject: "The team wrote back to you", lines: ["You have an answer from the team in the app."], button: "Read it" }
        : { subject: "L’équipe t’a répondu", lines: ["Tu as une réponse de l’équipe dans l’app."], button: "Lire" };
    default:
      throw new Error(`unknown kind ${e.kind}`);
  }
}

/** The team's page is in French, and so are its emails. They never say what a report is about. */
function team(e: Email): Text | null {
  const deadline = e.deadline ? moment(e.deadline, "fr", e.time_zone) : "";
  const groups = e.amount === 1 ? "1 groupe attend" : `${e.amount} groupes attendent`;
  switch (e.kind) {
    case "report":
      return {
        subject: e.urgent ? "URGENT: nouveau signalement" : "Nouveau signalement",
        lines: [e.urgent ? "Un signalement urgent vient d’arriver. Il lui faut une réponse en moins de 12 heures." : "Un signalement vient d’arriver."],
        button: "Lire le signalement",
      };
    case "report_late":
      return {
        subject: "URGENT: un signalement attend depuis 6 heures",
        lines: ["Personne n’a encore répondu à un signalement urgent. Il lui faut une réponse en moins de 12 heures."],
        button: "Lire le signalement",
      };
    case "approve":
      return { subject: "Groupes à approuver", lines: [`${groups} ton accord avant ${deadline}. Sans accord, aucune invitation ne part.`], button: "Voir les groupes" };
    case "approve_late":
      return { subject: "Groupes en retard", lines: [`${groups} encore ton accord. Les invitations devaient déjà être parties. Sans accord avant ${deadline}, ces groupes sont annulés.`], button: "Voir les groupes" };
    default:
      return null;
  }
}

const reminders = new Set(["invited", "answer_soon", "reconfirm", "feedback", "no_group", "city_open"]);

export function compose(e: Email, links: Links): { subject: string; text: string; html: string } {
  const forTeam = team(e);
  const { subject, lines, button } = forTeam ?? student(e);
  const link = forTeam ? links.team : links.app;
  const lang = forTeam ? "fr" : e.locale;
  const foot = !reminders.has(e.kind)
    ? ""
    : lang === "en"
    ? "To stop these reminders, open Settings in the app."
    : "Pour ne plus recevoir ces rappels, ouvre les réglages de l’app.";
  const text = [...lines, `${button}: ${link}`, foot].filter(Boolean).join("\n\n") + "\n";
  // Every word comes from this file, so nothing here needs escaping except the address.
  const href = link.replaceAll("&", "&amp;").replaceAll('"', "&quot;");
  const html = `<!DOCTYPE html><html lang="${lang}"><body style="margin:0;padding:32px 20px;background:#fbfaf6;color:#14262b;font:17px/1.5 system-ui,sans-serif">
<div style="max-width:480px;margin:auto"><h1 style="font-size:26px;line-height:1.2;margin:0 0 16px">${subject}</h1>
${lines.map((l) => `<p style="margin:0 0 16px">${l}</p>`).join("\n")}
<p style="margin:24px 0"><a href="${href}" style="display:inline-block;padding:14px 24px;border-radius:28px;background:#0b4f55;color:#ffffff;text-decoration:none;font-weight:600">${button}</a></p>
${foot && `<p style="margin:0;font-size:14px;color:#51646a">${foot}</p>`}</div></body></html>`;
  return { subject, text, html };
}

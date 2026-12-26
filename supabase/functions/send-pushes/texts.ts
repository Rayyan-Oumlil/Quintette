import { moment } from "../_shared/moment.ts";

/** What the database hands out for one notification. It holds no name and no place. */
export type Push = {
  id: string;
  kind: string;
  locale: string;
  time_zone: string;
  starts_at: string | null;
  deadline: string | null;
  tokens: string[] | null;
};

/** Which of the app's three tabs a tap opens. */
const tabs: Record<string, number> = { no_group: 0, city_open: 0, reply: 2 };

/** Shown on a locked screen, so it never says who, where, or what a message is about. */
export function compose(p: Push): { title: string; body: string; tab: number } {
  const en = p.locale === "en";
  const when = (iso: string | null) => (iso ? moment(iso, p.locale, p.time_zone) : "");
  const starts = when(p.starts_at);
  const deadline = when(p.deadline);
  const [title, body] = ((): [string, string] => {
    switch (p.kind) {
      case "invited":
        return en
          ? ["Your table is ready", `${starts}. Say if you are coming before ${deadline}.`]
          : ["Ta table est prête", `${starts}. Dis si tu viens avant ${deadline}.`];
      case "answer_soon":
        return en
          ? ["Are you coming?", `Your seat is only held until ${deadline}.`]
          : ["Est-ce que tu viens?", `Ta place est gardée jusqu’à ${deadline}.`];
      case "reconfirm":
        return en
          ? ["Still coming tomorrow?", `Confirm before ${deadline}, or your seat is given away.`]
          : ["Tu viens toujours demain?", `Confirme avant ${deadline}, sinon ta place est libérée.`];
      case "feedback":
        return en
          ? ["How was it?", "Two quick questions about your meetup."]
          : ["C’était comment?", "Deux petites questions sur ta sortie."];
      case "no_group":
        return en
          ? ["No group this week", "You go first next time."]
          : ["Pas de groupe cette semaine", "Tu passes en priorité la prochaine fois."];
      case "city_open":
        return en
          ? ["Your city is open", "Groups are starting. Pick the times that suit you."]
          : ["Ta ville est ouverte", "Les groupes commencent. Choisis les moments qui te vont."];
      case "cancelled":
        return en
          ? ["Your meetup is cancelled", `It won’t happen ${starts}. Please don’t go.`]
          : ["Ta sortie est annulée", `Elle n’a pas lieu ${starts}. Ne te déplace pas.`];
      case "reply":
        return en
          ? ["The team wrote back to you", "The answer is in the app."]
          : ["L’équipe t’a répondu", "La réponse est dans l’app."];
      case "message":
        return en
          ? ["New message", "Someone wrote in your group."]
          : ["Nouveau message", "Quelqu’un a écrit dans ton groupe."];
      default:
        throw new Error(`unknown kind ${p.kind}`);
    }
  })();
  const first = body.charAt(0).toUpperCase() + body.slice(1);
  return { title, body: first, tab: tabs[p.kind] ?? 1 };
}

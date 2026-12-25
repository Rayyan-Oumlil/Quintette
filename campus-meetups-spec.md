# Campus meetups: one-page spec

Working title. Status: idea, demand not validated.

## Promise

New on campus? Get a small group and a plan this week. You only have to show up.

**First users:** students new to UdeM (international, exchange, transfer, first-year).
**Not for v1:** dating, large events, other campuses, the general public.

## Phase 0: test without an app

1. Post a sign-up form in newcomer and student group chats. Target: 30 sign-ups.
2. Match people by hand into groups of 5.
3. Run 5 meetups in public places, coordinated on WhatsApp.
4. The next day, ask each person: did you go, who would you see again, do you want another?

### Form questions

1. First name, and confirmation that you are 18+
2. Languages you are comfortable speaking
3. Program and when you arrived
4. Free slots this week (pick from a list)
5. What you would enjoy: study + food, coffee, sports, board games, exploring the city
6. Group preference: any, or women only
7. WhatsApp contact, and consent to share it with your group

### Go / no-go

Thresholds are judgment calls, not benchmarks.

| Signal | Build | Stop or rethink |
|---|---|---|
| Sign-ups | 30+ | under 15 |
| Confirmed people who show up | 70%+ | under 50% |
| Attendees who come to a second meetup | 40%+ | under 40% |

The second meetup matters most. Sign-ups measure curiosity; coming back measures value.

## Phase 1: v1 app

### Core loop

Pick free slots -> get matched -> confirm -> meet -> private feedback -> better next group

### Screens

1. Sign up with a university email
2. Profile: languages, interests, group preference
3. This week: choose slots and activity
4. My group: members, place, time, confirm or cancel
5. Group chat, opened once the group is confirmed
6. Feedback: who came, who you would see again, report a problem

### Matching rules

- **Must match:** slot, at least one language shared by the whole group, group preference, no blocked pairs
- **Score:** shared interests, people who both said "see again", mix of programs
- **Group size:** invite 6 so that 4 or 5 show up
- **Method:** a weekly batch job with a simple greedy algorithm. No AI needed at this size.

### Data model

| Table | Key fields |
|---|---|
| profiles | id, campus_id, languages, interests, group_preference |
| availabilities | profile_id, week, slot, activity |
| meetups | id, campus_id, starts_at, place, activity, status |
| meetup_members | meetup_id, profile_id, status (invited, confirmed, cancelled, attended, no_show) |
| feedback | meetup_id, from_profile, to_profile, see_again |
| blocks | from_profile, to_profile |
| reports | from_profile, about_profile, meetup_id, reason, status |
| messages | meetup_id, profile_id, body, created_at |

### Stack

Flutter + Supabase (auth, Postgres, realtime chat), with a scheduled job for matching.

- **Why:** already used on RoutIA, so the effort goes into the product.
- **Tradeoff:** access control lives in Postgres row-level security. One wrong policy could expose private feedback or chats, so policies need their own tests.

## Safety: required before launch

- 18+, verified university email, public places only
- Block and report in the app, with a human reviewing reports
- "See again" stays private; users only learn about mutual matches
- Two no-shows without cancelling pauses matching
- Collect little personal data. Check Quebec's Law 25 obligations before launch.

## Main risks

| Risk | Response |
|---|---|
| Too few people per slot | Offer only 2 or 3 slots per week |
| No-shows | Confirm the day before; invite 6 |
| Seen as a dating app | Groups only, no photo browsing, no private messages in v1 |
| Users leave once they have friends | Let good groups become recurring |
| Safety incident | The rules above, and no expansion until reports are handled reliably |

## Later

Recurring groups, student association partnerships, cafe partnerships, second campus, payments.

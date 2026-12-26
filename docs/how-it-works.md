# How it works

- [How a week works](#how-a-week-works)
- [The team's page](#the-teams-page)
- [What is deleted, and when](#what-is-deleted-and-when)
- [Change the look or the words](#change-the-look-or-the-words)

## How a week works

A job runs every five minutes (`private.tick`) and does what is due. The times
come from `slot_templates`.

1. Thursday: next week's times open.
2. Sunday evening: choices close and `private.run_matching` proposes groups of 5 or 6.
3. A person on the team approves each proposed group and its place on the team's
   page. No invitation goes out without that.
4. Monday noon: invitations go out. A free seat goes to someone on standby.
5. The day before: each person says they are still coming.
6. After the meetup: private feedback. Two people only learn that they want to
   meet again if both said so.

Only Montréal is open. To open another city, first check real places there on the
team's page, then run this in the Supabase SQL editor (Thursday is 4, Saturday 6). Everyone
on its waitlist gets an email.

```sql
insert into slot_templates (city_id, isodow, starts, ends) values
  ('quebec', 4, '17:30', '19:30'), ('quebec', 6, '14:00', '16:00');
update cities set status = 'open' where id = 'quebec';
```

The app reads only chat messages directly. Everything else goes through
functions in `supabase/migrations/20261225080300_app_api.sql`, which check who is
asking.

## The team's page

Approve groups, answer reports, read messages the word filter hid, and keep the
list of places. It is a separate website, built from `app/lib/admin/`:

```
cd app
flutter run -d chrome -t lib/admin/main.dart
```

Like the app, it is a demo with invented people until it gets a server address.
If you sign out of the demo, both codes are `123456`.

To give someone access, they first create an account in the app. Then run this in
the Supabase SQL editor:

```
insert into public.admins select id from auth.users where email = '<their email>';
```

At the first visit they link a code app on their phone, such as Passwords on
iPhone. The database refuses every admin function without that second step. If
the phone is lost, delete that person's row in `auth.mfa_factors`.

Nobody sees a report about themselves, so have two people on the team. Every
action on a report is recorded in `moderation_log`. Suspending someone takes them
out of their coming groups at once.

## What is deleted, and when

| What | When |
| --- | --- |
| Chat | 30 days after the meetup |
| Chosen times | 60 days after the meetup |
| Answers after a meetup | 12 months |
| Reports | 24 months after closing |
| Scrambled address of a suspended person who deleted their account | 24 months, or when they join again |
| Unused accounts | 12 months, after a warning by email at least 30 days before |
| Unfinished sign-ups | 7 days |
| Requests for help to sign up | 90 days, or when the team closes them |
| Which emails were sent | 60 days |
| Supabase's sign-in log | 30 days |

## Change the look or the words

- Colours, type and shapes: `app/lib/theme.dart`. Shared parts: `app/lib/widgets.dart`.
  The table and everything on it: `app/lib/drawings.dart`.
- Words: `app/lib/l10n/app_fr.arb` and `app_en.arb`, then `flutter gen-l10n`.
- The name is Quintette, until its trademark check is done. It is in `app/lib/config.dart`, `app/web/index.html`,
  `app/web/manifest.json`, `app/ios/Runner/Info.plist`,
  `app/android/app/src/main/AndroidManifest.xml` and `.github/workflows/emails.yml`.

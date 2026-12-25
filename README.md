# Campus meetups

An app that seats university students around one table: a small group, a time, a
public place. Start with [campus-meetups-spec.md](campus-meetups-spec.md).

| Folder | What it holds |
| --- | --- |
| `app/` | The Flutter app for iPhone, Android and the web |
| `supabase/` | The database: tables, access rules, weekly matching, and their tests |
| `.github/workflows/` | The checks that run on each pull request |

## Try it, without a server

Install [Flutter](https://docs.flutter.dev/get-started/install/windows) (3.50 or
later), then:

```
cd app
flutter run -d chrome
```

Without a server address, the app is a demo with invented people. The code is
always `123456`, use any address at a listed university (`you@uqam.ca`), and
**Avancer le temps** moves the week forward. Nothing leaves the browser.

## Run it with a local server

You need Docker and the [Supabase CLI](https://supabase.com/docs/guides/local-development).

```
supabase start
cd app
flutter run -d chrome --dart-define=SUPABASE_URL=http://127.0.0.1:54321 --dart-define=SUPABASE_PUBLISHABLE_KEY=<key shown by supabase start>
```

Before `supabase start`, copy `supabase/functions/.env.example` to
`supabase/functions/.env`. Sign-up codes and reminders arrive in the local mailbox
at http://127.0.0.1:54324. Only the
publishable key goes in the app. Never put the secret key in the app or in this
repository.

An iPhone build needs a Mac or a cloud build service. From Windows, the web
version opens in the iPhone's browser.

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

## Test it

```
supabase test db --local
cd app
flutter analyze
flutter test
```

The wording of the emails has its own test: `deno test supabase/functions`.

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

The app reads only chat messages directly. Everything else goes through
functions in `supabase/migrations/20261225080300_app_api.sql`, which check who is
asking.

## Emails

The database works out every minute which emails are due (`private.due_emails`) and
wakes `supabase/functions/send-emails`, which writes and sends them. Each goes out
once, and a failed one is tried again. If sending stops working, the team's page
says how many are waiting.

| To | When |
| --- | --- |
| A person | Invitation, 4 hours before it runs out, the day before, after the meetup, no group this week |
| A person, always | Meetup cancelled, account suspended or paused, answer from the team, account about to be deleted |
| The team | New report, urgent report without an answer after 6 hours, groups to approve, groups late |

People can turn off the first row in the app's settings. Emails never contain a
name, a place, or what a report says.

To set it up on the real project, use an email service that accepts port 465:

```
supabase secrets set SEND_EMAILS_KEY=<a long random text> SMTP_HOST=... SMTP_PORT=465 SMTP_USER=... SMTP_PASS=... EMAIL_FROM="Quintette <...>" APP_URL=https://... TEAM_URL=https://...
supabase functions deploy send-emails
```

Then, in the SQL editor:

```
select vault.create_secret('https://<project>.supabase.co/functions/v1/send-emails', 'send_emails_url');
select vault.create_secret('<the same random text>', 'send_emails_key');
```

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

## Change the look or the words

- Colours, type and shapes: `app/lib/theme.dart`. Shared parts: `app/lib/widgets.dart`.
  The table and everything on it: `app/lib/drawings.dart`.
- Words: `app/lib/l10n/app_fr.arb` and `app_en.arb`, then `flutter gen-l10n`.
- The name is Quintette, until its trademark check is done. It is in `app/lib/config.dart`, `app/web/index.html`,
  `app/web/manifest.json`, `app/ios/Runner/Info.plist` and
  `app/android/app/src/main/AndroidManifest.xml`.

## Before real people use it

- [ ] Create the Supabase project in Canada (Central), and connect an email service for the codes.
- [ ] Apply every file of `supabase/migrations` to that project, the newest included, before
  putting the matching version of the app online.
- [ ] Check every university address in `20261225080100_reference_data.sql` by hand. They were written from memory.
- [ ] Have a lawyer review the consent texts, then write the privacy policy and the group rules.
- [ ] Replace the invented places in `supabase/seed.sql` with real public ones, in the database only.
- [ ] Name two people who read reports, and publish a safety address.
- [ ] Put the team's page on its own web address, and link the code app of everyone in `admins`.
- [ ] Set up the emails (see above) and check that a test report reaches the team.
- [ ] Publish the privacy policy, and build the app with `--dart-define=PRIVACY_URL=https://.../{lang}`.
- [ ] Phone notifications. They need an Apple developer account. Until then, reminders go by email only.

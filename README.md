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

Sign-up codes arrive in the local mailbox at http://127.0.0.1:54324. Only the
publishable key goes in the app. Never put the secret key in the app or in this
repository.

An iPhone build needs a Mac or a cloud build service. From Windows, the web
version opens in the iPhone's browser.

## Test it

```
supabase test db --local
cd app
flutter analyze
flutter test
```

## How a week works

A job runs every five minutes (`private.tick`) and does what is due. The times
come from `slot_templates`.

1. Thursday: next week's times open.
2. Sunday evening: choices close and `private.run_matching` proposes groups of 5 or 6.
3. A person on the team checks each proposed group and its place, with
   `admin_approve_group`. No invitation goes out without that. There is no admin
   page yet, so this is done in the Supabase SQL editor with
   `select private.approve_group('<group>', '<place>');`.
4. Monday noon: invitations go out. A free seat goes to someone on standby.
5. The day before: each person says they are still coming.
6. After the meetup: private feedback. Two people only learn that they want to
   meet again if both said so.

The app reads only chat messages directly. Everything else goes through
functions in `supabase/migrations/20261225080300_app_api.sql`, which check who is
asking.

## Change the look or the words

- Colours, type and shapes: `app/lib/theme.dart`. Shared parts: `app/lib/widgets.dart`.
  The table and everything on it: `app/lib/drawings.dart`.
- Words: `app/lib/l10n/app_fr.arb` and `app_en.arb`, then `flutter gen-l10n`.
- The name is Quintette, until its trademark check is done. It is in `app/lib/config.dart`, `app/web/index.html`,
  `app/web/manifest.json`, `app/ios/Runner/Info.plist` and
  `app/android/app/src/main/AndroidManifest.xml`.

## Before real people use it

- [ ] Create the Supabase project in Canada (Central), and connect an email service for the codes.
- [ ] Check every university address in `20261225080100_reference_data.sql` by hand. They were written from memory.
- [ ] Have a lawyer review the consent texts, then write the privacy policy and the group rules.
- [ ] Replace the invented places in `supabase/seed.sql` with real public ones, in the database only.
- [ ] Name two people who read reports, and publish a safety address.
- [ ] Build the admin page, and reminders by email or notification. Today the app only shows news when it is open.
- [ ] Delete closed reports after 24 months. This is not automatic yet.

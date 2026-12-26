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
always `123456`, use any address at a listed university (`you@courrier.uqam.ca`), and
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

An iPhone build needs a Mac, which GitHub lends us (see Put it on phones). From
Windows, the web version opens in the iPhone's browser.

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

## Put it online

Two separate websites on [Cloudflare Pages](https://pages.cloudflare.com), free:

| Site | Address (if the name is free) | What it is |
| --- | --- | --- |
| `app` | https://quintette.pages.dev | What students use |
| `team` | https://quintette-equipe.pages.dev | The team's page |

Nothing goes online on its own, not even after a merge. Someone starts it in GitHub:
**Actions > Publish > Run workflow**, once per site.

Before the first time:

1. Create a free Cloudflare account. In its dashboard, create an API token whose only
   permission is **Account > Cloudflare Pages > Edit**.
2. In GitHub, under **Settings > Secrets and variables > Actions**, add the secrets
   `CLOUDFLARE_API_TOKEN` and `CLOUDFLARE_ACCOUNT_ID`.
3. In Supabase, turn off **Allow new users to sign up** (Authentication settings) until
   students may join. The app then says that sign-ups are not open yet.

After it, use the addresses Cloudflare shows. If a name was taken, it adds letters to it.

1. Supabase, **Authentication > URL Configuration**: set the Site URL to the app's address,
   and add the team page's address to the Redirect URLs. Without this, the links in sign-in
   emails still go to `localhost`.
2. Check `APP_URL` and `TEAM_URL` in `.github/workflows/emails.yml`, then connect the emails (see Emails).

The server's address and public key are in `app/env/live.json`. Both are readable in any
published app, so they are not secrets. The build stops if the key is not a publishable one.
To build a site on your own computer: `dart run tool/build_site.dart app live`, in `app/`.
That script also writes the security headers. They only let a site talk to itself
and to our server, so a new outside service must be added there. Search engines are asked
to stay away from both sites: remove `X-Robots-Tag` for the app when it opens.

On an iPhone, the web app can be added to the Home Screen. A sign-in link from an email
opens in Safari, not in that Home Screen app, so signing in there needs the six-digit code.

### The privacy policy

Its text is in `app/privacy/fr.html` and `en.html`. It is not online yet. To see it, with
what is missing marked: `dart run tool/privacy_page.dart`, in `app/`.

To publish it:

1. In `app/privacy/details.json`, check who runs Quintette and the address that answers privacy
   and safety questions, and set the date the policy takes effect (`2027-01-31`).
2. Add `"PRIVACY_URL": "https://quintette.pages.dev/privacy/{lang}"` to `app/env/live.json`.
3. Publish the `app` site, and make new phone builds. The build stops if a detail is missing.

Apple and Google ask for a policy address: give them `/privacy/en`. For Google's account
deletion address, give `/privacy/en#delete`. When someone asks by email to be deleted, check
that they wrote from their account's address, then run in the SQL editor:

```
select private.delete_account(id) from auth.users where email = '<their email>';
```

When the app collects, shares or keeps something new, change both texts.

## Put it on phones

The same code is also an iPhone app and an Android app. GitHub builds both, so no Mac
is needed. Nothing is sent on its own: someone starts it in **Actions > Phone apps > Run
workflow**, and chooses the real server (`live`) or invented people (`demo`).

**iPhone**, through Apple's TestFlight app. Before the first time:

1. Join the [Apple Developer Program](https://developer.apple.com/programs/enroll/)
   (US$99 a year).
2. In [Identifiers](https://developer.apple.com/account/resources/identifiers/list),
   register the app ID `ca.campusmeetups.campusMeetups` and tick **Push Notifications**. In
   [App Store Connect](https://appstoreconnect.apple.com/apps), create a new iOS app with it.
3. In App Store Connect, **Users and Access > Integrations**, create a team key with the
   Admin role. Its file downloads only once.
4. In GitHub, add the secrets `APPSTORE_KEY` (all the text of that file),
   `APPSTORE_KEY_ID`, `APPSTORE_ISSUER_ID` and `APPLE_TEAM_ID`. Never put the file in this
   repository.

**Android**: **Android file only** makes an `.apk` that opens on any Android phone. It is
signed with a throwaway key, so each new file replaces the old app instead of updating it.
Google Play needs a developer account (US$25 once) and a permanent signing key, not set up yet.

The app IDs can't change after the first upload to a store. The version people see is in
`app/pubspec.yaml`.

Apple's and Google's reviewers have no university address. In the phone app, typing
`review@quintette.example` instead of one opens the demo, with invented people and the code
`123456`. It never reaches the server, so it gets no one past the university check. Closing
the app brings back the real one. Give reviewers that address and code. Apple asks to agree
to a demo beforehand, so write to them first.

The link in a sign-in email opens the phone app if `ca.campusmeetups://login` is in
Supabase's Redirect URLs (**Authentication > URL Configuration**). Otherwise it opens the
website. Open it on the phone that asked for it.

## Test it

```
supabase test db --local
cd app
flutter analyze
flutter test
```

The emails have their own tests: `deno test --allow-read supabase`.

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

Sign-in codes are sent by Supabase itself, with the text in
`supabase/templates/code.html`. Until our own email service is connected, Supabase
sends its own email instead: English, a link and no code, a few per hour.

To connect the real project, you need an account at an email service that accepts
port 465 (Cyberimpact is the one chosen) and a domain that service has verified. Then:

1. In Supabase, create an [access token](https://supabase.com/dashboard/account/tokens).
2. In GitHub, under **Settings > Secrets and variables > Actions**, add
   `SUPABASE_ACCESS_TOKEN`, and the email service's `SMTP_USER` and `SMTP_PASS`.
3. **Actions > Emails > Run workflow**, choose **connect** and give the address the
   emails come from. It sets the codes (6 digits, 10 minutes), both kinds of email and
   the function's secrets. If the email service refuses the password, sign-in emails
   stay as they were. Run **check** at any time to see what is set.
4. Delete the token in Supabase and in GitHub: it can change every project of the account.

It does not open sign-ups. The settings come from `supabase/config.jsonc`, and the
service and site addresses from `.github/workflows/emails.yml`.

## Notifications

On iPhone, the app can also send what the emails announce, cancelled meetups, answers from
the team and new messages in a group (one an hour at most). People turn them on in the app,
separately from the emails. They go straight to Apple, with no other company in between,
and never say who, where, or what a message is about. Android phones and the website have
the emails only.

The database works out every minute which are due (`private.due_pushes`) and wakes
`supabase/functions/send-pushes`. It keeps the address Apple gives each phone until the
person signs out or turns them off.

To connect the real project, after the iPhone steps above:

1. In [Keys](https://developer.apple.com/account/resources/authkeys/list), create a key with
   **Apple Push Notifications service (APNs)**. Its file downloads only once.
2. In GitHub, add the secrets `APNS_KEY` (all the text of that file) and `APNS_KEY_ID`, and
   `SUPABASE_ACCESS_TOKEN` as for the emails.
3. **Actions > Notifications > Run workflow**, choose **connect**. It asks Apple if the key
   works before anything is sent.
4. Delete the token in Supabase and in GitHub.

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

## Before real people use it

- [ ] Create the Supabase project in Canada (Central), and connect an email service for the codes.
- [ ] Apply every file of `supabase/migrations` to that project, the newest included, before
  putting the matching version of the app online.
- [ ] Confirm the university addresses marked "Not confirmed" in `supabase/university-domains.md`. The others were checked on each university's site.
- [ ] Have a lawyer review the consent texts and the privacy policy, then write the group rules.
- [ ] Replace the invented places in `supabase/seed.sql` with real public ones, in the database only.
- [ ] Name two people who read reports, and publish a safety address.
- [ ] Put both sites online (see above), then link the code app of everyone in `admins`.
- [ ] Set up the emails (see above) and check that a test report reaches the team.
- [ ] Decide on the Supabase plan. The free one has no automatic backups, and pauses a project after a week with little use.
- [ ] Publish the privacy policy (see above).
- [ ] Connect the iPhone notifications (see above). They need an Apple developer account. Until then,
  reminders go by email only.

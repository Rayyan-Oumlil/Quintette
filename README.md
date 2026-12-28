# Quintette

An app that seats university students in Canada around one table: a small group, a time
and a public place, this week. In French and English, for people 18 and older. Groups
only, and no dating. It starts in Montréal.

**Status (December 2026):** built and paused, to be picked up again later in 2027. No
students have joined, and sign-ups are closed.

## See it

The demo, with invented people, shown here in French: sign-up, the week, the group and
the chat.

<p align="center">
  <img src="docs/media/demo.gif" width="320" alt="Walkthrough of the app: signing up, choosing a time, meeting the group and writing in its chat">
  <br>
  <a href="docs/media/demo.mp4">Watch it as a video (MP4)</a>
</p>

<p align="center">
  <img src="docs/media/welcome.png" width="200" alt="Welcome screen">
  <img src="docs/media/week.png" width="200" alt="Choosing a time and an activity for the week">
  <img src="docs/media/invitation.png" width="200" alt="Invitation to a table with the group">
  <img src="docs/media/chat.png" width="200" alt="The group chat">
</p>

| Where | What |
| --- | --- |
| `app/` | The Flutter app for iPhone, Android and the web, and the team's page |
| `supabase/` | The database (tables, access rules, weekly matching), emails, notifications, and tests |
| `.github/workflows/` | The checks, and the runs that publish the sites and build the phone apps |
| [campus-meetups-spec.md](campus-meetups-spec.md) | What the product is, its rules and its limits |
| [docs/how-it-works.md](docs/how-it-works.md) | The weekly cycle, the team's page, what is deleted and when |
| [docs/setup.md](docs/setup.md) | Putting it online and on phones, emails, notifications |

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
at http://127.0.0.1:54324. Only the publishable key goes in the app. Never put the
secret key in the app or in this repository.

An iPhone build needs a Mac, which GitHub lends us (see
[Put it on phones](docs/setup.md#put-it-on-phones)). From
Windows, the web version opens in the iPhone's browser.

## Test it

```
supabase test db --local
cd app
flutter analyze
flutter test
```

The emails and notifications have their own tests:
`deno test --allow-read --allow-net=localhost,0.0.0.0 supabase`. GitHub runs all of these on
each change to `main`.

## Pick it up again

1. Open the project in the [Supabase dashboard](https://supabase.com/dashboard). A free
   project is paused after about a week with little use, and can be
   [resumed for one year](https://supabase.com/docs/guides/platform/free-project-pausing).
   After that, make a new one from `supabase/migrations`.
2. In GitHub, add the Cloudflare secrets again before publishing
   ([Put it online](docs/setup.md#put-it-online)). The Cloudflare key made in 2026 stops
   working on December 25, 2027.
3. Run the tests above, then update Flutter and the packages if needed.
4. Set new dates in the spec, and go through the list below.

## Before real people use it

Done:

- [x] Supabase project in Canada (Central), with every migration up to `20261226140000`
- [x] Sign-ups limited to university addresses, and closed for now
- [x] Both sites online on Cloudflare Pages

Left:

- [ ] Buy a domain, then connect the email service ([Emails](docs/setup.md#emails)) and check that a test report reaches the team.
- [ ] Confirm the university addresses marked "Not confirmed" in [supabase/university-domains.md](supabase/university-domains.md).
- [ ] Have a lawyer review the consent texts and the privacy policy, then write the group rules.
- [ ] Publish the [privacy policy](docs/setup.md#the-privacy-policy). Only its date is missing.
- [ ] Visit real public places and add them on the team's page. The ones in `supabase/seed.sql` are invented, for local use only.
- [ ] Name two people who read reports, link their code apps, and publish a safety address.
- [ ] Choose the Supabase plan. The free one has no automatic backups.
- [ ] Check the name's trademark.
- [ ] Delete the test accounts from the server.
- [ ] For the phone apps: join the Apple Developer Program, add `ca.campusmeetups://login` to Supabase's Redirect URLs, and connect the [notifications](docs/setup.md#notifications).

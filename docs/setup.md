# Setup

How to put Quintette online, on phones, and connect its emails and notifications.
Nothing here happens on its own, not even after a merge: someone starts each step in
**GitHub > Actions**.

- [Put it online](#put-it-online)
- [Put it on phones](#put-it-on-phones)
- [Emails](#emails)
- [Notifications](#notifications)

## Put it online

Since December 29, 2026, both sites are on Vercel (https://quintette.rayyanoumlil.com and
https://quintette-team.rayyanoumlil.com) and the server is our own. The steps below are for
putting them on Cloudflare Pages and Supabase's cloud instead. Moving changes who holds
people's data, so update the privacy policy first.

Two separate websites on [Cloudflare Pages](https://pages.cloudflare.com), free:

| Site | Address (if the name is free) | What it is |
| --- | --- | --- |
| `app` | https://quintette.pages.dev | What students use |
| `team` | https://quintette-equipe.pages.dev | The team's page |

To publish: **Actions > Publish > Run workflow**, once per site.

Before the first time:

1. Create a free Cloudflare account. In its dashboard, create an API token whose only
   permission is **Account > Cloudflare Pages > Edit**.
2. In GitHub, under **Settings > Secrets and variables > Actions**, add the secrets
   `CLOUDFLARE_API_TOKEN` and `CLOUDFLARE_ACCOUNT_ID`.
3. In Supabase, turn off **Allow new users to sign up** (Authentication settings) until
   students may join. The app then says that sign-ups are not open yet. When you turn it back
   on, delete `rest` from `app/web/loading.js`: it keeps room for that longer sentence.

After it, use the addresses Cloudflare shows. If a name was taken, it adds letters to it.

1. Supabase, **Authentication > URL Configuration**: set the Site URL to the app's address,
   and add the team page's address to the Redirect URLs. Without this, the links in sign-in
   emails still go to `localhost`.
2. Check `APP_URL` and `TEAM_URL` in `.github/workflows/emails.yml`, then connect the emails (see Emails).

When a change adds files to `supabase/migrations`, apply them to the server before publishing
the matching version of the sites.

The server's address and public key are in `app/env/live.json`. Both are readable in any
published app, so they are not secrets. The build stops if the key is not a publishable one.
To build a site on your own computer: `dart run tool/build_site.dart app live`, in `app/`.
That script also writes the security headers. They only let a site talk to itself
and to our server, so a new outside service must be added there. Search engines are asked
to stay away from both sites: remove `X-Robots-Tag` for the app when it opens.

On an iPhone, the web app can be added to the Home Screen. A sign-in link from an email
opens in Safari, not in that Home Screen app, so signing in there needs the six-digit code.

### The privacy policy

Its text is in `app/privacy/fr.html` and `en.html`. It is online with the app, at
`/privacy/fr/` and `/privacy/en/`. To see a change first: `dart run tool/privacy_page.dart`, in `app/`.

Who runs Quintette, the address that answers privacy and safety questions, and the date of the
last change are in `app/privacy/details.json`. Change the date with the text. The page's address
is `PRIVACY_URL` in `app/env/live.json`.

Apple and Google ask for a policy address: give them `/privacy/en/`. For Google's account
deletion address, give `/privacy/en/#delete`. When someone asks by email to be deleted, check
that they wrote from their account's address, then run in the SQL editor:

```
select private.delete_account(id) from auth.users where email = '<their email>';
```

When the app collects, shares or keeps something new, change both texts.

## Put it on phones

The same code is also an iPhone app and an Android app. GitHub builds both, so no Mac
is needed. Start it in **Actions > Phone apps > Run workflow**, and choose the real server (`live`) or invented people (`demo`).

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

Apple's and Google's reviewers have no university address. Typing
`review@quintette.example` instead of one opens the demo, with invented people and the code
`123456`. It never reaches the server, so it gets no one past the university check. Closing
the app brings back the real one. Give reviewers that address and code. Apple asks to agree
to a demo beforehand, so write to them first.

The link in a sign-in email opens the phone app if `ca.campusmeetups://login` is in
Supabase's Redirect URLs (**Authentication > URL Configuration**). Otherwise it opens the
website. Open it on the phone that asked for it.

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

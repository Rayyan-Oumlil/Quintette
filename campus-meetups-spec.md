# Quintette: spec

First called Campus meetups. Direction approved by Rayyan on December 25, 2026. The first version is built, and the project is paused until later in 2027. Demand is not validated.

## Promise

New in town? Get a small group and a plan this week. You only have to show up.

**First users:** students new to a Canadian university (international, exchange, transfer, first-year), aged 18 or older.
**Where:** verified students at any Canadian university can sign up. All launch effort goes into Montréal.
**Languages:** French and English from the first screen.
**Not for v1:** dating, one-to-one messages, profile photos or browsing, large events, payments, AI matching, colleges and CEGEPs, the general public.

## Decisions

- There is no Phase 0 test without an app. A closed beta in Montréal, inside the real app, does that job.
- Groups are formed by city, not by university. Students from different universities can share a group.
- Another city stays on a waitlist until it is ready (see "Opening a city"). The app says so honestly.
- The return rate matters most, so "Meet again" with the same group is in v1.

## Core loop

Pick free slots -> get matched -> confirm -> reconfirm the day before -> meet -> private feedback -> meet again

| When | What happens |
|---|---|
| Thursday to Sunday | Students pick slots and an activity for the coming week |
| Sunday, 8 p.m. | The matching job proposes groups, and a human reviews them |
| Monday, noon | Invitations go out, with 24 hours to confirm |
| Tuesday, noon | Empty seats go to standby. Chat opens at 4 confirmed people |
| The day before | Everyone reconfirms by 8 p.m., or the seat goes to standby |
| The next day | Private feedback and "Meet again?" |

Montréal starts with two slots: Thursday, 5:30 to 7:30 p.m., and Saturday, 2 to 4 p.m.

## Screens

1. Welcome
2. Sign up: university email, 18+ confirmation, consent
3. Enter code
4. Profile: first name, languages, interests, group preference
5. City status: honest waitlist progress where groups have not started
6. This week: choose slots and activity
7. My group: members, place, time, confirm or cancel
8. Group chat, opened once 4 people confirm
9. Feedback: who came, who you would see again, meet again
10. Report and block
11. My past groups
12. Settings: language, notifications, pause, download my data, delete my account
13. Admin (web, Rayyan only): groups to approve, reports, places, totals

Every screen needs an empty, a loading and an error state where they apply.

## Matching rules

- **Must match:** city, slot, at least one language shared by the whole group, group preference, no blocked pairs, nobody paused
- **Score per pair:** 5 points if both said "see again", 1 point per shared interest (up to 2), 1 point for different universities or programs
- **Group size:** propose 5 or 6, fill to 6 confirmed from standby, run with 4 or more confirmed
- **Order:** returning groups first (at least 3 members said yes to "Meet again"), then the people who are hardest to place
- **Unmatched:** they get an honest message and priority the next week
- **Method:** a weekly job with a simple greedy algorithm. A human approves every group until 200 have run

## Data model

| Table | Key fields |
|---|---|
| cities | id, name, time_zone, status, opens_at_count |
| universities | id, city_id, name, email_domains |
| profiles | id, first_name, university_id, languages, interests, term_confirmed_at, paused_until |
| private_preferences | profile_id, women_only, consent_at |
| consents | profile_id, type, text_version, given_at, withdrawn_at |
| slots | id, city_id, starts_at, activity, closes_at |
| availabilities | profile_id, slot_id, status |
| places | id, city_id, name, address, checked_at, checked_by, active |
| meetups | id, slot_id, place_id, language, women_only, status, previous_meetup_id |
| meetup_members | meetup_id, profile_id, status (invited, standby, confirmed, cancelled, attended, no_show), confirmed_at, reconfirmed_at |
| messages | id, meetup_id, profile_id, body, created_at, hidden_at |
| attendance_votes | meetup_id, from_profile, about_profile, came |
| feedback | meetup_id, from_profile, to_profile, see_again |
| meet_again | meetup_id, profile_id, answer |
| blocks | from_profile, to_profile, created_at |
| reports | id, from_profile, about_profile, meetup_id, reason, status, first_reply_at |
| moderation_log | report_id, admin_id, action, created_at |
| devices | profile_id, push_token, platform |

## Stack

Flutter for iPhone and Android, and Supabase in the Canada (Central) region: sign-in, Postgres, realtime chat and a scheduled matching job. Notifications go straight to Apple (iPhone only), and a separate service sends email.

- **Why:** already used on RoutIA, so the effort goes into the product.
- **Tradeoff:** access control lives in Postgres row-level security. One wrong policy could expose private feedback or chats, so every table denies access by default and the policies have their own tests.
- **iPhone builds:** Rayyan has a Windows PC and an iPhone, so builds run in the cloud and install through TestFlight.

## Safety: required before the beta

- 18+ confirmation, verified university email, approved public places only, groups only
- Each place is visited by a person before it is used
- Block and report in the app. A human reads every report, with a first reply to serious ones within 12 hours
- A backup person for reports. **Open: not chosen yet**
- Chat terms and a word filter, as both app stores require
- "See again" stays private. Mutual matches are placed together again, and no private chat opens
- Attendance counts only when at least two members agree, and a person can contest it
- Two no-shows without cancelling pause matching for four weeks

## Privacy

- **Collect only:** university email, first name, university, languages, interests, slots, optional women-only preference, and what people write in chat, feedback and reports
- **Never collect:** phone number, photo, date of birth, nationality, immigration status, student number, location tracking, contact list, ID documents
- The women-only preference has its own consent and is never shown in the app
- Chat is deleted 30 days after the meetup, and slots after 60 days. Users can export their data and delete their account in the app
- Participants' names, contacts and answers never go in this repo
- **A lawyer must review before public launch:** Law 25, PIPEDA, consent text, how long reports are kept, the women-only option, liability and insurance, and French language duties

## Milestones (2027)

Set before the pause. The first version is already built, so choose new dates for the rest.

| Milestone | Dates |
|---|---|
| Decide: name, budget, backup person | Jan 4 to 17 |
| Design | Jan 18 to Feb 21 |
| Foundation: sign up, verify, delete account | Feb 22 to Mar 28 |
| Core loop: slots, matching, confirmation | Mar 29 to May 9 |
| Chat, feedback, safety | May 10 to 30 |
| Montréal closed beta, 40 to 60 students | Jun 1 to Jul 25 |
| Fix and submit to the stores | Jul 26 to Aug 15 |
| Montréal launch | Aug 16 to Sep 30 |
| City decision | Nov 1 to 7 |

## Numbers

These thresholds are judgment calls, not benchmarks.

| Signal | Healthy | In between | Stop and rethink |
|---|---|---|---|
| Matched ÷ picked a slot | 80%+ | 60 to 79% | under 60% |
| Attended ÷ confirmed the day before | 70%+ | 50 to 69% | under 50% |
| Second meetup within 28 days ÷ attended a first | 40%+ | none | under 40% |
| Serious reports answered within 12 hours | 100% | none | any missed |

In between: change one thing and measure two more weeks. Any missed serious report pauses all matching.

### Opening a city

A city opens only when all of these are true:

- Montréal is healthy on every signal, judged on at least 100 first-time attendees
- 60 verified students are waiting there
- It has a local student contact and three approved places

## Main risks

| Risk | Response |
|---|---|
| Too few people per slot and language | One pool per city, two slots, human review |
| People come once | "Meet again" in v1, returning groups matched first |
| No-shows | Reconfirm the day before, fill seats from standby |
| Seen as a dating app | Groups only, no photos, no private messages |
| Safety incident | The rules above, and no new city until reports are handled reliably |
| One developer runs out of time | Cut the "should have" list, never the beta or safety |

## Later

Groups that recur on their own, association and café partnerships, student hosts, colleges and CEGEPs, payments.

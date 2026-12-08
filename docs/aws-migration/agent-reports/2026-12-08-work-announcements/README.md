# Work: company announcements (8 Dec 2026)

**Owner ask (8 Dec):** HR writes an announcement on the website and it is pushed to the Work app.
**Owner decision (card, 19:25 UTC):** "Build without the read count". No "must confirm" button.
HR does **not** see who read it or how many read it. Each person sees an unread dot on their own list.

Design shown to the owner: `/mnt/project-files/designs/2026-12-08-work-announcements/` (three images).

## What was built

| Where | What |
| ----- | ---- |
| HR admin website, Company > Announcements | Title and text in English and Arabic; audience Everyone, chosen Departments (with their sub-departments) or chosen Work sites, with a live "N people" count; Send now, Send later (date and time) or Save as draft; phone preview; sent list with Title, To and State (Draft, Planned, Sent, Withdrawn). Drafts and planned ones can be edited; a sent one can be withdrawn (it disappears from phones and the website). |
| Work app | A card on Home under the clock-in card for the newest unread announcement, with "See all"; a list with a red dot on unread ones; a detail screen that marks it read; the push notification opens the list. |
| Employee website (/me) | New Announcements tab; opening an item marks it read. |
| Push | Title plus the first 160 characters of the text, to every phone of the people in the audience (batches of 50). |

Code: munaxa-work#139 (new module `@work/announcements`, ADR-0097, migration `20261208220000_announcements`)
and munaxa-identity#74 (new rights). Merge commits are listed under "State".

## Rights

- `announcements.announcement.manage` (write, send, withdraw, count audience): Work HR administrator and Work organisation administrator.
  In Testing the org-admin persona holds it (the HR officer persona's sign-in token would pass the 3072-byte cookie limit).
- `announcements.announcement.read-own`: every employee with a Work login; they only ever get announcements meant for them.

## How "Send later" works

There is no background scheduler in Work. A planned announcement is released the first time anyone opens an announcements list or
page after its time (one database update, stamped as sent at the planned time, by `system:announcements-schedule`). The push goes out
at that moment. In practice this is within minutes when people use the app; if nobody opens anything, it waits. **[R]** add a
scheduler later if exact times matter.

## Security review (independent agent, before merge)

0 Critical, 0 High, 0 Medium.

- Fixed in `2644fd7`: L-1 the release was stamped with the employee who triggered it (now the system); L-3 a work site audience could reach
  people whose job there had ended (now only jobs in force); I-1 the website marked items read on page load (now only when opened); I-2 the
  reader's membership was not checked as active (now checked).
- **Accepted L-2:** anyone with the manage right can see how many people are in a department or work site through the audience count. They
  are HR administrators who already see staff lists, so it is accepted. Noted here for the record.

## Checks

- Module tests 13, API tests (catalogue now 297 grants, 20 modules), app tests 5 new (106 in all), Identity token-size test, all CI jobs green.
- Database drift check and the API description file (`docs/api/openapi.json`) regenerated and checked by CI.

## To put it on Testing (not deployed; Testing stays off until the owner says start)

1. Deploy Work at or after the #139 merge commit. CD runs the migration `20261208220000_announcements` while Testing is up.
2. Reload Work roles (`seed-work-roles`) and restart Identity so the new rights reach sign-in tokens.
3. New Work app APK (built automatically from main) for the Home card, list and push opening.

## State

- munaxa-work#139 MERGED `2b72ac4` (all CI jobs green).
- munaxa-identity#74 MERGED `ead58ca`.
- Not deployed. Testing is off.

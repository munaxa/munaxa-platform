# Addendum: deleted leave type stops new days (owner decision I-3)

14 Dec 2026, 12:02 Amman. Tamer asked what happens to leave on a deleted leave type (review I-3 of
work#165) and picked **"Stop new days, keep earned"** on a decision card.

- From the day a leave type is deleted, no new days build up on it: `leave.run-accrual` refuses a
  period that starts on or after the delete day (`leave_type_deleted`). The period it was deleted in
  (it began before the delete) is still given in full.
- Days already earned stay in each person's balance and are still paid in the end-of-service payout.
  Nothing already granted is changed.
- The delete day is kept on the type as `metadata.retiredOn`. A type deleted before this change has
  no day recorded and gives no new days at all.
- Delete dialog text (EN/AR) now says so.
- Test: May and June accrued, type deleted 15 June, July refused, the 4 earned days stay. **[V]**

PR: munaxa-work#166. Not deployed; goes out at the next Testing start.

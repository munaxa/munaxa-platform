# Security review: Work leave documents (munaxa-work#104)

**Date** 2 Dec 2026 · **Thread** "Review Work leave steps and doctor role security" · read-only independent review, nothing deployed, Testing off.

**Reviewed:** munaxa-work#104 head `ef79323` (ADR-0086). It adds documents on leave requests (often sick notes, so health data), stored in PostgreSQL. It also adds a raw-body upload middleware, 2 upload and 4 download endpoints, hourly leave and the one-step leave type form. Requested by the thread "Make Munaxa Work usable for every role". [PR review](https://github.com/munaxa/munaxa-work/pull/104#pullrequestreview-6155867172).

**Method:** I read the full diff and the rate-limit and security-header code it relies on. **[U]** I did not run the tests: the private package registry needs a token.

## Result: 0 Critical, 0 High, 3 Medium, 4 Low

| Question | Answer |
| --- | --- |
| Cross-company | **No.** Every query filters `tenant_id`, and the table has forced RLS (`app_protect_table`). |
| Who opens which document | Own: the caller's own employment. HR register: `leave.read`. Team: a current direct report, and only on requests with no doctor step. Doctor: pending request, on the doctor's turn, not their own. Everything else answers 404. The bytes are read only after a door allows it. |
| Out of turn | The doctor loses access once their step has passed. The manager is blocked on requests with a doctor step. |
| Manager seeing sick notes | **Yes, whenever the request has no doctor step, which is the default (M-3).** |
| Upload limits and content sniffing | PDF/JPEG/PNG only, checked against the first bytes; 5 MB enforced in the middleware, the domain and the database; file name sanitised. |
| Download headers | Always `attachment`, `nosniff`, `default-src 'none'` (with `sandbox` on the portal proxies), `no-store`. The proxies accept only a UUID path and the three types. |
| DoS via raw body | **Yes (M-1, M-2).** |

## Medium

- **M-1 Up to 5 MB held in memory per call before sign-in is checked.** The upload middleware buffers the body before Nest's guards run. Any request carrying an `Authorization` header skips the anonymous address limit, and the per-person limit runs only after authentication. A junk bearer token with a PDF content type gets 5 MB buffered every time, with no limit. **Fix [R]:** authenticate before buffering, or cap concurrent uploads and always rate-limit these paths by address.
- **M-2 One employee can fill the shared database.** There is no quota on unclaimed uploads: about 5 GB a minute under the per-person limit. Nothing removes unclaimed files. **Fix [R]:** a per-uploader cap on unclaimed files, a per-route limit and a clean-up job.
- **M-3 Sick notes reach the line manager by default [O].** The team door serves documents whenever the request has no doctor step. Existing sick rules route line manager then HR, so they have none. **Fix [R]:** do not serve documents through the team door, or only on types HR marks as non-medical. The owner should decide.

## Low

- **L-1** Both HR roles (`leave.read`) open every document, sick notes behind a doctor step included. This matches the ADR; tell the owner.
- **L-2** An amendment carries forward the original's document, but the team door checks the amendment's steps rather than the original's.
- **L-3** Files are not scanned for malware. A PDF can carry active content to HR's or the doctor's machine.
- **L-4** The employee portal's server-action body limit is now 6 MB for every action, read before the session check.

## Status

Findings sent to the building thread. A re-review follows when it posts a new head. Nothing deployed.

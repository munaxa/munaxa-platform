# Re-review: Work leave documents (munaxa-work#104 head `3d783bf`)

**Date** 2 Dec 2026 · read-only, nothing deployed. [PR review](https://github.com/munaxa/munaxa-work/pull/104#pullrequestreview-6155962683). Tests not run here [U].

## Result: 0 Critical, 0 High, 0 Medium remain

| Finding | Status |
| --- | --- |
| M-1 5 MB buffered before sign-in | **Fixed.** The middleware only refuses a declared size over 5 MB. The controller reads the body after authentication, rate limits and guards, caps it at 5 MB as the bytes arrive, and reads at most 8 uploads at once per process. |
| M-2 unbounded unclaimed uploads | **Fixed.** At most 5 unclaimed files per uploader. Unclaimed files older than 24 h are deleted on each upload. |
| M-3 sick notes to the line manager | **Fixed, safest option, owner card pending.** The team door, its route and the manager-portal link were removed. The team view only says that a document is attached. |
| L-2 amendment under the team door | No longer applies. |
| L-1, L-3, L-4 | Remain as documented Lows. |

## New Lows (not blocking)

- **N-1** The upload slot counter is released only on `end`, `error` or the size limit. A dropped connection that emits none of these would leave a slot taken; after 8, uploads answer 429 until restart. Also release on `close`.
- **N-2** A signed-in caller who sends 8 bodies very slowly holds every slot until the server's request timeout. A short per-upload read timeout fixes N-1 and N-2.
- **N-3** The bytes are read before the module's permission check, so any signed-in member can make the API read 5 MB once before the 403. Bounded by the slots and the per-person limit.

Verdict: clear to merge work#104 once CI passes.

**Follow-up (work `7314cde`):** N-1 and N-2 are fixed: a `close` handler and a 60 s read timeout settle the read once (guarded) and free the slot. N-3 stays, bounded.

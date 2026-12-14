# Re-review 01: fixes for H-1, L-1, L-2, L-3, I-1 (14 Dec 2026)

Re-checked: munaxa-work `5ebbd32` (on top of `6b4d2fe`) and munaxa-platform `44f39c5` (PR #448 branch).

| Finding | Fix | Result |
| --- | --- | --- |
| H-1 refused budget locks out the websites | `rate-limit.ts`: a call with a credential and **no** `X-Forwarded-For` (Work's own websites, inside the network) passes straight through; the refused budget applies only to calls through the load balancer, which always adds the header. New test: 15 junk-cookie calls without the header, then a valid credential from the same address gets 200; flood tests now send the header. | **Fixed** [V]. Outside callers cannot reach work-api except through the ALB, so they cannot drop the header to skip the budget. |
| L-1 peek/count not atomic | Accepted, explained in a code comment. | **Accepted** (bounded by what one address has in flight). |
| L-2 operator ranges choose their address with the switch on | Documented in `cloudflare-front.md` "Limits to know" (leave `operator_cidrs` empty or put the operator host behind Cloudflare Access if not acceptable). | **Documented**, owner-accepted risk when the switch is turned on. |
| L-3 any Cloudflare zone can reach the ALB | Documented as the next step (secret header + ALB rule, or ALB mutual TLS with Authenticated Origin Pulls); not built. | **Documented**, open until that change is wanted. |
| I-1 misplaced doc comment | Fixed (`peek` and `size` each have their own). | **Fixed** [V]. |
| I-2 vacancies one `filledFor` per approved place | Left (speed only). | Open, Info. |
| I-4 deploy order | platform#448 merges after Testing stops and before the next deploy. | Plan noted. Until #448 is applied, work-api sees the ALB address for every outside caller, so its anonymous and refused budgets are shared by all phone users. |

Residual (Info, I-5): a junk cookie sent to a Work website is still forwarded to work-api and costs
one token check per API call, with no address limit on that path (the same as before work#164).
A Cloudflare rate rule (runbook step 6) or a website-side check that the cookie is a well-formed
token would cover it.

**Result after re-review: 0 Critical, 0 High, 0 Medium open. Lows: L-1 accepted, L-2 and L-3
documented for when Cloudflare is turned on.** The reviewer does not merge work#164 or platform#448.

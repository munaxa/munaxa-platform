# www.munaxa.com: offer and copy review (Work page first)

Date: 21 Dec 2026. Requested by Tamer (`/offer-copy-panel www.munaxa.com`). **Advice only. Nothing on the website was changed.**
Method: an AI-simulated two-lens panel (growth/conversion, customer conversations) from the "Marketing Brain" plugin's public notes. The plugin's named founders did not take part.
Evidence used: live pages fetched 21 Dec ([AI-readiness audit](../2026-12-21-website-ai-search-audit/00-lead-orchestrator.md)), the pricing proposal ([2026-12-20-market-pricing-and-marketing-plan](../2026-12-20-market-pricing-and-marketing-plan/)), and the Work payroll checks against an accountant's real payslips (12-18 Dec reports).

Labels: **[V]** observed, **[H]** hypothesis (not tested with buyers), **[O]** owner decision.

## 1. Decision

- **Customer:** HR or finance lead at a Jordanian company with roughly 20 to 200 employees, running payroll in Excel or an older local system [H: chosen because Work is the most complete product and pricing targets this size].
- **Traffic:** small, pre-launch. Visitors come from direct outreach, the Work brochure, social posts and branded search [E]. No analytics on the site (privacy policy); the contact form records the page it was sent from [V].
- **Action:** a qualified request for a Work walk-through (the existing form).
- **Uncertainty:** what a buyer cannot yet check before they write to us.

What the Work page shows today [V]: headline "One employee record, from offer to payslip."; button "Contact us"; payroll section says statutory rules are "added one country at a time, once a payroll specialist has verified them"; no price; no named customer; no screenshot of a Jordanian payslip; form asks name, work email, phone, company, employees, message; after sending, "A Munaxa Work specialist will get back to you", with no time or next step.

## 2. Discussion

**Growth lens:** The page describes a system ("human capital management", "one record") instead of the job the buyer has each month: getting Jordanian payroll right with Social Security and income tax, then the bank transfer list. Work already does this, and three real accountant payslips match to the fils. That is the strongest fact Munaxa has, and the page hides it behind a hedge that reads as "Jordan may not be done yet".

**Conversations lens:** A Jordanian HR manager's first questions are likely [H]: Does it do SSC and income tax the Jordanian way? Is it in Arabic? What does it cost? Who sets it up, and how long until our first payroll? Will my data stay with us? The page answers the Arabic question, partly answers data, and answers none of the others. "Contact us" with no promised reply time asks them to take the first risk.

**Challenge.** Conversations lens: "If we lead with payroll, do we lose companies that want leave and attendance first?" Growth lens: "Keep 'one record' as the line under the headline and leave the four module sections as they are. We change only the headline, one proof block and the button, so we can tell what moved the result."

**Agreement:** proof first, then a next step that says what happens. Price is a separate decision (it is still a proposal) and must not be changed in the same test.

## 3. Drafts (English; Arabic version to follow the same meaning, "Munaxa" stays in Latin letters)

**Bet A: clearer outcome (copy only)**
- Eyebrow: HR and payroll software for Jordan
- Headline: **Run payroll in Jordan, Social Security and income tax included.**
- Sub-line: Leave, attendance and payroll on one employee record, in Arabic and English. Every number on the payslip shows where it came from.
- Proof block, directly under the hero: a picture of a sample payslip (made-up employee, labelled "Example") with the line "Checked line by line against payslips from a Jordanian accountant." [O: confirm the wording and that the accountant agrees it may be said; no name, no client.]
- Button: **Book a 30-minute walk-through** (form unchanged).
- After sending: "Thank you. We reply within one working day (Sunday to Thursday) to agree a time. In the call we run a sample month of payroll with your own salary structure." [O: only if the team can keep the one-day promise.]
- Remove the hedge for Jordan; keep "other countries are added once a payroll specialist has verified them".

**Bet B: lower setup effort (offer, not copy)**
- Headline unchanged. Button: **Get your first payroll set up with us**.
- Offer: "Send us your current employee list and last month's payroll sheet. We load them and run the month with you before you pay anything." [O: this is a service commitment and needs the owner's yes; files must be received under the privacy policy, and HR data is sensitive.]

Bet B changes the offer and the team's workload; Bet A changes only words. Do not run both at once.

## 4. Verdict

Start with **Bet A**. It uses evidence Munaxa already has, costs nothing to run, and can be undone in one commit. Hold Bet B until there are real conversations showing that setup effort, not trust in Jordanian payroll, is what stops buyers.

## 5. First test (small traffic, so a reversible discovery step, not an A/B split)

- **Eligible audience:** all visits to `/work`, English and (once built) Arabic.
- **Comparison:** 4 weeks before the change vs 4 weeks after, same outreach volume (note any campaign in the report).
- **Primary metric:** qualified walk-through requests ÷ `/work` page views (Cloudflare zone analytics, no cookies). Qualified = real company, 10+ employees, Jordan.
- **Guardrail:** share of form requests that are spam or unqualified; reply time kept within the promised one working day.
- **Also record:** the first question each lead asks in their message, word for word kept private (counts by theme only in reports).
- **Decision rule:** keep Bet A if qualified requests do not fall. With so few visits, treat the buyers' questions as the main result: if most ask about price, publish the price answer next (separate change); if most ask about setup, consider Bet B.

## 6. Owner decisions [O]

1. Approve Bet A copy (website change in `munaxa/munaxa`, then Arabic).
2. Confirm the payslip-check sentence may be published.
3. Confirm a one-working-day reply promise.
4. Bet B and prices stay separate decisions.

Optional tool: the plugin publisher's product, [Poptin](https://www.poptin.com/), is not needed here: the existing form does the job, and adding it would conflict with the privacy policy's "no tracking tools" statement.

# Customer data after cancelling: how long to keep it, when to delete it

Date: 20 December 2026. Thread "Set data keeping rules after cancelling". Owner question (Tamer): is the
"90 days after cancelling, then delete" example based on regulations, or on what other companies do,
and update the terms of use for it.

Labels: **[V]** verified (source read), **[E]** estimated, **[R]** recommended, **[U]** unverified,
**[O]** owner action. This is research and draft legal-style wording, **not legal advice: a Jordanian
lawyer should check it before it is published.**

## Short answer

- **No law sets "90 days".** Jordan's Personal Data Protection Law (PDPL) and GDPR both say the same
  thing in general terms: a processor (Munaxa) must **delete or hand back** the customer's data when the
  service ends, and data must not be kept once its purpose is over. They do not give a number of days. [V]
- **The number comes from market practice.** Published periods: BambooHR 30 days, Personio 30 days,
  DocuWare 60 to 90 days (+30 for backups), Microsoft 365 90 days (all gone by 180), Zendesk 90 days
  before deletion starts, Google Cloud/Workspace 30-day recovery then up to 180 days. 90 days is at the
  generous end of normal. [V]
- **The long legal periods (4, 10, 15 years) belong to the customer, not Munaxa.** Tax, commercial-book,
  Social Security and labour rules oblige the employer or school to keep its records. Munaxa only
  processes them for the customer, so the customer must export what it needs. [V for the laws; the
  controller/processor reading is **[E]**, standard but for a lawyer to confirm]
- **Today Munaxa keeps everything forever after cancelling.** Under PDPL Art. 6(B) and Art. 12(C) that
  is the part that is out of line, not the 90 days. [V for the law; current state from code below]
- **[R] Recommended rule:** 90 days export-only after cancelling, then deleted from live systems within
  30 days, backups gone within a further 35 days (about 155 days at most, under Microsoft's and Google's
  180-day ceilings). Earlier deletion on written request. Legal-hold exception. Munaxa's own invoices and
  contracts kept 10 years (its own books).

## 1. What Munaxa does today [V]

| Stage | Today | Source |
| --- | --- | --- |
| Payment late | Everything works | Control subscription states |
| Grace, 14 days default | Works, no new users/uploads/employees | Control |
| Expired / suspended | Read-only | Control |
| Cancelled | Sign-in only to export (Work per area, Docs bulk download + audit reports, School read-only) | `munaxa-control` `apps/api/src/entitlements/entitlements.service.ts` (a cancelled tenant gets its CANCELLED export-only snapshot) |
| Comes back | Restored as it was | Control |
| After cancelling | **Never deleted**; Control has no "delete customer" | coordinator check, confirmed: no deletion job found |
| Database backups | 35 days in Production, 7 in Testing | `infra/aws/stack/envs/prod.tfvars:28`, `variables.tf:390` |
| S3 old file versions | Expire after 30 days | `infra/aws/stack/storage.tf:118` |

The website terms (munaxa.com/terms) covered only the website and pointed to a "separate written
agreement" for products. No customer agreement or data processing terms exist in any repo. The privacy
policy (munaxa.com/privacy) already says the customer is the controller of product data and Munaxa
processes it on the customer's instructions.

## 2. Jordan: Personal Data Protection Law No. 24 of 2023 [V]

Source: official English translation, Ministry of Digital Economy and Entrepreneurship,
<https://www.modee.gov.jo/EBV4.0/Root_Storage/EN/1/PDP_Law_-_English_Version-_officail_translation.pdf>.

- **Art. 6(B):** processed data "shall not be retained after the fulfilment of the purpose for which it
  was processed", unless other legislation provides otherwise.
- **Art. 7(E):** processing must not allow identifying the person after the purpose is fulfilled.
- **Art. 12(C), processor duty:** "Erase the Data upon the lapse of the Processing duration or handle it
  to the Controller." This is the rule that applies to Munaxa as processor when a subscription ends.
- **Art. 4(B)(5) and Art. 10:** the person's right to erasure; the controller erases on request in the
  listed cases.
- **Penalties:** Art. 21(A)(4) administrative fine up to 500 JOD per day of breach, capped at 3% of the
  previous year's revenue; Art. 22(A) criminal fine 1,000 to 10,000 JOD (doubled on repeat); Art. 22(B)
  the court may order the data destroyed.
- No number of days is set. **[U]** Implementing regulations/instructions under the PDPL were not found
  to add a period; a lawyer should confirm the latest instructions from the Personal Data Protection
  Council.

**Reading:** keeping a cancelled customer's data indefinitely, with no purpose and no agreed period,
does not fit Art. 6(B) and Art. 12(C). A fixed, published export window followed by deletion does.

## 3. Jordan: record-keeping rules (the customer's duty)

| Rule | Period | Who must keep it | Status |
| --- | --- | --- | --- |
| Income Tax Law No. 34 of 2014, **Art. 23(A)**: keep books and records | **4 years** from the end of the tax period / filing / assessment; longer while a dispute is open (Art. 23(B)). Audit up to 4 years, doubled for fraud (Art. 29(D)) | Taxpayer (the employer, for payroll withholding) | [V] <https://www.istd.gov.jo/ebv4.0/root_storage/en/eb_list_page/income_tax_law_no34.pdf> |
| Commercial Law No. 12 of 1966, **Art. 19**: keep commercial books after closing | **10 years** | The trader (the customer for its books; Munaxa for its own invoices) | [V] secondary source <https://jordan-lawyer.com/2021/08/05/%d8%a7%d9%84%d8%af%d9%81%d8%a7%d8%aa%d8%b1-%d8%a7%d9%84%d8%aa%d8%ac%d8%a7%d8%b1%d9%8a%d8%a9/> |
| Social Security Law: the Corporation can claim unpaid contributions for **15 years**; insured person's claims 5 years; employer's data must match the books it keeps under the Labour Law | 15 years (practical reason to keep wage records) | Employer | [V] text of the earlier law, art. 68 / 18 at <https://www.mohamah.net/law/?p=50928>; **[U]** article numbers in the current Law No. 1 of 2014 as amended |
| Labour Law No. 8 of 1996, **Art. 138(b)**: workers' claims not heard after **2 years**; Art. 8(b) employer keeps workers' records (no period set) | 2 years | Employer | [V] <https://www.mol.gov.jo/ebv4.0/root_storage/en/eb_list_page/labor_law_no_8_of_1996.pdf> |
| Schools: student records | Ministry of Education rules **[U]** not researched in detail | School | [U] |

**Reading [E]:** these duties fall on the employer or school, the controller. They are why customers
must be able to export everything (Munaxa already allows that), not a reason for Munaxa to hold data
for 10 to 15 years after a customer leaves. BambooHR keeps payroll data 7 years only because BambooHR
itself runs payroll filings; Munaxa Work does not file on the customer's behalf. If Munaxa ever wants
to offer long-term keeping, that is a paid archive under the customer's instructions, a new feature.

## 4. GDPR as a reference point [V]

- **Art. 28(3)(g):** the processor, at the controller's choice, "deletes or returns all the personal data
  ... after the end of the provision of services ... and deletes existing copies unless Union or Member
  State law requires storage". <https://gdpr-info.eu/art-28-gdpr/>
- **Art. 5(1)(e)** storage limitation: no longer than necessary.
- Again no number of days; contracts set them. Same shape as Jordan's Art. 12(C).

## 5. What comparable products publish [V]

| Product | Type | After the subscription ends | Source |
| --- | --- | --- | --- |
| BambooHR | HR | 30 days to download (none if terminated for non-payment or breach), then deleted; payroll data may be kept 7 years | <https://www.bamboohr.com/legal/terms-of-service> s.2.5 |
| Personio | HR | Kept 30 days after the agreement ends for export or deletion request, then deleted | <https://hr.personio.de/hubfs/EN_Downloads/Personio_DPA_EN.pdf> s.10.2-10.4 |
| DocuWare Cloud | Documents | Deleted from production 60 to 90 days after termination, backups 30 days later at most | <https://knowledgecenter.docuware.com/docs/docuware-cloud-data-handover> |
| Microsoft 365 | Office/docs | 90 days in a limited-function account to extract data, then deleted; all gone within 180 days | <https://learn.microsoft.com/en-us/compliance/assurance/assurance-data-retention-deletion-and-destruction-overview> |
| Google Cloud / Workspace | Office/docs (also Google for Education) | Up to 30-day recovery, then deleted within at most 180 days | <https://cloud.google.com/terms/data-processing-terms> s.6.2 |
| Zendesk | SaaS reference | Deletion starts 90 days after cancellation; 40 days more for data, ~130 for backups | <https://support.zendesk.com/hc/en-us/articles/4408883628954-Zendesk-Service-Data-Deletion-Policy> |
| Remote.com | HR/payroll | Deleted within 30 days of a written request, except what law requires | <https://support.remote.com/hc/en-us/articles/4996396919565> |

Not found published: ZenHR, Bayzat, Jisr, Menaitech, Classera, PowerSchool (pages empty or behind
sign-in). **[U]**

**Range:** 30 days (HR tools) to 90 days (Microsoft, DocuWare, Zendesk) for export; 180 days the usual
outside limit for everything, backups included.

## 6. Recommendation [R]

1. **Export window: 90 days** after cancellation or end of term, export-only (today's state). Longer
   than BambooHR/Personio, same as Microsoft. Good for Jordanian customers who may need to pull a full
   year of payroll for year-end tax filing or a Social Security check.
2. **Deletion:** within 30 days after the window, from databases and file storage; backups expire within
   a further 35 days (Production RDS 35 days, S3 old versions 30). Worst case about 155 days.
3. **Come back within 90 days:** restored as it was (today's behaviour).
4. **Earlier deletion** on the customer's written request.
5. **Non-payment:** keep the same 90-day export window (more generous than BambooHR, simpler to run).
6. **Legal hold:** keep longer only if the law requires it or for an open legal claim, for that purpose only.
7. **Munaxa's own records** (invoices, contracts, Control billing history): keep 10 years (Commercial
   Law Art. 19) and at least 4 years for tax (Income Tax Law Art. 23). These are Munaxa's own data,
   separate from customer data.
8. **Own-server installs:** the customer's data stays on its servers; the customer decides.
9. **Tell the customer:** an email when the subscription is cancelled, and reminders at 30 and 7 days
   before deletion (a new feature, part of item 10).
10. **[O] Deletion job:** building it (Control marks customers for deletion; each product deletes its
    tenant database/schema and S3 prefix; Identity removes memberships) is a **new feature** and needs
    Tamer's yes before anyone builds it.

## 7. Terms of use change (draft PR)

[munaxa/munaxa#278](https://github.com/munaxa/munaxa/pull/278), **draft, not to merge yet**:

- `/terms`: new section 3 "Your organization's data when a subscription ends" with the rule above, the
  customer's duty to keep legal records, and the own-server case. The customer's agreement prevails.
- `/privacy`: scope paragraph points to that section. Dates set to 20 December 2026.

Why not merge yet: the site would then promise deletion that does not happen today. Merge it when the
deletion job (item 10) is live, after a lawyer has checked the wording. Arabic version of the terms is
not part of this change (the page is English only today).

## 8. Open points

- [O] Tamer: approve the 90-day rule, or pick another number.
- [O] Tamer: say yes/no to building the deletion job and reminder emails (new feature).
- [O] Lawyer check of the terms section and of the controller/processor reading in section 3.
- [U] School record-keeping rules from the Ministry of Education not researched.
- A customer agreement / data processing terms document still does not exist; the website terms point
  to one.

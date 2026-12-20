# Munaxa market prices and a plan to start selling (20 Dec 2026)

Asked by Tamer (owner) on 20 Dec 2026: research the market prices and subscriptions of apps like
Munaxa's, then propose a sensible plan to start marketing to customers, taking the AWS cost into
account. **Research and proposal only: no app code, Control plan or AWS resource was changed.**

Labels: **[V]** verified from the source on the date shown, **[E]** estimated, **[R]** recommended,
**[U]** unverified, **[O]** owner decision or action. Prices in JOD use 1 JOD = 1.41 USD (the dinar's
fixed peg, 0.709 JOD per USD). All prices exclude sales tax.

## 1. Summary

1. **Most MENA competitors hide their prices.** ZenHR, Bayzat, Jisr (above its small-company offer),
   Menaitech, Classera and Wazen all sell by quote. The ones that publish prices put HR and payroll
   at **US$1.4 to 4 per employee per month** in the region, and US$10 to 25 for global tools. That
   gap is the room Munaxa can play in. [V]
2. **The cheapest local rival is very cheap.** Dawam HR sells Jordan HR at flat **9 to 49 JOD a
   month** for up to 100 employees, but says nothing about Social Security or fingerprint devices.
   Munaxa should not try to be cheaper; it should win on **Jordan payroll done to the fils (SSC,
   income tax, provident fund, 13th/14th salary), fingerprint devices plus geofenced phone punches,
   and Arabic/English**. [V]
3. **Proposed prices [R]:**
   - **Work:** 1 / 2 / 3 JOD per employee per month (Attendance / HR + Payroll / Plus), minimums 25 /
     49 / 99 JOD a month, paid yearly.
   - **Docs:** 49 JOD a month for a team of up to 10 users; 6 JOD per user per month for Business;
     9 JOD for Enterprise.
   - **School:** 5 JOD per student per year (Essentials) or 8 JOD (Complete, with bus tracking and the
     driver app). Parent, teacher and driver accounts are free.
   - **Own server (on-premises):** the same yearly price, with a higher minimum and an installation fee.
4. **AWS cost:** one shared production stack for all apps costs about **US$340 a month lean** (one
   copy of each service, single-zone database) or **about US$550 a month** with two copies of each
   service and a standby database. Each extra customer adds only **US$0.5 to 3 a month**. With these
   prices the AWS bill is covered by about **120 to 200 paying employees on Work HR + Payroll** (3 or
   4 companies of 50). [E] The AWS Activate credits cover the bill first (amount: check Billing >
   Credits); after they run out the numbers above are the real monthly cost.
5. **Plan:** founder-led sales to a short list of Jordan companies and schools, a "founding
   customer" offer for the first 10 customers of each app, partnerships with accountants and
   fingerprint-device sellers, and modest ads. **90-day budget about 2,000 JOD (US$2,800)** on top of
   AWS. [R]
6. **Before the first invoice [O]:** finish the LLC registration (contracts, invoices, sales tax,
   JoFotara e-invoicing, bank account), put production live, and publish terms and a privacy policy.

## 2. What competitors charge

Dates are when the page was read. "Quote" means the vendor does not publish a price.

### 2.1 HR, attendance and payroll (compare with Munaxa Work)

| Vendor (home market) | Public price | Model | Source, date |
| --- | --- | --- | --- |
| **Dawam HR** (Jordan + 6 MENA markets) | 9 JOD/mo (1-10 employees), 19 (11-30), 34 (31-60), 49 (61-100), quote above 100; 30-day free trial | Flat by size band; GPS + geofence; SSC and fingerprint devices not mentioned | [hrdawam.com](https://hrdawam.com/en/), 20 Dec 2026 [V] |
| **ZenHR** (Jordan-founded, 11 MENA countries) | Quote. Value and Advanced bundles; ATS, performance and succession are paid add-ons | Per organisation by headcount, countries and bundle | [zenhr.com pricing](https://www.zenhr.com/en/zenhr-pricing), 19 Dec 2026 [V] |
| **Menaitech / MenaHR** (Jordan, enterprise) | Quote | Licence and cloud, enterprise sales | [menaitech.com](https://menaitech.com/en/products/), [G2](https://www.g2.com/products/menaitech/pricing), 20 Dec 2026 [V] |
| **Jisr** (Saudi) | "Starts from 3,000 SAR per year" up to 49 employees (Monshaat offer, about 47 JOD a month); otherwise quote | Modules People, Talent, Spend | [jisr.net/en/pricing](https://www.jisr.net/en/pricing), 20 Dec 2026 [V] |
| **Bayzat** (UAE) | Quote. RFP data quoted by a review site: from 15 SAR per user per month for 1-50 employees | Per employee, modules | [Capterra](https://www.capterra.com/p/166098/Bayzat/) 18 Dec 2026 [V]; [hr.software](https://www.hr.software/reviews/bayzat) [U] |
| **greytHR** (Middle East) | Essential US$50/mo incl. 10 employees, then US$2 per employee; Growth US$60 incl. 10, then US$3; Premium quote | Base + per employee | [greythr.com/middle-east/pricing](https://www.greythr.com/middle-east/pricing/), 19 Dec 2026 [V] |
| **Zoho Payroll** (UAE) | Base AED 35-75/mo yearly (incl. 5 employees) + AED 7-15 per extra employee (yearly); monthly billing higher | Base + per employee | [zoho.com/en-ae/payroll/pricing](https://www.zoho.com/en-ae/payroll/pricing/), 17 Dec 2026 [V] |
| **Zoho People** (UAE) | About AED 6 per employee per month | Per employee | [neuralhr.ai comparison](https://neuralhr.ai/en/hr-software-pricing-comparison), updated 17 Dec 2026 [U] |
| **Darwinbox** (enterprise) | "Typically AED 12,000+/mo for 100 emp"; implementation 1-3 months of subscription | Quote | same neuralhr.ai page [U] |
| **BambooHR** (global) | Core US$10, Pro US$17, Elite US$25 per employee per month; 25 or fewer employees flat US$250 / 425 / 650 a month | Per employee | [bamboohr.com/pricing](https://www.bamboohr.com/pricing/), 19 Dec 2026 [V] |

Fingerprint devices in Jordan: ZKTeco iFace402 (ZK-402) listed at **299 JOD** by a Jordan seller
([cse.jo](https://cse.jo/zkteco-iface402-time-attendance-and-access-control-terminal)) [V]. Customers
usually already own such a device; Munaxa's fingerprint connector reads it.

**What the numbers say.** In Jordan and the Gulf the published range for HR + payroll is about
**1.4 to 3 JOD per employee per month** (greytHR, Zoho Payroll, Bayzat RFP figure), with Dawam far
below and global tools (BambooHR) far above. Most serious local competitors hide prices, so a clear
public price is itself a selling point for small companies.

### 2.2 Document control (compare with Munaxa Docs)

| Vendor | Public price | Source, date |
| --- | --- | --- |
| Microsoft SharePoint (Microsoft 365) | From US$5 per user per month (general storage, no controlled-copy workflow out of the box) | [priceithere.com](https://priceithere.com/document-management-software-prices/), Feb 2026 [V] |
| Box for Business | From US$15 per user per month | same [V] |
| DocuWare | From US$25 per user per month (cloud or on-premises) | same [V] |
| Laserfiche | From US$50 per user per month | same [V] |
| M-Files | From US$55 per user per month | same [V] |
| On-premises DMS in general | US$5,000-25,000 upfront for 25 users + US$100-500 a month maintenance; implementation US$500-8,000 | same [V] |
| Qualio (quality/ISO document control) | "Plans start at $25,000 per year" | [qualio.com/pricing](https://www.qualio.com/pricing), 20 Dec 2026 [V] |
| Autodesk Docs (AEC, DWG) | No longer sold on its own: included with eligible Autodesk subscriptions as Forma Data Management | [autodesk.com](https://www.autodesk.com/products/forma-data-management/buy), 20 Dec 2026 [V] |

**What the numbers say.** Real document-control systems (approvals, revisions, controlled copies,
audit) start around **US$25 per user per month**, and quality systems at US$25,000 a year. Munaxa
Docs, with document-number footers, revisions and DWG copies, can be priced well below that and still
far above generic file sharing.

### 2.3 School management (compare with Munaxa School)

| Vendor | Public price | Source, date |
| --- | --- | --- |
| **SAMS** (Arab schools, prices in JOD/SAR/AED/USD) | Per enrolled student per year; parent, teacher, staff accounts free; minimum 75 / 150 / 250 students (Basic / Professional / Enterprise); monthly billing +20%; bus tracking in Professional; WhatsApp 1,000 messages 30 JOD, SMS 1,000 for 25 JOD. Per-student figure not visible in the page text | [usesams.com](https://usesams.com/), 20 Dec 2026 [V] |
| EduSys (UAE) | "1 to 5 AED per student/month", "4,000 AED/Year or more"; bus/vehicle tracking module | [edusyserp.com](https://www.edusyserp.com/en-ae/school-management-software.html), 20 Dec 2026 [V] |
| Fedena | Flat US$999 / 1,399 / 1,699 a year, unlimited users | [hackceleration.com](https://hackceleration.com/labs/best/school-management-software), prices checked 2026 [V] |
| DreamClass | US$99 / 189 / 259 a month yearly (100 / 300 / 500 students) | same [V] |
| MyScol | €504 / 1,440 / 2,160 a year (50 / 250 / 500 students) | same [V] |
| Kinderpedia | €49 / 99 / 199 a month yearly, per school | same [V] |
| Classera, Wazen (Saudi) | Quote | [lkwjd.com](https://lkwjd.com/classera-review), [wazen.sa](https://wazen.sa/ar/new-schools), 20 Dec 2026 [V] |

Market size: nearly half a million students were in Jordan's private schools in the 2025/2026
second semester ([Al Mamlaka, 1 Feb 2026](https://almamlakatv.com/ar/news/189459)) [V]. The number
of private schools was not confirmed from an official source [U].

**What the numbers say.** Published school prices work out at roughly **2 to 12 JOD per student per
year**, usually with a yearly minimum. Parents and teachers are free almost everywhere. Bus tracking
is sold as a higher tier or add-on.

## 3. What AWS costs per customer

Rates are AWS list prices for eu-central-1 read from the AWS Pricing API on 20 Dec 2026 [V]:
Fargate US$0.04656 per vCPU-hour and US$0.00511 per GB-hour; Application Load Balancer US$0.027 an
hour + US$0.008 per LCU-hour; public IPv4 US$0.005 an hour; RDS PostgreSQL db.t4g.small US$0.037 an
hour (single-zone), db.t4g.medium Multi-AZ US$0.149 an hour.

All customers share one production stack (separate database per product, as built). [E]

| Item, US$ a month | Lean (1 copy of each service, single-zone DB) | Resilient (2 copies of each API, standby DB) |
| --- | --- | --- |
| Containers (Identity, Control, Work, School, Docs incl. scanner) | 170 | 252 |
| Public IPv4 (12 / 16 tasks) | 44 | 58 |
| Load balancer | 25 | 30 |
| Database + storage + backups | 35 | 127 |
| Cache (Valkey) [U] | 13 | 13 |
| Secrets, keys, logs, images, DNS, email, file storage, firewall | 50 | 70 |
| **Total** | **about 340** | **about 550** |

- **Each extra customer adds US$0.5 to 3 a month** (files, email, logs). Containers only need to grow
  after many customers, about US$20 a month per extra copy. [E]
- **Testing** stays at about US$24 a month idle plus about US$0.20 to 0.30 per hour when on
  ([5 Dec report](../2026-12-05-aws-cost-increase/)). [V]
- **A customer who wants its own cloud copy** (not shared) costs about US$250 to 350 a month by
  itself, so it should be priced from **450 JOD a month**, or sold as own server. [E]
- **Credits:** AWS Activate Founders was approved on 8 Dec. Founders packages are usually US$1,000
  (the application allowed up to US$5,000); the exact amount and expiry date are in Billing >
  Credits [O]. US$1,000 pays a lean stack for about 3 months; US$5,000 pays it for about 15 months
  (about 9 months resilient).
- **After the credits:** the business must cover US$340 to 550 a month. At the prices below that is
  **120 to 200 employees on Work HR + Payroll**, or about 40 to 65 Docs Business users, or about
  360 to 590 students on School Complete (US$340 to 550 is 241 to 390 JOD). Saving with a 1-year Compute Savings Plan (about 20% on
  containers) is worth it once production is stable. [E]
- **Advice [R]:** start production lean, add the second copies and standby database once the first
  5 paying customers are live. The cost and the margin both stay healthy: at 2 JOD (US$2.82) per
  employee, AWS takes under 5% of revenue once 100 companies of 50 are on board.

## 4. Proposed prices [R]

Yearly payment is the default. Monthly payment costs 20% more. Prices exclude 16% sales tax [U:
confirm with the accountant]. Plan keys already exist in Control (Work features payroll,
compensation, recruitment, performance, assets, branding; limits employees, users, storage,
students, staff, campuses), so these plans can be set up in Control without code changes.

### 4.1 Munaxa Work (per active employee per month)

| Plan | JOD | USD | Minimum a month | Includes |
| --- | --- | --- | --- | --- |
| **Attendance** | 1.0 | 1.41 | 25 JOD | People, geofenced phone punches, fingerprint connector, shifts and rotas, leave, claims, overtime, WFH, approvals, letters, employee app and portals |
| **HR + Payroll** (lead plan) | 2.0 | 2.82 | 49 JOD | Attendance + Jordan payroll (SSC, income tax, provident fund, 13th/14th), payslips, loans, bank transfer list, Excel reports, salary history |
| **Plus** | 3.0 | 4.23 | 99 JOD | HR + Payroll + recruitment, assets, custom branding, priority support |

Examples: 30 employees on HR + Payroll pay 60 JOD a month (above the 49 JOD minimum) = 720 JOD a
year; 100 employees pay 200 JOD a month = 2,400 JOD a year.

One-time services: set-up and data move from Excel 150 JOD (up to 100 employees) or 350 JOD (more);
fingerprint connector set-up 50 JOD per site; device supply at the seller's price plus a small margin.

Why this level: at 2 JOD Munaxa sits with greytHR and Zoho Payroll, above Dawam (which does not show
SSC or device support) and far under BambooHR. The 49 JOD minimum is about the same as Jisr's small-
company offer and Dawam's 100-employee band, so small companies are not scared away.

### 4.2 Munaxa Docs

| Plan | JOD | USD | Includes |
| --- | --- | --- | --- |
| **Team** | 49 a month flat | 69 | Up to 10 users, 100 GB, approvals, revisions, controlled copies with document number footer, DWG copies, audit |
| **Business** | 6 per user per month, minimum 15 users | 8.5 | 250 GB, everything in Team |
| **Enterprise** | 9 per user per month, minimum 50 users | 12.7 | Company sign-in (SSO), API, webhooks, e-signatures, audit stream, 1 TB |

Extra storage 10 JOD per 100 GB a month (AWS cost about US$2.5). Set-up and library design 250 to 750
JOD. Why: well under DocuWare (US$25) and M-Files (US$55), above plain SharePoint (US$5).

### 4.3 Munaxa School (per enrolled student per year; parents, teachers and drivers free)

| Plan | JOD | USD | Yearly minimum | Includes |
| --- | --- | --- | --- | --- |
| **Essentials** | 5 | 7 | 750 JOD (150 students) | Students, classes, attendance with absence alerts, grades, homework, messages, parent and teacher apps |
| **Complete** | 8 | 11.3 | 1,200 JOD | Essentials + bus tracking, driver app, Munaxa maps |

Bus tracking for Essentials: 60 JOD per bus a year. Example: a 400-student school on Complete pays
3,200 JOD a year. Why: inside EduSys's range (about 2.3 to 11.6 JOD per student a year), near SAMS's
model (per student, free parents, minimums), and cheaper than Fedena for schools under about 200
students.

### 4.4 Own server (on-premises) and bundles

- **Own-server yearly licence:** same price as cloud, minimum 1,500 JOD a year for Work or School and
  2,500 JOD a year for Docs (up to 25 users, then 60 JOD per user a year), plus installation 500 to
  750 JOD. Optional perpetual licence: 3 × the yearly price + 20% a year for updates and support.
  The customer pays its own servers, so Munaxa's AWS cost is zero. (General market: US$5,000-25,000
  upfront for 25 users.)
- **Bundles:** a second app at 15% off (for example, a school buys School + Work for its own staff).

### 4.5 Launch offers [R]

- **Founding customer** (first 10 customers of each app): 40% off the first year, price held for 2
  years, free set-up and data move. In return: yearly payment upfront, a written testimonial, logo on
  the website and one case study.
- **30-day free trial** on the cloud (Dawam also gives 30 days).
- **Switching offer:** free data move from Excel or another HR system's export.
- **Schools:** sign before 30 June 2027 for the September 2027 year, and bus tracking is free for the
  first year.

## 5. Who to sell to first [R]

| App | First customers | Why they buy |
| --- | --- | --- |
| Work | Jordan companies with 20 to 200 employees and several sites or field staff: contractors, security and cleaning companies, clinics and pharmacy chains, restaurant and retail chains, factories in industrial estates | Payroll with SSC and tax done right, fingerprint devices and phone punches in one place, employee app in Arabic |
| Docs | Engineering consultancies and contractors (DWG drawings), ISO 9001 certified companies (quality managers), hospitals' quality departments, factories | Controlled copies with document number and revision, approvals and audit, far cheaper than DocuWare/M-Files |
| School | Private schools with 150 to 1,000 students, especially those with buses, in Amman, Zarqa and Irbid | Parent app, absence alerts, live bus tracking; schools choose systems in spring for September |

Start in **Jordan**; MENA (Iraq, Gulf) only after 5 to 10 Jordanian references.

## 6. Channels [R]

1. **Founder-led direct sales** to a list of 150 named targets (50 per app): personal network,
   LinkedIn messages, short demo meetings, a 2-week guided trial.
2. **Partners on commission (15 to 20% of the first year):** accounting and audit offices (they run
   payroll for many SMEs), sellers and installers of ZKTeco fingerprint devices, ISO consultants for
   Docs, school suppliers and transport companies for School.
3. **Content:** weekly LinkedIn, Facebook and Instagram posts (product clips like the leave-request
   reel, payroll tips in Arabic: SSC rates, income tax brackets, end-of-service). Every post is shown
   to Tamer for approval first; no mobile numbers on posts.
4. **Search ads in Arabic and English** on buying words such as "برنامج رواتب", "برنامج دوام بصمة",
   "نظام أرشفة الوثائق", "برنامج إدارة مدارس", sent to one landing page per app with a demo booking.
5. **Events:** one Arabic webinar a month (for example "Payroll and SSC for 2027"), chamber of
   commerce and industry events, private schools' association meetings.
6. **Email** with the existing Work one-page PDFs (EN/AR); make the same for Docs and School.

## 7. 90-day plan [R]

| Days | Work | Outcome |
| --- | --- | --- |
| 1-30 (Jan 2027) | Finish LLC registration [O]; put production live (lean); public pricing page and three landing pages (AR/EN) on the website; demo company for each app; one-page PDFs for Docs and School; target list of 150; CRM set up (SendPulse is already connected); agree terms with 2 accountants and 1 device seller | Ready to invoice; 20 demos booked |
| 31-60 (Feb) | 20 to 30 demos; 5 to 8 founding customers start trials; 2 webinars; ads test 300 JOD; 2 posts a week | 5 to 8 trials running |
| 61-90 (Mar) | Convert trials to paid; first 2 case studies; raise ad spend only on what brought demos; school visits before budget season | 5+ paying Work customers, 1 to 2 Docs, 2 school letters of intent for September |

Measures to watch weekly: demos booked, trials started, trials paid, monthly recurring revenue,
cost per demo per channel, AWS bill.

## 8. Rough 90-day budget [R]

| Item | JOD |
| --- | --- |
| Ads (Google Search 400, Meta 200, LinkedIn 300) | 900 |
| Design and short videos (freelancer) | 300 |
| Events, printing, meetings | 250 |
| One fingerprint device for live demos | 300 |
| Tools (CRM free tier, domain, email) | 50 |
| Contingency | 200 |
| **Total** | **about 2,000 (US$2,800)** |

Plus AWS production US$340 to 550 a month (paid by credits first), Apple developer account US$99 a
year (needed so parents and employees can install the iPhone apps from the App Store) and Google Play
US$25 once. Partner commissions are paid out of revenue. A lean version (no paid ads, no device) is
about 800 JOD.

Revenue check: 5 Work customers of 50 employees on HR + Payroll at the founding price is about 300 JOD
a month, which already pays a lean AWS stack; at full price the same 5 pay 500 JOD a month.

## 9. Risks and open points

- **ZenHR** is the strong, known local brand; Munaxa must show its payroll is right to the fils (the
  accountant's payslips already match) and its price is public and lower.
- **Not yet a company [O]:** no contracts, invoices or e-invoicing until the LLC is registered.
- **iPhone apps** are not in the App Store yet (no Apple developer account), which matters most for
  School parents.
- **Payroll rules** should be confirmed by the accountant before selling payroll widely.
- **One person** does sales, support and product: keep the founding group small (10 per app).
- New marketing tools (for example a public SSC/salary calculator on the website) are ideas only and
  need Tamer's yes before anything is built.

## 10. Sources (all read 17-20 Dec 2026 unless a date is shown)

- Dawam HR https://hrdawam.com/en/
- ZenHR https://www.zenhr.com/en/zenhr-pricing
- Jisr https://www.jisr.net/en/pricing
- greytHR https://www.greythr.com/middle-east/pricing/
- Zoho Payroll UAE https://www.zoho.com/en-ae/payroll/pricing/
- NeuralHR comparison (updated 17 Dec 2026) https://neuralhr.ai/en/hr-software-pricing-comparison
- Bayzat https://www.capterra.com/p/166098/Bayzat/ and https://www.hr.software/reviews/bayzat
- BambooHR https://www.bamboohr.com/pricing/
- Menaitech https://menaitech.com/en/products/ and https://www.g2.com/products/menaitech/pricing
- ZKTeco device price https://cse.jo/zkteco-iface402-time-attendance-and-access-control-terminal
- Document management prices (Feb 2026) https://priceithere.com/document-management-software-prices/
- Qualio https://www.qualio.com/pricing
- Autodesk https://www.autodesk.com/products/forma-data-management/buy
- SAMS https://usesams.com/
- EduSys https://www.edusyserp.com/en-ae/school-management-software.html
- School software prices (2026) https://hackceleration.com/labs/best/school-management-software
- Classera https://lkwjd.com/classera-review ; Wazen https://wazen.sa/ar/new-schools
- Private school students (1 Feb 2026) https://almamlakatv.com/ar/news/189459
- Company registrations 2025 https://jordantimes.com/news/business/company-registrations-in-jordan-rise-35-in-early-2025
  (2,980 companies registered Jan-May 2025, 72.4% LLCs)
- Ad prices (2026) https://www.webtonic.io/blog/what-does-a-social-media-ad-cost-platform-by-platform-pricing-guide-2026
  (LinkedIn CPC US$2-10, Facebook US$0.70-1.10; no Jordan-specific figure found)
- AWS Pricing API, eu-central-1, 20 Dec 2026 (Fargate, ALB, RDS, public IPv4)

# Israeli invoicing inside monday.com

**Pitch:** Israeli businesses that run their sales or projects on monday.com still retype every deal into their invoicing system to bill the client. This app issues the invoice from the monday item itself, through the business's own Morning (Green Invoice), iCount or EZcount account, and writes the document number, Tax Authority allocation number, status and PDF back to the board.

Platform: a monday.com marketplace app (monday apps framework). Price: monthly per workspace.

## The problem

- Many Israeli service businesses (agencies, studios, consultants, event producers, contractors, clinics, training companies) use monday as their CRM or project board. Their invoicing lives in Morning, iCount or EZcount, which are licensed by the Israel Tax Authority to issue tax documents.
- Today the hand-off is manual: someone copies the client, amounts and line items from monday into the invoicing system, issues the document, then goes back to monday to mark it billed. Errors and forgotten invoices are common.
- Since 1 June 2026, B2B tax invoices above ₪5,000 before VAT need a Tax Authority allocation number, or the client can't deduct the input VAT (down from ₪10,000 before that). The invoicing systems obtain the number when they issue the document, so issuing through them matters more, and clients now ask for the number. ([Chamber of Commerce](https://www.chamber.org.il/serviceslobby/finance/1429/162557/), [gov.il service page](https://www.gov.il/he/service/request-assignment-number-for-tax-invoice))
- What exists today: one Israeli invoicing app on the monday marketplace with about 66 installs (per the original scan; reviewers please identify and verify it), community-built Morning apps on Make that a business can wire to monday by itself, and monday consultants who build this as a one-off custom project.

## The product

**MVP (first version):**

1. Connect a Morning, iCount or EZcount account with its API key (start with Morning only).
2. Map board columns to invoice fields: client, client tax ID, email, line items (from subitems or columns), amounts, VAT, document type (tax invoice, invoice-receipt, receipt, quote).
3. Issue a document from an item, either by a button or by a monday automation ("when status changes to Ready to bill, issue an invoice").
4. Write back: document number, allocation number when there is one, status, PDF link or file, and the client's payment status where the API exposes it.
5. Hebrew and English interface, RTL support, a preview before issuing, and a log of every document issued.

**Later:**

- Recurring invoices for retainers, credit notes, receipts when payment arrives.
- Payment links (Morning, iCount and EZcount all offer them) so the client can pay from the email.
- A dashboard on the board: billed vs. unbilled, overdue, VAT totals per month.
- Checking incoming supplier invoices for a valid allocation number before payment (a separate pain for buyers).
- The same engine for other platforms Israeli businesses use, such as HubSpot, Pipedrive, Airtable or ClickUp.

The app never certifies anything itself. The licensed invoicing system issues the document and gets the allocation number; the app only sends the data and records the result. That keeps the legal exposure low.

## Who buys it

- **Users:** Israeli businesses of roughly 3 to 100 people that already use monday daily and invoice in Morning, iCount or EZcount.
- **Buyers or influencers:** the owner or office manager, the bookkeeper, and the monday consultant who set up their boards.
- **Channels:** monday marketplace search (in Hebrew and English), Israeli monday consultants and implementers (offer them a referral or reseller cut), monday Facebook and WhatsApp groups in Hebrew, bookkeeping offices, and a listing or mention by the invoicing providers themselves.

## Pricing (to test)

| Plan | Price | Includes |
|---|---|---|
| Starter | about $15 a month | up to 30 documents a month, one invoicing account |
| Business | about $29 a month | up to 200 documents, automations, recurring invoices |
| Pro | about $49 a month | unlimited, several invoicing accounts, dashboard |

For comparison, paid monday marketplace apps start at a median of $12 and an average of about $24 a month ([2026 marketplace data study](https://dev.to/hassilvaui/2026-mondaycom-app-marketplace-data-study-real-install-counts-pricing-soc-2-analysis-across-4bgg)). New marketplace apps must bill through monday's own payment system, and monday takes a revenue share ([monetization docs](https://developer.monday.com/apps/docs/monetization), [terms FAQ](https://monday.com/l/uncategorized/marketplace-faqs)); the exact percentage wasn't found in the pages read, so reviewers should confirm it.

## Evidence

- **Marketplace:** 1,327 apps from 556 developers; median 168 installs per app; 40% of apps have under 100 installs; 21% have 1,000+. 205 partners earn over $75K a year (117 at $75K+, 61 at $300K+, 27 at $1M+). ([data study](https://dev.to/hassilvaui/2026-mondaycom-app-marketplace-data-study-real-install-counts-pricing-soc-2-analysis-across-4bgg), third-party)
- **Finance apps on monday are thin:** the finance category shows Xero, FreshBooks and QuickBooks connectors and generic invoice makers, mostly with hundreds of installs or fewer, and no Israeli invoicing provider ([apps-for-monday category list](https://apps-for-monday.com/categories/9/), third-party).
- **A solo Israeli marketplace developer:** the founder of Pioneera says he reached $30K a month in a few months with a portfolio of monday apps, the first built in two weeks. This is the founder's own claim, published by monday ([monday blog](https://monday.com/appdeveloper/blog/build-30k-saas-monday-marketplace/)).
- **Platform sizes:** monday says it has over 245K customers worldwide ([same page](https://monday.com/appdeveloper/blog/build-30k-saas-monday-marketplace/)). Morning says over 165,000 businesses use it, mostly small businesses and freelancers in Israel ([startupim profile](https://startupim.com/company/morning-by-green-invoice), company claim).
- **No-code alternative exists:** Morning has community-built apps on Make with document, client and expense modules ([Make listing](https://apps.make.com/green-invoice-y563os)); Zapier offers a "monday item → Yesh Invoice invoice" template ([Zapier](https://zapier.com/apps/monday/integrations/yesh-invoice/255696808/create-invoices-in-yesh-invoice-for-new-items-in-mondaycom-boards)). Morning's API has a sandbox ([Morning developers](https://developers.morning.co/api)).

## Market size: a rough first guess

Nobody publishes how many Israeli businesses use monday. These are assumptions for reviewers to attack, not findings.

| Step | Low | High | Assumption |
|---|---|---|---|
| monday customers worldwide | 245,000 | 245,000 | monday's own figure |
| Share in Israel | 2% | 4% | monday is Israeli and popular at home, but most customers are abroad |
| Israeli monday accounts | ~4,900 | ~9,800 | |
| Invoice local clients in Morning, iCount or EZcount | 30% | 50% | many tech firms bill abroad or use an ERP such as Priority |
| Would pay for invoicing from monday | 5% | 15% | others are fine with manual work, Make or a consultant |
| **Paying workspaces at maturity** | **~75** | **~735** | |
| **Monthly revenue at ~$25 average** | **~$1.9K** | **~$18K** | before monday's revenue share |

A likely outcome on these numbers is a few hundred dollars a month in the first months and $2K to $6K a month after one to two years. That's a good side income from a 2-6 week build, but not a large business unless it grows to other platforms or other Israeli compliance needs. A data point in the other direction: a job-postings scraper finds only 256 Israeli companies mentioning monday ([TheirStack](https://theirstack.com/en/technology/monday/il)), but that counts hiring companies, not small businesses, so it's a floor.

## Build plan (2-6 weeks)

1. **Week 1:** monday app skeleton (board view or item view plus an automation recipe), Morning sandbox, issue one invoice from one item.
2. **Week 2:** column mapping UI, write-back of number, allocation number, status and PDF, Hebrew and RTL.
3. **Weeks 3-4:** private pilot with 3-5 real businesses (a private app needs no marketplace review), fix the edge cases (VAT-exempt clients, foreign currency, line items, credit notes).
4. **Weeks 5-6:** submit to the marketplace with monday's billing, a Hebrew demo video, outreach to consultants. Add iCount and EZcount after Morning works.

## Risks and open questions

- **Market too small.** The whole case rests on the size of "Israeli, on monday, invoicing in these systems". This needs a real estimate.
- **Morning (or monday) builds it.** Morning already integrates with Shopify, Wix, WooCommerce and others. If it ships a monday integration, this app is mostly gone.
- **"Good enough" free alternatives.** Make or Zapier plus a community Morning app, or a consultant's one-time build, may satisfy most buyers.
- **API access.** Which Morning, iCount and EZcount plans include API access, do their terms allow a third-party app to resell access, and do the APIs return the allocation number?
- **Responsibility for mistakes.** A wrong amount on a tax invoice is a real problem for the customer. How to design previews, confirmations and terms so the app isn't blamed?
- **Marketplace economics.** monday's revenue share, review time, and how discoverable a niche Hebrew app is in marketplace search.
- **Sales effort.** The builder prefers not to do heavy sales. Can this grow through the marketplace and consultants alone?

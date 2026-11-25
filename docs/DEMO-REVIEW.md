# Website and owner review

Customer `/` and owner `/owner` use the same Laravel database. All local sample reports/products/prices are demonstrations. No real payment, email or shipment is created by the default demo. Native app work is paused.

1. Browse the catalogue without login. Check desktop and phone layouts, product search/sort, favourites and a piece's photo gallery.
2. Verify `GTSC-DEMO-1001` and `GTSC-DEMO-1002` as a guest. View/download the clearly marked sample PDF. Saving the report prompts sign-in; public viewing does not.
3. Use **Explore the sample account** and its displayed code. Complete a profile if prompted. Save a public report; it appears alongside `GTSC-DEMO-2001`. Saving twice must not duplicate it or change the registered owner.
4. Add a piece to the bag, try `DEMO10`, enter fictional delivery details and create an order. Check the server total. The displayed demo QR must say it cannot collect payment. Submit a fictional 12-digit reference; the order must remain awaiting verification.
5. Open `/owner` and **Explore the owner demo**. Add/edit a product, select up to five photos, choose a cover and publish. Reload the customer catalogue and confirm the photos/order. The owner's computer need not rebuild the website for this change.
6. Review the pending receipt. In production, only actual bank credit authorizes confirmation. Demo review uses fictional matching reference/amount and calls no bank. Advance a confirmed order through processing, packed, shipped, out for delivery and delivered. Dispatch needs a tracking number and HTTPS courier URL.
7. Create a report draft, preview its PDF and inspect fields/photo/QR before issuing. Issued fields lock. Revocation leaves a public warning and removes download access. Demo-issued PDFs retain their sample warning.
8. In **More**, manage categories and percent/fixed coupons. Inspect business settings: merchant UPI/payee, delivery charges, SMTP host/address, blank password field and live-email switch. Real secrets must be entered privately only when supplied.
9. On a production-like staging environment, check owner password + emailed code, five-minute expiry, five incorrect attempts, logout, customer/owner separation and legacy `/admin` redirection. Demo access must disappear outside local/testing.
10. On HTTPS, test web app installation in supported browsers. After static assets have loaded, disconnect and navigate: the reconnect page should appear. Private operations must require connectivity, and service worker caches must contain no account/API/report data.

Automated checks cover authentication, report visibility/downloads, customer data separation, saved reports, stock/pricing/idempotency, coupons, owner settings encryption, five-photo limits, report issuance, manual payment review, tracking, legacy imports and service-worker privacy boundaries. Actual SMTP delivery, merchant settlement, production MySQL concurrency, hosting/cron/restore and target-device installation still require staging checks.

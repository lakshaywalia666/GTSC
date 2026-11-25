# GTSC project transfer — start here

Prepared on 1 November 2026. This is a development-source archive, not a ready-to-upload hosting bundle.

Production is now live at `https://gtscshop.com`, with `/owner` for the owner studio. The original 416 reports and their files are preserved. Live email and the scheduler are configured; payments and delivery remain disabled pending owner settings. See `docs/HOSTINGER.md` and `artifacts/deployment-check/readiness.json` for deployment details.

## Current scope and progress

Website/web app only: customer storefront and a separate owner dashboard with the existing ivory/forest/gold design. Android and iPhone work is paused; platform source is retained for later. Do not build APKs or App Bundles for the current scope.

Implemented:

- Shared Flutter/Dart customer and owner web interfaces, Laravel/PHP API and database migrations.
- Public report verification/viewing/PDF download without login; signed-in customers can save reports without changing their registered ownership.
- Email-only customer OTP and profile; owner password plus a separate expiring email code. Local demo access is restricted to local/testing environments.
- Catalogue, search, favourites, shopping bag, checkout, stock reservations, private orders and delivery timelines.
- Owner product/category management, five product photos with a selectable cover, coupons/fixed vouchers, report drafts/PDF preview/issue/revocation and customer assignment.
- Direct merchant UPI amount/QR and submitted-reference review. A reference never automatically marks an order paid; the owner must check exact bank credit. Old orders keep their original payee.
- Owner settings for UPI/payee, delivery charges and Hostinger/Titan SMTP. Stored SMTP passwords are encrypted and are never returned to clients.
- Courier tracking number and HTTPS link entry, web app manifests/icons, static-only service-worker caching and an offline reconnect page.
- Legacy report import validation/commit command, launch preflight, web build and Hostinger packaging scripts.

Last completed checks before transfer: **45 PHP tests / 231 assertions, 8 Flutter tests, 4 web-cache tests, Flutter analysis with no issues, and both web release builds.** Browser review verified five-photo upload/cover selection, publishing to the customer store, gallery navigation and guest access/download of an explicitly marked sample report. A generated report PDF was visually inspected.

Nothing has been deployed to the live domain. No production database was contacted, no real payment collected and no shipment booked. Real email delivery has not been enabled/tested.

## What is in this ZIP

- Application source, migrations, seeders, tests, dependency lockfiles, assets, licences, build scripts and project instructions.
- Original `public_html/` website source and its original logo files, preserved for migration reference.
- Paused Android/iOS project source, without SDKs, signing material or build products.
- This handoff, the main `README.md`, `docs/HOSTINGER.md` and `docs/DEMO-REVIEW.md`.

Excluded: `.tools/`, dependency folders (`vendor`, package caches), compiled web/native outputs, old release archives, screenshots, editor caches, logs, sessions, local database, uploaded media/report files and machine-specific generated configuration.

**Private `.env`, `gtsc-private.php`, passwords, application keys and signing keys are intentionally excluded.** They remain unchanged on the original machine. The old PHP site will need its separately secured private configuration to connect to its original database. Do not put it into a public web folder or paste credentials into chat.

This archive starts a fresh local demo. It does not carry over the current machine's test accounts, orders, owner settings, uploaded photos or manually created demonstration records. A future transfer of a real database/private files must preserve their matching `APP_KEY`; generating a new key would prevent existing encrypted settings from being decrypted.

## Set up on another Windows machine

Extract the ZIP to a normal project folder. All tools/caches/outputs for this project must stay inside that extracted folder. Read `AGENTS.md` before continuing development.

The excluded toolchain must be installed again. Last tested versions were **PHP 8.4.27, Composer 2.11.1, Flutter 3.47.9 / Dart 3.13.7**. Use matching compatible versions first. PHP needs cURL, OpenSSL, mbstring, fileinfo, GD, DOM/XML, intl, zip, PDO SQLite/SQLite3 locally and PDO MySQL for hosting. Node.js on PATH is needed for the four service-worker tests. Python is optional for regenerating icons/PDF fixtures; the source icons and sample PDFs are already included.

Existing PowerShell helpers expect this local layout:

```text
.tools/php/php.exe
.tools/php/php.ini
.tools/composer.phar
.tools/flutter/bin/flutter.bat
```

Java and Android SDK are unnecessary for the current web-only builds. Configure PHP's temporary/upload directory inside this project's `.tools/tmp`; allow 8 MB uploads / 16 MB POST requests. `tools/env.ps1` redirects normal project caches and temporary files into `.tools/`. It does not download the missing toolchain.

For a **fresh local extraction only**, from the extracted project root:

```powershell
. .\tools\env.ps1
Set-Location backend
Copy-Item .env.example .env
New-Item -ItemType File -Path database\database.sqlite | Out-Null
Add-Content .env "`nGTSC_DEMO=true`nGTSC_EMAIL_LIVE=false`nGTSC_PAYMENT_DRIVER=manual_upi"
php ..\.tools\composer.phar install --no-interaction
php artisan key:generate
php artisan migrate --seed
New-Item -ItemType Directory -Path storage\app\private\demo -Force | Out-Null
Copy-Item ..\customer_app\assets\demo\GTSC-DEMO-*.pdf storage\app\private\demo\
Set-Location ..\customer_app
flutter pub get
Set-Location ..
.\tools\test.ps1
.\tools\build-webapp.ps1
.\tools\preview.ps1
```

Open `http://127.0.0.1:8000/` for customers and `http://127.0.0.1:8000/owner` for the owner. `tools/app-preview.ps1` is the port-8001 alternative. Set `APP_URL` in the private backend `.env` to the actual preview URL if the port/host changes, so generated report QR links point to the right place.

Use the sample-account/demo buttons, not a real mailbox. Try public report `GTSC-DEMO-1001`. Demo payment QRs must remain non-payable. Do not use `migrate:fresh`, demo seeding or these local settings on production.

## What remains before live launch

1. Claim the real business mailbox, privately configure it, verify domain mail records and test actual customer/owner OTP delivery. Confirm its current sending quota. Default app allowance is 90 sends per rolling 24 hours, with up to five places reserved for owner sign-in.
2. Obtain the merchant UPI ID and bank-registered payee name. Configure them in owner settings, verify the QR amount/payee and exercise the manual bank-credit review using the real operating process. No gateway is selected; Razorpay is not part of this launch.
3. Supply real products, five-photo galleries as appropriate, descriptions, stock, prices, tax treatment, business/support details and approved privacy/shipping/returns policies. Decide the operating processes for account recovery/deletion, payment exceptions, returns and refunds.
4. Obtain the old report/database export and original certificate files. Back up, dry-run the import and compare report counts, exact numbers/dates, certificate files and old printed QR URLs. No production report import has been performed.
5. Deploy to Hostinger staging with HTTPS, PHP 8.4, MySQL, private storage and cron. Verify the separate application/public-folder layout, owner sign-in and production preflight. Test concurrent last-item checkout, backup restoration and actual hosting limits.
6. Complete desktop/phone browser QA: installation, updates, reconnect behaviour, camera/QR permissions, logout/expiry, PDF downloads and accessibility. Static assets are cached; account/report/payment operations require connectivity. Phone installation and physical-device flows remain unverified.
7. Review staging with the client, then perform an explicit backed-up live cutover. Do not overwrite the existing live website while preparing this transfer.

Automatic courier booking, automatic bank-payment reconciliation, automatic refunds, push notifications and native app releases are outside the current implemented web workflow. Delivery currently uses owner-entered tracking links, and payment confirmation remains a manual bank check.

To prepare the hosting bundle after setup/build, use `tools/package-webapp.ps1`; it creates a separate archive under `artifacts/`. Follow `docs/HOSTINGER.md` for server configuration and `docs/DEMO-REVIEW.md` for review steps. Recheck that archive on staging before cutover.

## Resume development

Keep the current visual design. Finish the staging/external-service checks above before adding features. Keep all future files inside this project folder, preserve the original legacy source, and never include real credentials in web/client assets or commits. The last task before this transfer was stopped at the user's request; only the transfer packaging work has now resumed.

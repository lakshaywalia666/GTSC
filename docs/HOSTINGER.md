# GTSC website deployment

The website is live at `https://gtscshop.com` as of 1 November 2026; the owner portal is `/owner`. All 416 original reports and 828 image references were verified and preserved, with the original table unchanged. Native apps remain paused. Live OTP email and the once-per-minute scheduler are configured. Payments and delivery remain disabled until the owner configures them in Business settings.

The current private app is `/home/u769943893/domains/gtscshop.com/gtsc-release-20261101/gtsc-app`, with its `.public-path` pointing to the physical domain `public_html`. The original public root is retained as `gtsc-original-live-20261101`; the private legacy copy is `gtsc-legacy-20261101`. Full backups are under the private domain `gtsc-backups/`, including `20261101-094302` and the pre-cutover `20261101-110811`, with verified local copies in `.tools/backups/gtsc/`. Keep the existing application key and private configuration stable during upgrades.

## Server layout

Use PHP 8.4 for both web and CLI, MySQL, Composer/SSH and a once-per-minute cron. Required PHP extensions include cURL, OpenSSL, mbstring, fileinfo, PDO MySQL, GD, DOM/XML, zip and intl. Confirm these capabilities in the actual Hostinger account before uploading. Use PHP upload limits of at least 8 MB per file / 16 MB per request, writable private temporary storage and a practical memory allowance for PDF generation.

Keep the application, `.env`, vendor, logs and private certificates outside the served folder. The preferred document root is Laravel's `public/`. If hPanel fixes the public root at `public_html`, use this layout:

```text
domain-home/
  gtsc-app/       # app, bootstrap, config, database, resources, routes, storage, vendor, artisan, .env
  public_html/   # only the contents of backend/public
```

The prepared release includes a `public_html/index.php` for this sibling layout. It also sets Laravel's public path to the real public directory. Do not upload this repository, `.tools/`, original credentials, SQLite demo data or the old maker PHP scripts into the public directory. A physical old PHP file can bypass Laravel routing and its owner authentication.

## Prepare a new staging database

1. Build and test locally: `tools/test.ps1`, then `tools/build-webapp.ps1`, then `tools/package-webapp.ps1`. Upload/extract the resulting archive into a staging domain first.
2. Create a dedicated MySQL database/user. Copy the supplied `.env.production.example` to `gtsc-app/.env` and enter credentials privately. Use `APP_ENV=production`, `APP_DEBUG=false`, `GTSC_DEMO=false`, HTTPS `APP_URL`, `SESSION_SECURE_COOKIE=true` and `SESSION_ENCRYPT=true`.
3. In `gtsc-app`, run `php artisan key:generate --force`, `php artisan package:discover --ansi` and `php artisan migrate --force`. Never run `migrate:fresh` or demo seeding in production. Back up `APP_KEY` securely: it encrypts SMTP settings and must remain stable across upgrades.
4. Run `php artisan gtsc:owner owner@company-domain` and enter a strong unique password at its hidden prompt. Run `php artisan gtsc:email-setup` to configure the initial SMTP mailbox privately. This solves the initial owner-login dependency on email; it does not send a test message.
5. Give PHP write access to `storage/` and `bootstrap/cache/`, not the entire application. Keep private certificates under `storage/app/private/`. Do not create a public symlink to that private directory. Run `php artisan optimize` after configuration.
6. Add a cron entry running `php /absolute/path/gtsc-app/artisan schedule:run` every minute. Check execution: unpaid stock reservations, old login challenges and mailbox quota entries need the scheduler. Configure database/private-file backups and test restoration.
7. Serve `/`, `/owner`, `/api/v1`, `/customer/`, `/owner-client/`, `gtsc-sw.js` and the offline assets from the same HTTPS origin. The owner logs into `/owner`; production `/admin` redirects there. Upload all generated public assets together. Do not replace only one client directory.

Keep default FastCGI/LiteSpeed/CDN page caching disabled for `/api/*`, `/owner`, report endpoints and HTML entry points. API responses explicitly use `Cache-Control: no-store, private`. The service worker caches only compiled static files and a reconnect page; it never caches customer records, reports, uploaded media or payment data. Do not add broader hosting cache rules that override these boundaries. HTTPS is required for secure cookies, camera access and web app installation.

## Email and UPI

Create the Hostinger mailbox first, then configure SMTP using hPanel's actual settings. Hostinger Email generally uses `smtp.hostinger.com:465` with implicit TLS; Titan uses `smtp.titan.email:465`. Authenticate the sending domain and verify SPF/DKIM/DMARC in the actual account. The owner can subsequently change mailbox settings from **More → Business settings** after confirming their password. No secret is placed in compiled Dart/JavaScript.

The hosting free trial mailbox currently has a small rolling sending allowance. The app defaults to 90 messages per rolling 24 hours and reserves up to five of those places for owner sign-in. Confirm the mailbox plan's current limit; increase it only when the provider allows it. Failed send attempts also consume the app allowance conservatively. Test email delivery to multiple external inboxes before enabling customer access. An exhausted mailbox can stop new sign-ins; existing sessions remain subject to expiry. Upgrade transactional email capacity as usage grows.

In owner settings, enter the bank-registered merchant UPI ID and exact payee name, review them against the bank account and enable payments. Never enter a UPI PIN in this application. A payment QR includes the amount calculated by the server. Existing orders keep the original payee even if settings change. A reference submitted by a customer means **awaiting verification**. The owner must check actual bank credit, exact amount and matching reference before confirming. Screenshots are not proof of payment. Late credits are retained for manual exception handling; automatic refunds are not implemented.

Delivery uses owner-entered tracking numbers and HTTPS courier links. Enable delivery only when actual fulfilment rules, charges and courier acceptance are ready.

## Existing reports and rollback

Export the old `reports` table with its complete original file fields as JSON or JSONL. Place it privately at `storage/app/private/imports/reports.json`. Run:

```text
php artisan gtsc:import-legacy reports.json
php artisan gtsc:import-legacy reports.json --commit
```

The first command validates without importing. The second skips matching records, refuses conflicting records, keeps report numbers/leading zeroes, and preserves supplied original image/PDF bytes. No account ownership is inferred. Large exports should use JSONL. An export containing external file paths rather than embedded file data needs an explicitly reviewed mapping before import; the importer does not fetch arbitrary URLs.

Compare counts, report fields, dates and certificate hashes against the original database. Test old printed QR URLs `/?id=...` and `/get_report.php?id=...`, including slash-containing IDs, unknown reports and revoked reports. Missing original PDFs/images must be investigated rather than silently reconstructed as historical certificates.

The live compatibility routes serve the original maker privately and synchronize its writes with the new register in one transaction. Owner revocations also update the original report status. Do not expose physical legacy PHP scripts or operate independent production registers. Back up before subsequent upgrades and retain the previous public root/database for rollback. The supplied original `public_html/` and `gtsc-private.php` remain untouched locally.

## Release checks

Run `php artisan gtsc:preflight` on staging. It is read-only and must pass before cutover. Also verify real email/owner two-step sign-in, browser logout/expiry, simultaneous last-item checkout on MySQL, exact bank-credit review, expired/late orders, courier links, report PDFs and old QR comparisons, backup restoration, cron and HTTPS headers. Test desktop and phone browsers and installation on target devices. Local tests do not establish hosting capacity; measure with realistic staging traffic.

Supply real products/photos/stock, final prices and applicable tax handling, business/support contact details and approved privacy/shipping/returns terms. Account recovery, contact linking/deletion processes and any required compliance review must be settled before launch. Publishing changes to the domain is a separate cutover after staging review.

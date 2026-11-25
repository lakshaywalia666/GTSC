# GTSC web app

One responsive customer website and a separate owner dashboard, backed by the same database. Native Android/iPhone development is paused. The existing ivory, forest and gold design is retained.

## Local review

```powershell
.\tools\preview.ps1
```

- Customer: `http://127.0.0.1:8000/`
- Owner: `http://127.0.0.1:8000/owner`

The owner can use an internet-connected computer browser after deployment. Publishing a product or changing business settings saves it to the server immediately; customers receive it on their next load/refresh. No software build or computer-to-server file upload is needed for routine business changes. The owner's computer does not need to remain on.

The local demo uses sample products and reports. Its UPI QR is deliberately non-payable, and its temporary email code appears on screen. The production website is live at `https://gtscshop.com` with live email enabled by the owner. All 416 original reports and 828 image references were verified and preserved. Original source files remain in `public_html/`; production backups and credentials stay private.

## Included

- Public report verification, viewing and available PDF downloads without login. Try `GTSC-DEMO-1001` or `GTSC-DEMO-1002`.
- Email OTP customer sign-in, profile, saved reports, catalogue/search, favourites, bag, checkout and private order history. Saving a report requires login and never changes its registered owner.
- Owner product/category management, five photo slots with a selectable cover, coupons/fixed vouchers, stock, report drafts, PDF preview/issue/revocation and customer report assignment.
- Direct merchant UPI: server-calculated amount, order-specific QR/payee snapshot, reference submission and separate owner bank-credit review. A customer reference alone never marks an order paid.
- Delivery status, tracking number and HTTPS courier link. Shipment booking and refunds are manual operations.
- Owner settings for merchant UPI, delivery charges and Hostinger/Titan email. SMTP passwords are encrypted server-side and never returned to the browser. Production setting changes require the owner's password.
- Production owner password plus a separate, expiring email code. Browser sessions use HttpOnly cookies; customer OTP cannot grant owner access. Demo access is restricted to local/testing environments.
- Installable web app metadata/icons and a service worker. Supported browsers offer installation over HTTPS. Only bundled static files are cached; account data, reports, uploaded photographs, OTPs and payments require an internet connection. Offline navigation shows a reconnect page.

Customer and owner sign-in are separate. The local **Explore the owner demo** button is for review only. Use **Account → Sign in → Explore the sample account** for the customer sample. Bags and favourites currently remain in each browser.

## Stack and commands

| Layer | Technology |
| --- | --- |
| Customer and owner interface | Flutter / Dart, compiled for the web |
| Server and APIs | PHP 8.4, Laravel 13, Sanctum |
| Database | SQLite locally; MySQL for hosting |
| Certificates and QR | Dompdf and PHP QRCode |
| Web installation | HTML, CSS, JavaScript, manifests/service worker |

```powershell
.\tools\test.ps1           # PHP tests, Flutter analysis and Flutter tests
.\tools\build-webapp.ps1   # Customer + owner web builds and installation assets
```

Builds go to `backend/public/customer/` and `backend/public/owner-client/`. Web requests use the same origin's `/api/v1`. A root `gtsc-sw.js` worker is generated after both builds. Native build scripts are retained for the paused phase; do not run them for the current website release.

| Folder | Contents |
| --- | --- |
| `backend/` | Laravel API, owner functions, migrations and tests |
| `customer_app/` | Shared customer/owner Flutter web source |
| `public_html/` | Preserved original website |
| `tools/` | Environment, preview, tests, web builds and release preparation |
| `.tools/` | Project-local tools, dependencies, caches and temporary files |
| `artifacts/` | Review screenshots, PDFs and deployment packages |
| `docs/` | Hosting and review instructions |

All project outputs stay inside this folder. Dot-source `tools/env.ps1` before PHP, Composer or Flutter commands. No global PATH changes are required.

## Hosting and launch

Deploy the web app to HTTPS hosting with PHP 8.4, required extensions, MySQL, SSH/Composer access and cron. Hostinger deployment instructions are in [docs/HOSTINGER.md](docs/HOSTINGER.md). The i5 Windows machine remains a development/review computer; the production server runs the website independently.

The production report register has been imported without deleting or replacing the original table. Live owner email sign-in and the scheduled maintenance job are configured. Payments and delivery are deliberately disabled until the owner enters the merchant UPI/payee and delivery settings in the dashboard. The owner still needs to add the actual catalogue, stock and business/policy details. Bank reconciliation, courier operation, external inbox delivery and physical-phone installation need their corresponding real-service/device checks. See [docs/HOSTINGER.md](docs/HOSTINGER.md).

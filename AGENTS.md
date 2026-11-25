# Project working instructions

- Current scope is website/web app only: customer site and owner portal, keeping the existing visual design. Android and iPhone app work is paused at the user's request. Do not run APK/App Bundle builds until the user resumes that work. The shared Flutter source remains the web UI codebase.

- Keep this project's source, downloads, tools, caches, temporary files, screenshots and build outputs inside this project folder. Do not create another tool folder at a drive root or use global package caches for this work.
- Before running PHP, Composer, Dart, Flutter, Android or Gradle commands in PowerShell, dot-source `tools/env.ps1`. The portable toolchain is in `.tools/`; outputs belong in `artifacts/` or the relevant app's `build/` folder.
- Preserve the supplied `public_html/` legacy site and `gtsc-private.php`. The replacement is live at `gtscshop.com` as of 1 November 2026. Production upgrades require backups and comparison of existing report numbers. The original 416 reports and their files remain preserved; never run destructive migration or demo seeding on production.
- The current review uses non-payable UPI demo QRs and sample data. Never collect real payments or book shipments during demo testing. Real email OTP is allowed only after the owner supplies a mailbox and explicitly enables live email. Never imply that demo reports are issued certificates.
- Maintain separate customer and owner Android apps. Owner API access requires both the owner role and an owner-scoped token; public customer OTP never grants owner privileges.
- Direct merchant UPI is the selected payment method. Submission of a reference never marks an order paid; an owner must verify the exact bank credit. Existing order QRs retain their original payee when settings change.
- Product galleries support five photos, including a selectable cover, with the same gallery available in the customer app and website.
- Never put database credentials, payment secrets, SMS keys, owner passwords or signing keys in mobile/web client assets or source-control commits.
- Customer and owner clients must share the Laravel API in API-backed mode. Offline Flutter demo state is intentionally separate from the website demo database.
- Report verification, viewing and available PDF downloads must work without login on both the customer app and website. Saving a public report to a customer's collection requires login, is immediate and idempotent, and must not change its registered owner.
- Use `tools/test.ps1` for relevant backend and Flutter verification. Document external-service and physical-device checks that remain unverified.

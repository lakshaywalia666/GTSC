<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
  <meta name="theme-color" content="#153d35">
  <meta name="description" content="Discover GTSC gemstones, keep your reports close, and follow every order. Gem Testing and Sales Center.">
  <title>GTSC — Naturally extraordinary</title>
  <link rel="icon" href="/favicon.svg" type="image/svg+xml">
  <link rel="stylesheet" href="/assets/store.css">
  <script type="module" src="/assets/store.js"></script>
</head>
<body data-demo="{{ $demo ? 'true' : 'false' }}">
  <a class="skip-link" href="#main">Skip to content</a>
  <div class="announcement"><span>GEM TESTING & SALES CENTER</span><span>Extraordinary things. A little closer.</span><span>INDIA &nbsp; / &nbsp; INR ₹</span></div>
  <header class="header wrap">
    <a href="#home" class="brand" aria-label="GTSC home"><svg viewBox="0 0 40 40" fill="none" aria-hidden="true"><path d="M11 5h18l8 12-17 20L3 17 11 5Z" stroke="currentColor" stroke-width="1.4"/><path d="m11 5 4 12 5 20 5-20 4-12M3 17h34M15 17l5-12 5 12" stroke="currentColor"/></svg><span>GTSC<small>GEMS & MORE</small></span></a>
    <nav class="desktop-nav" aria-label="Main navigation"><a href="#shop">The collection</a><a href="#standard">Our standard</a><a href="#reports">My reports</a></nav>
    <div class="header-actions"><button class="verify-header" data-action="verify">Verify a report <span>↗</span></button><button class="icon-button" data-action="search" aria-label="Search collection" data-icon="search"></button><button class="icon-button" data-action="account" aria-label="Your account" data-icon="user"></button><button class="icon-button bag" data-action="cart" aria-label="Shopping bag"><span data-icon="bag"></span><span id="bag-count" class="bag-count" hidden>0</span></button></div>
  </header>
  <main id="main" tabindex="-1"></main>
  <footer class="footer"><div class="wrap footer-inner"><div><a class="footer-brand" href="#home">GTSC<span>Every stone has a story.</span></a><p>Gem Testing and Sales Center</p></div><div class="footer-links"><button data-action="verify">Verify a report ↗</button><a href="#reports">My reports</a><a href="#orders">Track an order</a><button data-action="help">Help & policies</button><a href="/admin">Owner studio</a></div><div class="footer-note">Thoughtfully selected.<br>Individually considered.<small>© {{ date('Y') }} GTSC · gtscshop.com</small></div></div>@if($demo)<div class="demo-note">LOCAL PREVIEW · Sample collection and prices · Demo orders collect no money</div>@endif</footer>
  <nav class="mobile-nav" aria-label="Mobile navigation"><a href="#home"><span data-icon="home"></span>Discover</a><a href="#shop"><span data-icon="grid"></span>Shop</a><a href="#reports"><span data-icon="report"></span>Reports</a><a href="#orders"><span data-icon="box"></span>Orders</a><a href="#account"><span data-icon="user"></span>Account</a></nav>
  <dialog id="modal" aria-labelledby="modal-title"><button class="close-modal icon-button" aria-label="Close dialog" data-action="close" data-icon="close"></button><div id="modal-content"></div></dialog>
  <div id="toast" role="status" aria-live="polite"></div>
</body></html>

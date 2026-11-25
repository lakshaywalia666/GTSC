{{flutter_js}}
{{flutter_build_config}}

// The root GTSC worker handles static caching without blocking app startup.
if ('serviceWorker' in navigator && window.isSecureContext) {
  navigator.serviceWorker.register('/gtsc-sw.js', {scope: '/', updateViaCache: 'none'}).then(registration => {
    document.documentElement.dataset.pwaStatus = 'registered';
    registration.update().catch(() => {});
  }).catch(() => {
    document.documentElement.dataset.pwaStatus = 'unavailable';
  });
}

_flutter.loader.load({
  config: {
    canvasKitBaseUrl: '/customer/canvaskit/',
  },
});

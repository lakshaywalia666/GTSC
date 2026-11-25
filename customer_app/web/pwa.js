// Installation support stays outside the app's visual interface.
if ('serviceWorker' in navigator && window.isSecureContext) {
  window.addEventListener('load', () => {
    navigator.serviceWorker.register('/gtsc-sw.js', {scope: '/', updateViaCache: 'none'}).then(registration => {
      document.documentElement.dataset.pwaStatus = 'registered';
      registration.update().catch(() => {});
    }).catch(() => {
      document.documentElement.dataset.pwaStatus = 'unavailable';
    });
  });
}

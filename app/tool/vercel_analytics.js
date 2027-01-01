
// Counts visits with Vercel Web Analytics: the page only, never the query or the hash.
// vercel_build.sh adds this to loading.js. It waits for the app's first picture because
// loading.js takes any script that fails before that, such as a blocked one, for a broken app.
window.addEventListener('flutter-first-frame', () => {
  window.va = function () { (window.vaq = window.vaq || []).push(arguments); };
  window.va('beforeSend', (event) => {
    const { origin, pathname } = new URL(event.url);
    return { ...event, url: origin + pathname };
  });
  const script = document.createElement('script');
  script.defer = true;
  script.src = '/_vercel/insights/script.js';
  document.head.append(script);
}, { once: true });

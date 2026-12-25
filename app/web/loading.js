// Runs the screen in index.html that shows until the app's first picture, and says
// so when the app cannot start. A separate file, because the security headers
// refuse scripts written inside the page.
(function () {
  const screen = document.getElementById('loading');
  const [spinner, status, retry, detail] = ['i', 'p', 'button', 'small'].map((tag) => screen.querySelector(tag));
  // The same rule as the app before a language is chosen: French, unless the phone is in English.
  let language = navigator.language;
  try {
    language = JSON.parse(localStorage.getItem('flutter.locale')) ?? language;
  } catch {
    // The browser blocks storage. The phone's language will do.
  }
  const words = language.startsWith('en')
    ? { loading: 'Loading…', slow: 'Your connection is slow. Still loading…', failed: 'The app could not open.', retry: 'Try again' }
    : { loading: 'Chargement…', slow: 'Ta connexion est lente. Ça charge encore…', failed: 'L’app n’a pas pu s’ouvrir.', retry: 'Réessayer' };
  status.textContent = words.loading;
  retry.textContent = words.retry;
  retry.addEventListener('click', () => location.reload());

  const timers = [
    setTimeout(() => { status.textContent = words.slow; }, 8000),
    setTimeout(() => { retry.hidden = false; }, 45000),
  ];

  function failed(reason) {
    timers.forEach(clearTimeout);
    spinner.hidden = true;
    status.textContent = words.failed;
    retry.hidden = false;
    detail.hidden = false;
    detail.textContent = String(reason).slice(0, 200);
  }
  function onError(event) {
    // Files that are not scripts, such as the icon, can fail without stopping the app.
    if (event.target instanceof HTMLScriptElement) failed(event.target.src);
    else if (event.message) failed(event.message);
  }
  function onRejection(event) { failed(event.reason); }
  window.addEventListener('error', onError, true);
  window.addEventListener('unhandledrejection', onRejection);

  window.addEventListener('flutter-first-frame', () => {
    timers.forEach(clearTimeout);
    window.removeEventListener('error', onError, true);
    window.removeEventListener('unhandledrejection', onRejection);
    screen.remove();
  }, { once: true });
})();

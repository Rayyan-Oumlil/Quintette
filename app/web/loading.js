// Runs the screen in index.html that shows until the app's first picture: the welcome for
// visitors, a plain wait for the rest. Says so when the app cannot start. A separate file,
// because the security headers refuse scripts written inside the page.
(function () {
  const screen = document.getElementById('loading');
  const [title, pitch, spinner, status, retry, detail] =
    ['h1', '.pitch', 'i', 'span', 'button', 'small'].map((part) => screen.querySelector(part));
  // The same rule as the app before a language is chosen: French, unless the phone is in English.
  let language = navigator.language;
  // Someone signed in goes to their week, not to the welcome.
  let visitor = screen.dataset.site === 'app';
  try {
    language = JSON.parse(localStorage.getItem('flutter.locale')) ?? language;
    if (Object.keys(localStorage).some((key) => /sb-.*-auth-token$/.test(key))) visitor = false;
  } catch {
    // The browser blocks storage. The phone's language will do.
  }
  const words = language.startsWith('en')
    ? { title: 'There’s a seat for you.', pitch: 'A small group, a time, a place.',
        rest: ' Sign-ups are not open yet, but you can try the app with invented people.',
        loading: 'Loading…', slow: 'Your connection is slow. Still loading…', failed: 'The app could not open.', retry: 'Try again' }
    : { title: 'Une place t’attend.', pitch: 'Un petit groupe, une heure, un lieu.',
        rest: ' Les inscriptions ne sont pas encore ouvertes, mais tu peux essayer l’app avec des personnes inventées.',
        loading: 'Chargement…', slow: 'Ta connexion est lente. Ça charge encore…', failed: 'L’app n’a pas pu s’ouvrir.', retry: 'Réessayer' };
  if (visitor) {
    screen.classList.add('welcome');
    title.textContent = words.title;
    // While sign-ups are closed the app says more here. That text is laid out unseen, so the
    // title is already where the app will put it. Remove it when sign-ups open.
    const rest = document.createElement('span');
    rest.textContent = words.rest;
    pitch.replaceChildren(words.pitch, rest);
  }
  status.textContent = words.loading;
  retry.textContent = words.retry;
  retry.addEventListener('click', () => location.reload());
  screen.classList.add('ready');

  const timers = [
    setTimeout(() => { status.textContent = words.slow; }, 8000),
    setTimeout(() => { retry.hidden = false; }, 45000),
  ];

  function failed(reason) {
    timers.forEach(clearTimeout);
    screen.classList.remove('welcome');
    title.textContent = 'Quintette';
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

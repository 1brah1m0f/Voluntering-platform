// Google sign-in of the Android app ends here, because Supabase only returns to the site's own
// address. The page hands the answer to the app. The code in it is useless to anyone else: only the
// app that started the sign-in holds the other half (PKCE).
(function () {
  var given = new URLSearchParams(location.search);
  var kept = new URLSearchParams();
  ['code', 'error', 'error_code', 'error_description'].forEach(function (name) {
    if (given.has(name)) kept.set(name, given.get(name));
  });
  var link = 'com.openlyapply.app://login' + (kept.toString() ? '?' + kept : '');
  document.getElementById('open').href = link;
  // Nothing of it stays in the browser's history.
  history.replaceState(null, '', location.pathname);
  location.href = link;
})();

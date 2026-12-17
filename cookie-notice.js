// Cookie notice: this site doesn't use cookies, this just tells people so.
// Pressing OK saves one small note in the browser (not a cookie) so it doesn't show again.
(function () {
  var KEY = 'dodo_cookie_notice_ok';
  try { if (localStorage.getItem(KEY)) return; } catch (e) {}

  var bar = document.createElement('div');
  bar.className = 'cookie-notice';
  bar.setAttribute('role', 'region');
  bar.setAttribute('aria-label', 'Cookie notice');
  bar.innerHTML =
    '<p>🍪 <b>No cookies here.</b> this site doesn\'t use cookies or ads, just an anonymous visit counter. ' +
    '<a href="privacy.html">Privacy Policy</a></p>' +
    '<button type="button" class="btn btn-small">OK</button>';

  bar.querySelector('button').addEventListener('click', function () {
    try { localStorage.setItem(KEY, '1'); } catch (e) {}
    bar.classList.add('hide');
    setTimeout(function () { bar.remove(); }, 300);
  });

  document.body.appendChild(bar);
  requestAnimationFrame(function () { bar.classList.add('show'); });
})();

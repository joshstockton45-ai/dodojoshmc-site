// Download counter for the scripts page.
// Shows "⬇ 12 downloads" next to each Download button and adds 1 when it's clicked.
// The counts live in a Cloudflare Worker (see cloudflare-worker/download-counter-worker.js).

(function () {
  var API = 'https://dodo-downloads.dodojosh.workers.dev';
  var MIN_SHOW = 0;                     // 0 = always show the number, starting at "0 downloads"


  var links = document.querySelectorAll('.sc-buttons a[href^="downloads/"]');
  var byName = {};

  links.forEach(function (a) {
    var name = a.getAttribute('href').replace('downloads/', '').replace(/\.(gsc|zip)$/, '');
    var tag = document.createElement('span');
    tag.className = 'dl-count';
    a.parentNode.appendChild(tag);
    byName[name] = { tag: tag, n: 0 };

    a.addEventListener('click', function () {
      byName[name].n += 1;
      show(name);
      fetch(API + '/hit?s=' + encodeURIComponent(name), { method: 'POST', keepalive: true }).catch(function () {});
    });
  });

  function show(name) {
    var item = byName[name];
    if (!item) return;
    if (item.n < MIN_SHOW) { item.tag.textContent = ''; return; }
    item.tag.textContent = '⬇ ' + item.n.toLocaleString() + (item.n === 1 ? ' download' : ' downloads');
  }

  fetch(API + '/counts')
    .then(function (r) { return r.json(); })
    .then(function (data) {
      Object.keys(byName).forEach(function (name) {
        byName[name].n = Math.max(byName[name].n, data[name] || 0);
        show(name);
      });
    })
    .catch(function () {});
})();

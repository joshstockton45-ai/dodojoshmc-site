// Speed: when you hover a link (or press on it on a phone) the browser starts
// loading that page early, so it opens almost instantly when you click.
// Only works in Chrome / Edge, other browsers just ignore it. Only for pages on this site.
(function () {
  if (!HTMLScriptElement.supports || !HTMLScriptElement.supports('speculationrules')) return;
  var s = document.createElement('script');
  s.type = 'speculationrules';
  s.textContent = JSON.stringify({
    prefetch: [{
      where: { and: [
        { href_matches: '/*' },
        { not: { href_matches: '/downloads/*' } },
        { not: { selector_matches: '[target=_blank]' } }
      ] },
      eagerness: 'moderate'
    }]
  });
  document.head.appendChild(s);
})();

// Site search (box in the middle of the top bar, or at the top of the ☰ menu on phones).
// No index file to keep up to date: the first time you click the box it quietly loads
// every page in the menu, then searches page titles, headings, error fixes, scripts and maps.
// Press / anywhere to jump to it. Up/down arrows + Enter to pick, Esc to close.
(function () {
  var links = document.querySelector('.nav .nav-links');
  if (!links || !window.fetch || !window.DOMParser) return;

  function el(tag, cls, text) { var e = document.createElement(tag); if (cls) e.className = cls; if (text) e.textContent = text; return e; }
  function file(href) { return (href || '').split('#')[0].split('?')[0].split('/').pop() || 'index.html'; }
  function clean(s) { return (s || '').replace(/\s+/g, ' ').trim(); }

  var box = el('div', 'nav-search');
  box.setAttribute('role', 'search');
  var input = el('input');
  input.type = 'search';
  input.placeholder = 'Search the site...';
  input.setAttribute('aria-label', 'Search the site');
  input.autocomplete = 'off';
  var hint = el('kbd', 'ns-key', '/');
  var list = el('div', 'ns-results');
  list.hidden = true;
  box.appendChild(input); box.appendChild(hint); box.appendChild(list);
  links.insertBefore(box, links.firstChild);

  // every page that's in the top menu (same site only)
  function pages() {
    var seen = {}, out = [];
    var here = file(location.pathname);
    [here].concat(Array.prototype.map.call(document.querySelectorAll('.nav a[href]'), function (a) { return a.getAttribute('href'); }))
      .forEach(function (h) {
        if (!h || /^(https?:|mailto:|#)/.test(h)) return;
        var f = file(h);
        if (!/\.html$/.test(f) || seen[f]) return;
        seen[f] = 1; out.push(f);
      });
    return out;
  }

  function textAfter(h) {
    var t = '', n = h.nextElementSibling;
    while (n && t.length < 500 && !/^H[1-3]$/.test(n.tagName)) { t += ' ' + n.textContent; n = n.nextElementSibling; }
    return t;
  }

  function parse(page, html) {
    var doc = new DOMParser().parseFromString(html, 'text/html');
    var h1 = doc.querySelector('h1');
    var title = clean(h1 ? h1.textContent : doc.title.split(' - ')[0]);
    if (page === 'index.html') title = 'Home';
    var meta = doc.querySelector('meta[name=description]');
    var out = [{ head: title, page: title, text: meta ? meta.content : '', href: '/' + page, w: 4 }];
    doc.querySelectorAll('main h2, main h3, .section > h2, .section h3, details .s-title').forEach(function (h) {
      var head = clean(h.textContent);
      if (!head) return;
      var card = h.closest('details, .card, .script-card, .map-card, .featured-card, .soon-card, .video-card');
      var text = card ? card.textContent : textAfter(h);
      var a = h.closest('a[href]');
      var idEl = h.id ? h : h.closest('[id]');
      var href = a ? a.getAttribute('href') : '/' + page + (idEl ? '#' + idEl.id : '');
      if (a && !/^(https?:|\/)/.test(href)) href = '/' + href;
      out.push({ head: head, page: title, text: clean(text), href: href, w: h.tagName === 'H2' ? 1 : 0 });
    });
    return out;
  }

  var index = null, loading = null;
  function load() {
    if (loading) return loading;
    loading = Promise.all(pages().map(function (p) {
      return fetch('/' + p).then(function (r) { return r.ok ? r.text() : ''; })
        .then(function (t) { return t ? parse(p, t) : []; })
        .catch(function () { return []; });
    })).then(function (all) { index = [].concat.apply([], all); return index; });
    return loading;
  }

  function find(q) {
    var words = q.toLowerCase().split(/\s+/).filter(Boolean);
    if (!words.length || !index) return [];
    var phrase = words.join(' ');
    var hits = [];
    index.forEach(function (e) {
      var head = e.head.toLowerCase(), text = e.text.toLowerCase(), all = head + ' ' + text;
      var score = e.w;
      for (var i = 0; i < words.length; i++) {
        if (all.indexOf(words[i]) === -1) return;
        score += head.indexOf(words[i]) !== -1 ? 6 : 1;
      }
      if (head.indexOf(phrase) !== -1) score += 12;        // whole search in the title = best
      else if (text.indexOf(phrase) !== -1) score += 4;    // whole search in the text
      score -= Math.min(3, text.length / 1500);           // small, exact bits beat big sections
      hits.push({ e: e, s: score, w: words[0] });
    });
    hits.sort(function (a, b) { return b.s - a.s; });
    var seen = {}, out = [];
    hits.forEach(function (h) {
      var key = h.e.href + '|' + h.e.head;
      if (!seen[key] && out.length < 8) { seen[key] = 1; out.push(h); }
    });
    return out;
  }

  function snippet(text, word) {
    var i = text.toLowerCase().indexOf(word);
    if (i < 0) i = 0;
    var start = Math.max(0, i - 40);
    return (start > 0 ? '...' : '') + text.slice(start, start + 140) + (text.length > start + 140 ? '...' : '');
  }

  var active = -1;
  function render() {
    var q = input.value.trim();
    list.innerHTML = '';
    active = -1;
    if (!q) { list.hidden = true; return; }
    if (!index) { list.appendChild(el('div', 'ns-empty', 'loading...')); list.hidden = false; return; }
    var hits = find(q);
    if (!hits.length) list.appendChild(el('div', 'ns-empty', 'nothing found for "' + q + '"'));
    hits.forEach(function (h) {
      var a = el('a', 'ns-item');
      a.href = h.e.href;
      if (/^https?:/.test(h.e.href)) { a.target = '_blank'; a.rel = 'noopener'; }
      a.appendChild(el('b', '', h.e.head));
      if (h.e.page !== h.e.head) a.appendChild(el('small', '', h.e.page));
      if (h.e.text) a.appendChild(el('span', '', snippet(h.e.text, h.w)));
      list.appendChild(a);
    });
    list.hidden = false;
  }

  function move(d) {
    var items = list.querySelectorAll('.ns-item');
    if (!items.length) return;
    active = (active + d + items.length) % items.length;
    items.forEach(function (it, i) { it.classList.toggle('active', i === active); });
    items[active].scrollIntoView({ block: 'nearest' });
  }

  var t;
  input.addEventListener('focus', function () { load().then(render); });
  input.addEventListener('input', function () { clearTimeout(t); t = setTimeout(function () { load().then(render); }, 60); });
  input.addEventListener('keydown', function (e) {
    if (e.key === 'ArrowDown') { e.preventDefault(); move(1); }
    else if (e.key === 'ArrowUp') { e.preventDefault(); move(-1); }
    else if (e.key === 'Enter') {
      var items = list.querySelectorAll('.ns-item');
      var pick = items[active] || items[0];
      if (pick) { e.preventDefault(); pick.click(); }
    }
    else if (e.key === 'Escape') { list.hidden = true; input.blur(); }
  });
  list.addEventListener('click', function (e) { if (e.target.closest('.ns-item')) list.hidden = true; });
  document.addEventListener('click', function (e) { if (!box.contains(e.target)) list.hidden = true; });
  document.addEventListener('keydown', function (e) {
    if (e.key !== '/' || e.ctrlKey || e.metaKey || e.altKey) return;
    var tag = (document.activeElement && document.activeElement.tagName) || '';
    if (/INPUT|TEXTAREA|SELECT/.test(tag) || document.activeElement.isContentEditable) return;
    e.preventDefault();
    input.focus();
  });
})();

// Wiki sidebar = the site menu, down the left of every page (PC only - phones use the ☰ menu).
// The top bar then only keeps the logo + Discord button (see style.css "WIKI SIDEBAR").
// Built from the links already in the top menu, so you never have to edit it:
// add a page to the Learn / Downloads dropdown and it shows up here too.
// Under that it lists the headings on the page ("On this page").
// To turn it off: delete this whole block.
(function () {
  var nav = document.querySelector('.nav');
  if (!nav || !nav.querySelector('.nav-links')) return;

  var here = location.pathname.split('/').pop() || 'index.html';
  function file(href) { return (href || '').split('#')[0].split('/').pop() || 'index.html'; }
  function el(tag, cls, text) { var e = document.createElement(tag); if (cls) e.className = cls; if (text) e.textContent = text; return e; }
  function link(a) {
    var l = el('a', 'ws-link');
    l.href = a.getAttribute('href');
    l.textContent = (a.childNodes[0] && a.childNodes[0].nodeType === 3 ? a.childNodes[0].textContent : a.textContent).trim();
    var h = l.getAttribute('href');
    if (h.indexOf('#') === -1 && file(h) === here) { l.classList.add('active'); l.setAttribute('aria-current', 'page'); }
    var dot = a.querySelector('.new-dot');
    if (dot) l.appendChild(el('span', 'new-dot', dot.textContent));
    return l;
  }
  function group(title, links) {
    var g = el('div', 'ws-group');
    g.appendChild(el('div', 'ws-title', title));
    links.forEach(function (a) { g.appendChild(link(a)); });
    return g;
  }

  var side = el('aside', 'wiki-side');
  side.setAttribute('aria-label', 'Site pages');

  // top: Home + the dropdown groups, in the same order as the top menu
  var top = [];
  nav.querySelectorAll('.nav-links > a').forEach(function (a) { if (!/^https?:/.test(a.getAttribute('href') || '')) top.push(a); });
  if (top.length) side.appendChild(group('Site', top));
  nav.querySelectorAll('.nav-drop').forEach(function (d) {
    var b = d.querySelector('.nav-drop-btn');
    var name = b ? b.childNodes[0].textContent.trim() : '';
    side.appendChild(group(name, Array.prototype.slice.call(d.querySelectorAll('.nav-menu a'))));
  });

  // put everything under the nav into one column next to the sidebar
  var wrap = el('div', 'wiki-main');
  var kids = Array.prototype.slice.call(document.body.children);
  kids.forEach(function (k) { if (k !== nav && k.tagName !== 'SCRIPT') wrap.appendChild(k); });

  // bottom: headings on this page
  var heads = wrap.querySelectorAll('main h2, .section > h2');
  var toc = [];
  if (heads.length > 1) {
    var g = el('div', 'ws-group ws-toc');
    g.appendChild(el('div', 'ws-title', 'On this page'));
    heads.forEach(function (h, i) {
      if (!h.id) h.id = (h.textContent.toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '') || 'part') + '-' + i;
      var a = el('a', 'ws-link', h.textContent.trim());
      a.href = '#' + h.id;
      g.appendChild(a);
      toc.push([h, a]);
    });
    side.appendChild(g);
  }

  nav.insertAdjacentElement('afterend', side);
  side.insertAdjacentElement('afterend', wrap);
  document.body.classList.add('has-side');

  function setTop() { document.documentElement.style.setProperty('--nav-h', nav.offsetHeight + 'px'); }
  setTop();
  window.addEventListener('resize', setTop);

  // highlight the heading you're reading
  if (toc.length && 'IntersectionObserver' in window) {
    var io = new IntersectionObserver(function (es) {
      es.forEach(function (e) {
        if (!e.isIntersecting) return;
        toc.forEach(function (t) { t[1].classList.toggle('active', t[0] === e.target); });
      });
    }, { rootMargin: '-40px 0px -65% 0px' });
    toc.forEach(function (t) { io.observe(t[0]); });
  }
})();

// Navbar dropdowns (Downloads / Learn). Hover opens them on PC,
// click / tap toggles them, clicking anywhere else or Esc closes them.
(function () {
  var drops = document.querySelectorAll('.nav-drop');
  if (!drops.length) return;

  function closeAll(except) {
    drops.forEach(function (d) {
      if (d === except) return;
      d.classList.remove('open');
      var b = d.querySelector('.nav-drop-btn');
      if (b) b.setAttribute('aria-expanded', 'false');
    });
  }

  drops.forEach(function (d) {
    var btn = d.querySelector('.nav-drop-btn');
    if (!btn) return;
    btn.addEventListener('click', function (e) {
      e.stopPropagation();
      var open = !d.classList.contains('open');
      closeAll(d);
      d.classList.toggle('open', open);
      btn.setAttribute('aria-expanded', open);
    });
  });

  document.addEventListener('click', function (e) {
    if (!e.target.closest('.nav-drop')) closeAll();
  });
  document.addEventListener('keydown', function (e) {
    if (e.key === 'Escape') closeAll();
  });
})();

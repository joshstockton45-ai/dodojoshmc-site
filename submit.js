// Submit page: draft saving, character counts, file drop, quick-add chips,
// checks before sending, and a "sending..." button so it can't be sent twice.
// The draft only lives in this browser (localStorage) and is cleared on the thanks page.
(function () {
  var form = document.getElementById('submit-form');
  if (!form) return;

  var KEY = 'dodo-submit-draft';
  var FIELDS = ['title', 'description', 'setup', 'link', 'code', 'credit', 'discord'];
  var draftNote = document.getElementById('sub-draft');
  var bar = document.getElementById('sub-bar');
  var btn = document.getElementById('sub-btn');

  function el(name) { return form.elements[name]; }
  function typeValue() { var r = form.querySelector('input[name="type"]:checked'); return r ? r.value : ''; }

  // ---------- draft ----------
  function save() {
    var d = { type: typeValue() };
    FIELDS.forEach(function (f) { d[f] = el(f).value; });
    var any = Object.keys(d).some(function (k) { return d[k]; });
    try {
      if (any) localStorage.setItem(KEY, JSON.stringify(d)); else localStorage.removeItem(KEY);
    } catch (e) { /* private mode etc - just skip saving */ }
    draftNote.hidden = !any;
  }
  function load() {
    var d;
    try { d = JSON.parse(localStorage.getItem(KEY) || 'null'); } catch (e) { d = null; }
    if (!d) return;
    FIELDS.forEach(function (f) { if (d[f]) el(f).value = d[f]; });
    if (d.type) {
      var r = form.querySelector('input[name="type"][value="' + CSS.escape(d.type) + '"]');
      if (r) r.checked = true;
    }
    draftNote.hidden = false;
  }
  document.getElementById('sub-clear').addEventListener('click', function () {
    if (!confirm('clear everything you typed?')) return;
    form.reset();
    try { localStorage.removeItem(KEY); } catch (e) {}
    draftNote.hidden = true;
    update();
  });

  // ---------- counters + progress ----------
  function update() {
    form.querySelectorAll('.count').forEach(function (c) {
      var f = el(c.getAttribute('data-count'));
      var n = f.value.length, max = f.maxLength;
      c.textContent = n ? n.toLocaleString() + ' / ' + max.toLocaleString() : '';
      c.classList.toggle('near', n > max * 0.9);
    });
    var need = [!!typeValue(), !!el('title').value.trim(), !!el('description').value.trim(), !!el('credit').value.trim(), el('permission').checked];
    var done = need.filter(Boolean).length;
    bar.style.width = (done / need.length * 100) + '%';
    btn.classList.toggle('ready', done === need.length);
  }

  form.addEventListener('input', function (e) {
    var wrap = e.target.closest('label, fieldset');
    if (wrap) wrap.classList.remove('has-error');
    update(); save();
  });
  form.addEventListener('change', function (e) {
    if (e.target.name === 'type' || e.target.name === 'permission') {
      e.target.closest('fieldset').classList.remove('has-error');
    }
    update(); save();
  });

  // ---------- quick-add chips for the setup box ----------
  form.querySelectorAll('.chip[data-add]').forEach(function (chip) {
    chip.addEventListener('click', function () {
      var box = el('setup');
      box.value = (box.value.trim() ? box.value.replace(/\s+$/, '') + '\n' : '') + chip.getAttribute('data-add');
      box.focus();
      update(); save();
    });
  });

  // ---------- load code from a file (picker or drag + drop) ----------
  var codeBox = el('code');
  var drop = document.getElementById('code-drop');
  var note = document.getElementById('file-note');
  function readFile(file) {
    if (!file) return;
    if (file.size > 200000) { note.textContent = '⚠️ ' + file.name + ' is too big (max about 200 KB). put it on github or pastebin and paste the link instead.'; return; }
    var reader = new FileReader();
    reader.onload = function () {
      var header = '// ===== ' + file.name + ' =====\n';
      codeBox.value = (codeBox.value.trim() ? codeBox.value.replace(/\s+$/, '') + '\n\n' : '') + header + reader.result;
      note.textContent = '✓ loaded ' + file.name;
      update(); save();
    };
    reader.readAsText(file);
  }
  document.getElementById('code-file').addEventListener('change', function (e) {
    Array.prototype.forEach.call(e.target.files, readFile);
    e.target.value = '';
  });
  ['dragenter', 'dragover'].forEach(function (t) {
    drop.addEventListener(t, function (e) { e.preventDefault(); drop.classList.add('dragging'); });
  });
  ['dragleave', 'drop'].forEach(function (t) {
    drop.addEventListener(t, function () { drop.classList.remove('dragging'); });
  });
  drop.addEventListener('drop', function (e) {
    e.preventDefault();
    Array.prototype.forEach.call(e.dataTransfer.files, readFile);
  });

  // ---------- check before sending ----------
  form.addEventListener('submit', function (e) {
    var bad = [];
    function mark(node) { node.classList.add('has-error'); bad.push(node); }

    if (!typeValue()) mark(form.querySelector('input[name="type"]').closest('fieldset'));
    ['title', 'description', 'credit'].forEach(function (f) {
      if (!el(f).value.trim()) mark(el(f).closest('label'));
    });
    var link = el('link');
    if (link.value.trim() && !/^https?:\/\/\S+\.\S+/i.test(link.value.trim())) mark(link.closest('label'));
    if (!el('permission').checked) mark(el('permission').closest('fieldset'));

    if (bad.length) {
      e.preventDefault();
      bad[0].scrollIntoView({ behavior: 'smooth', block: 'center' });
      var first = bad[0].querySelector('input, textarea');
      if (first) setTimeout(function () { first.focus({ preventScroll: true }); }, 300);
      return;
    }
    btn.disabled = true;
    btn.textContent = 'sending...';
  });

  // if the browser brings the page back (back button after sending), re-enable the button
  window.addEventListener('pageshow', function () { btn.disabled = false; btn.textContent = 'Send it 🚀'; });

  load();
  update();
})();

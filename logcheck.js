// BO3 console_mp.log checker. everything happens in the browser, nothing gets sent anywhere.
(function () {
  var text = document.getElementById('lc-text');
  var out = document.getElementById('lc-results');
  var drop = document.getElementById('lc-drop');
  if (!text || !out) return;

  function esc(s) {
    return String(s).replace(/[&<>"']/g, function (c) {
      return { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c];
    });
  }

  // treyarch's own scripts. if the error is in one of these, the real cause is usually
  // whatever custom script called it.
  function isStock(file) {
    return /^scripts\/(shared\/|codescripts\/|zm\/(_zm|gametypes\/|_load|_util|zm_usermap)|mp\/|cp\/)/i.test(file) && !/_hb21|_nsz|custom/i.test(file);
  }

  // what common errors mean, in plain words
  var HINTS = [
    { re: /pair 'undefined' and .* unmatching types|undefined is not a(n)? (float|int|integer|string|vector)/i,
      tip: "something on that line is <b>undefined</b> (it was never set). check every variable on the line has a value before it's used. if it's a power-up pickup, it's the missing stat bug, see the <a href=\"bo3-custom-powerups.html#lag\">power-up fix</a>." },
    { re: /not a field object/i,
      tip: "the script tried to read something off a thing that doesn't exist. in <code>_zm_zonemgr</code> it means an <code>add_adjacent_zone</code> line uses a zone with <b>no info_volume</b>. see the <a href=\"bo3-mod-tools-errors.html#loading\">errors page</a>." },
    { re: /not an array/i,
      tip: "the script used something as an array that was never made one. in the mystery box it's <code>level.limited_weapons</code>, the fix is on the <a href=\"bo3-mod-tools-errors.html#ingame\">errors page</a>." },
    { re: /only valid on players|is only valid on/i,
      tip: "a player-only function ran on a zombie or something else. wrap it in <code>if ( IsPlayer( ent ) )</code>." },
    { re: /not an entity|removed entity|entity .* (deleted|freed)/i,
      tip: "the thing it was using got <b>deleted</b> while the script was still running on it. check it with <code>isdefined()</code> first, and make <code>Delete()</code> the last thing you do." },
    { re: /infinite loop/i,
      tip: "a <code>while</code> or <code>for</code> loop never waits. add a <code>wait 0.05;</code> (or <code>WAIT_SERVER_FRAME;</code>) inside it." },
    { re: /child (server )?script variables|exceeded .*variables/i,
      tip: "too many script variables or threads running at once. usually a loop that keeps starting new threads, or arrays that keep growing. look for a thread started inside a loop." },
    { re: /unknown function|could not find (function|script)|unresolved external/i,
      tip: "it can't find a function. check the <code>#using</code> line is at the top, the name is spelt right, and the script is in your zone file." },
    { re: /configstring|overflow/i,
      tip: "too many different strings. use a fixed label and <code>SetValue()</code> for numbers. see <a href=\"bo3-mod-tools-errors.html#ingame\">configstring overflow</a>." },
    { re: /divide by zero|division by zero/i,
      tip: "a number was divided by 0. check the value isn't 0 before dividing." },
    { re: /not a (struct|object)/i,
      tip: "the script expected a struct or object but got something else (often undefined). check what's passed in on that line." }
  ];
  function hintFor(msg) {
    for (var i = 0; i < HINTS.length; i++) if (HINTS[i].re.test(msg)) return HINTS[i].tip;
    return "open that file, go to that line and look at what's being used there. something on it isn't what the script expects.";
  }

  function strip(line) { return line.replace(/^(\s*Error:\s?)+/i, '').replace(/\r$/, ''); }
  var FILE_RE = /file '([^']+)',\s*line\s*(\d+)/i;

  function analyse(raw) {
    var lines = raw.split(/\n/);
    var errors = {};       // key -> {msg, stack, count, first}
    var order = [];
    var missing = {};      // type -> {name: count}
    var missingTotal = 0;
    var other = {};        // grouped other Error: lines
    var noise = { cfg: 0, unknown: 0, redundant: 0 };
    var where = '';

    for (var i = 0; i < lines.length; i++) {
      var line = lines[i];
      var s = strip(line).trim();

      if (!where) {
        var m0 = line.match(/[\\\/](mods|usermaps)[\\\/]([^\\\/\s]+)/i);
        if (m0) where = (m0[1].toLowerCase() === 'mods' ? 'mod: ' : 'map: ') + m0[2];
      }

      // ---- script error block ----
      if (/\*+\s*script (runtime )?error\s*\*+/i.test(line)) {
        var msg = '', stack = [];
        var j = i + 1;
        for (; j < lines.length && j < i + 60; j++) {
          var t = strip(lines[j]).trim();
          if (/^\*{6,}\s*$/.test(t)) { j++; break; }               // end of block
          if (/\*+\s*script (runtime )?error\s*\*+/i.test(t)) break; // next block
          var fm = t.match(FILE_RE);
          if (fm) {
            // older style puts the message and the file on the same line: msg: (file 'x', line 5)
            var before = t.slice(0, t.search(/\(?\s*file '/i)).replace(/[:\s(]+$/, '').trim();
            if (!msg && before && !/called from|started from/i.test(before)) msg = before;
            stack.push({ file: fm[1].replace(/\\/g, '/'), line: +fm[2] });
            continue;
          }
          if (/call stack|called from|started from/i.test(t) || !t) continue;
          if (!msg) msg = t.replace(/:\s*$/, '');
        }
        if (!msg) msg = 'script error';
        var key = msg + '|' + (stack[0] ? stack[0].file + ':' + stack[0].line : '');
        if (!errors[key]) { errors[key] = { msg: msg, stack: stack, count: 0, first: i + 1 }; order.push(key); }
        errors[key].count++;
        i = j - 1;
        continue;
      }

      if (/throwing script exception/i.test(line)) continue; // same error again, the block follows

      // ---- missing stuff ----
      var mm = s.match(/^Could not find (\w+)\s+"([^"]*)"/i);
      if (mm) {
        var type = mm[1].toLowerCase();
        missing[type] = missing[type] || {};
        missing[type][mm[2]] = (missing[type][mm[2]] || 0) + 1;
        missingTotal++;
        continue;
      }

      // ---- harmless noise ----
      if (/couldn't exec .*\.cfg/i.test(s)) { noise.cfg++; continue; }
      if (/^Unknown command/i.test(s)) { noise.unknown++; continue; }
      if (/^Redundant \w+ asset/i.test(s)) { noise.redundant++; continue; }

      // ---- any other error line ----
      if (/^\s*Error:/i.test(line) || /\b(fatal|com_error|exceeded|overflow)\b/i.test(s)) {
        if (!s || /^\*+$/.test(s)) continue;
        var g = s.replace(/\d+/g, '#').slice(0, 160);
        if (!other[g]) other[g] = { text: s.slice(0, 300), count: 0, first: i + 1 };
        other[g].count++;
      }
    }

    return { errors: order.map(function (k) { return errors[k]; }), missing: missing, missingTotal: missingTotal,
             other: Object.keys(other).map(function (k) { return other[k]; }), noise: noise, where: where, lines: lines.length };
  }

  function stackHtml(stack) {
    if (!stack.length) return '<p class="form-small">no file or line in this one.</p>';
    var custom = -1;
    for (var k = 0; k < stack.length; k++) if (!isStock(stack[k].file)) { custom = k; break; }
    var html = '<ol class="lc-stack">';
    stack.forEach(function (f, k) {
      var tags = '';
      if (k === 0) tags += '<span class="lc-tag lc-broke">broke here</span>';
      if (k === custom) tags += '<span class="lc-tag lc-yours">probably your script</span>';
      if (isStock(f.file)) tags += '<span class="lc-tag">treyarch script</span>';
      html += '<li><code>' + esc(f.file) + '</code> <b>line ' + f.line + '</b> ' + tags + (k === 0 ? '' : ' <small>(called it)</small>') + '</li>';
    });
    return html + '</ol>';
  }

  function render(r) {
    var h = '';
    var total = r.errors.reduce(function (a, e) { return a + e.count; }, 0);

    // summary strip
    h += '<div class="lc-summary">';
    h += '<div class="lc-stat ' + (r.errors.length ? 'bad' : 'good') + '"><b>' + r.errors.length + '</b><span>script error' + (r.errors.length === 1 ? '' : 's') + (total > r.errors.length ? ' (' + total + ' times)' : '') + '</span></div>';
    h += '<div class="lc-stat"><b>' + r.other.length + '</b><span>other error lines</span></div>';
    h += '<div class="lc-stat"><b>' + r.missingTotal + '</b><span>"could not find" warnings</span></div>';
    h += '<div class="lc-stat"><b>' + r.lines.toLocaleString() + '</b><span>lines checked' + (r.where ? '<br>' + esc(r.where) : '') + '</span></div>';
    h += '</div>';

    if (!r.errors.length) {
      h += '<div class="lc-card lc-ok"><h3>✅ no script errors found</h3><p>nice, your scripts didn\'t throw any errors in this log. if something still isn\'t working, check the other error lines below, and make sure you played up to the bit that breaks before closing the game. no errors at all? check you added <code>+set logfile 2</code> to your launch options.</p></div>';
    } else {
      var main = r.errors[0];
      var spam = r.errors.slice().sort(function (a, b) { return b.count - a.count; })[0];

      h += '<div class="lc-card lc-main"><p class="lc-kicker">🎯 start here: the first script error</p>';
      h += '<h3>' + esc(main.msg) + '</h3>';
      h += stackHtml(main.stack);
      h += '<div class="lc-hint">💡 ' + hintFor(main.msg) + '</div>';
      h += '<p class="form-small">first seen on line ' + main.first.toLocaleString() + ' of the log' + (main.count > 1 ? ', happened <b>' + main.count + ' times</b>' : '') + '.</p></div>';

      if (spam !== main && spam.count >= 10) {
        h += '<div class="lc-card lc-warn"><p class="lc-kicker">🔁 this one repeats the most (' + spam.count + ' times), probably causing lag</p>';
        h += '<h3>' + esc(spam.msg) + '</h3>' + stackHtml(spam.stack) + '<div class="lc-hint">💡 ' + hintFor(spam.msg) + '</div></div>';
      }

      if (r.errors.length > 1) {
        h += '<details class="lc-more" open><summary>all script errors (' + r.errors.length + ')</summary>';
        r.errors.forEach(function (e, n) {
          var top = e.stack[0] ? e.stack[0].file + ', line ' + e.stack[0].line : 'no file given';
          h += '<details class="script"><summary><span class="s-title">' + (n + 1) + '. ' + esc(e.msg) + (e.count > 1 ? ' <span class="lc-count">×' + e.count + '</span>' : '') + '</span><span class="s-desc">' + esc(top) + '</span></summary><div class="err-body">' + stackHtml(e.stack) + '<p>💡 ' + hintFor(e.msg) + '</p></div></details>';
        });
        h += '</details>';
      }
    }

    if (r.other.length) {
      r.other.sort(function (a, b) { return b.count - a.count; });
      h += '<details class="lc-more"><summary>other error lines (' + r.other.length + ')</summary><ul class="lc-list">';
      r.other.slice(0, 60).forEach(function (o) {
        h += '<li><code>' + esc(o.text) + '</code>' + (o.count > 1 ? ' <span class="lc-count">×' + o.count + '</span>' : '') + '</li>';
      });
      h += '</ul>' + (r.other.length > 60 ? '<p class="form-small">+ ' + (r.other.length - 60) + ' more</p>' : '') + '</details>';
    }

    if (r.missingTotal) {
      h += '<details class="lc-more"><summary>"could not find" warnings (' + r.missingTotal + '), usually fine</summary>';
      h += '<p class="form-small">these are things the game looked for but your map doesn\'t have. weapon packs and stock scripts ask for loads of stuff that isn\'t there. only worry if it\'s something you actually use, then add it to your zone file.</p><ul class="lc-list">';
      Object.keys(r.missing).forEach(function (type) {
        var names = Object.keys(r.missing[type]);
        h += '<li><b>' + esc(type) + '</b> (' + names.length + '): ' + names.slice(0, 25).map(function (n) { return '<code>' + esc(n) + '</code>'; }).join(' ') + (names.length > 25 ? ' + ' + (names.length - 25) + ' more' : '') + '</li>';
      });
      h += '</ul></details>';
    }

    var n = r.noise;
    if (n.cfg || n.unknown || n.redundant) {
      h += '<p class="form-small lc-noise">ignored as harmless: ' + [
        n.cfg ? n.cfg + '× "couldn\'t exec .cfg"' : '',
        n.unknown ? n.unknown + '× "Unknown command" (stuff typed in the console)' : '',
        n.redundant ? n.redundant + '× "Redundant asset"' : ''
      ].filter(Boolean).join(', ') + '.</p>';
    }

    out.innerHTML = h;
    out.hidden = false;
    out.scrollIntoView({ behavior: 'smooth', block: 'start' });
  }

  function run() {
    var v = text.value;
    if (!v.trim()) { text.focus(); text.placeholder = 'paste your log in first 🙂'; return; }
    render(analyse(v));
  }

  function loadFile(file) {
    if (!file) return;
    var reader = new FileReader();
    reader.onload = function () { text.value = reader.result; run(); };
    reader.readAsText(file);
  }

  document.getElementById('lc-check').addEventListener('click', run);
  document.getElementById('lc-file').addEventListener('change', function (e) { loadFile(e.target.files[0]); e.target.value = ''; });
  document.getElementById('lc-clear').addEventListener('click', function () { text.value = ''; out.hidden = true; out.innerHTML = ''; text.focus(); });
  ['dragenter', 'dragover'].forEach(function (t) { drop.addEventListener(t, function (e) { e.preventDefault(); drop.classList.add('dragging'); }); });
  ['dragleave', 'drop'].forEach(function (t) { drop.addEventListener(t, function () { drop.classList.remove('dragging'); }); });
  drop.addEventListener('drop', function (e) { e.preventDefault(); loadFile(e.dataTransfer.files[0]); });
})();

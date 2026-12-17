// Copy buttons + search box for the scripts and errors pages
(function () {
  document.querySelectorAll('.copy').forEach(function (btn) {
    btn.addEventListener('click', function () {
      var code = btn.parentElement.querySelector('code').innerText;
      navigator.clipboard.writeText(code).then(function () {
        btn.textContent = 'Copied!';
        btn.classList.add('done');
        setTimeout(function () { btn.textContent = 'Copy'; btn.classList.remove('done'); }, 1500);
      });
    });
  });

  var search = document.getElementById('search');
  var noResults = document.querySelector('.no-results');
  if (!search) return;

  search.addEventListener('input', function () {
    var q = search.value.trim().toLowerCase();
    var shown = 0;

    document.querySelectorAll('.script-cat').forEach(function (cat) {
      var anyInCat = false;
      cat.querySelectorAll('.script').forEach(function (s) {
        var match = q === '' || s.textContent.toLowerCase().indexOf(q) !== -1;
        s.hidden = !match;
        // open matching fixes while searching, close them again when cleared
        if (s.tagName === 'DETAILS') s.open = q !== '' && match;
        if (match) { anyInCat = true; shown++; }
      });
      cat.hidden = !anyInCat;
    });

    if (noResults) noResults.hidden = shown !== 0;
  });
})();

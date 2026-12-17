// YouTube videos: shows the thumbnail first, only loads the real player when you click play.
// keeps the page fast and youtube doesn't load anything until you choose to watch.
(function () {
  document.querySelectorAll('.yt[data-id]').forEach(function (box) {
    var id = box.getAttribute('data-id');
    box.style.backgroundImage = 'url(https://i.ytimg.com/vi/' + id + '/hqdefault.jpg)';
    box.addEventListener('click', function () {
      var f = document.createElement('iframe');
      f.src = 'https://www.youtube-nocookie.com/embed/' + id + '?autoplay=1&rel=0';
      f.title = box.getAttribute('aria-label') || 'YouTube video';
      f.allow = 'autoplay; encrypted-media; picture-in-picture; fullscreen';
      f.allowFullscreen = true;
      box.innerHTML = '';
      box.appendChild(f);
      box.style.cursor = 'default';
    }, { once: true });
  });
})();

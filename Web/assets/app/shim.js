// גשר בין דפי הכלים לאפליקציה: שמירה/שיתוף של קבצים, ושיתוף טקסט, בלי רשת.
(function () {
  'use strict';
  var H = window.HakelimApp;
  var PLAY = 'https://hakelim.com/kelim/';
  window.toolUsed = function () {};
  function sendBlob(blob, name, mode) {
    if (!H) return Promise.resolve();
    var CH = 384 * 1024, pos = 0;
    H.fileBegin(name, blob.type || 'application/octet-stream', mode);
    function next() {
      if (pos >= blob.size) { H.fileEnd(); return Promise.resolve(); }
      var part = blob.slice(pos, pos + CH); pos += CH;
      return new Promise(function (res) {
        var r = new FileReader();
        r.onload = function () { H.fileChunk(String(r.result).split(',')[1] || ''); res(); };
        r.readAsDataURL(part);
      }).then(next);
    }
    return next();
  }
  window.appSaveBlob = function (blob, name) { return sendBlob(blob, name, 'save'); };
  window.appShareBlob = function (blob, name) { return sendBlob(blob, name, 'share'); };
  // navigator.share עם קבצים – לא קיים ב-WebView
  navigator.canShare = function (d) { return !!(d && d.files && d.files.length); };
  navigator.share = function (d) {
    if (d && d.files && d.files.length) return window.appShareBlob(d.files[0], d.files[0].name || 'shir.mp3');
    if (H) H.shareText(((d && (d.text || d.title)) || '') + (d && d.url ? ' ' + d.url : ''));
    return Promise.resolve();
  };
  // הורדה: <a download href=blob:...>
  var origClick = HTMLAnchorElement.prototype.click;
  function handleDl(a) {
    if (!a || !a.hasAttribute('download') || !/^blob:/.test(a.href)) return false;
    var name = a.getAttribute('download') || 'shir.mp3';
    fetch(a.href).then(function (r) { return r.blob(); }).then(function (b) { return window.appSaveBlob(b, name); });
    return true;
  }
  HTMLAnchorElement.prototype.click = function () { if (!handleDl(this)) origClick.call(this); };
  document.addEventListener('click', function (e) {
    var a = e.target.closest && e.target.closest('a');
    if (!a) return;
    if (handleDl(a)) { e.preventDefault(); return; }
    if (a.hasAttribute('data-share-tool')) {
      e.preventDefault();
      if (H) H.shareText((a.getAttribute('data-text') || '') + ' ' + PLAY);
      return;
    }
    if (/^https?:\/\/wa\.me\//.test(a.href || '')) { e.preventDefault(); if (H) H.openUrl(a.href); }
  }, true);
  window.print = function () {};
  window.onAppBack = function () {
    if (!/index\.html$|\/app\/?$/.test(location.pathname)) { location.href = 'index.html'; return true; }
    return false;
  };
})();

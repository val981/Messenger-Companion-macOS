//
//  MessageDetectionScript.swift
//  MessengerCompanion
//
//  Script injecté (monde isolé, lecture seule) qui observe la liste des conversations.
//  Il n'utilise ni réseau, ni cookies, ni API Meta : uniquement le DOM affiché.
//
//  Repères structurels (aucune classe CSS générée par React) :
//    - une conversation = un lien « …/t/<id> » dans un [role=row] ou [role=listitem] ;
//    - textes [dir=auto] : 1er = nom de la conversation, 2e = aperçu ;
//    - non lu = aperçu en graisse >= 600.
//  La graisse et les tracés de l'icône « sourdine » viennent des observations du projet MIT
//  apotenza92/facebook-messenger-desktop (2026). Meta peut changer ces repères à tout moment :
//  le script envoie alors un diagnostic explicite.
//

enum MessageDetectionScript {
    static let source = #"""
(function () {
  'use strict';
  var HOSTS = /^(www\.)?(facebook|messenger)\.com$/;
  if (window.__mcNotify || !HOSTS.test(location.hostname)) return;

  var SCAN_MS = 500, SETTLE_MS = 1500, BASELINE_MS = 5000, GONE_MS = 10000,
      MISSING_MS = 30000, REVERT_MS = 15000, REPEAT_MS = 60000;
  var THREAD = /^\/(?:messages\/)?(?:e2ee\/)?t\/([A-Za-z0-9._-]{1,64})\/?$/;
  var OUTGOING = /^(?:(?:you|vous|toi|tu|tú|du|você)\s*:|(?:you|vous avez|tu as) (?:sent|envoyé|reacted|réagi|replied|répondu))/i;
  var MUTED_PREFIXES = ['M9.244 24.99', 'M29.676 7.746', 'M2.5 6c0-.322'];
  var MUTED_FRAGMENTS = ['L26.867 7.366', 'L6.293 28.29', '8.296 8.296A3.001 3.001 0 0 1 5 12.5'];

  var onFeed = false;
  var threads = new Map();   // id -> { preview, rank, history, announced, timer }
  var startedAt = Date.now(), primingUntil = 0, emptySince = 0, reported = {}, scheduled = false,
      lastUnread = -1, pendingUnread = -2;

  function post(message) {
    try { window.webkit.messageHandlers.mcNotify.postMessage(message); } catch (e) {}
  }
  function diagnostic(code, count) {
    post({ type: 'diagnostic', code: code, count: count || 0 });
  }
  function once(code, count) {
    if (!reported[code]) { reported[code] = true; diagnostic(code, count); }
  }

  function onMessagesPage() {
    return /messenger\.com$/.test(location.hostname) || /^\/(messages|t|e2ee)(\/|$)/.test(location.pathname);
  }
  function threadOf(href) {
    try {
      var url = new URL(href, location.href);
      if (!HOSTS.test(url.hostname)) return null;
      var match = url.pathname.match(THREAD);
      return match ? { id: match[1], path: url.pathname } : null;
    } catch (e) { return null; }
  }

  // Texte affiché, emojis <img alt> compris.
  function textOf(node) {
    var out = '';
    (function walk(n) {
      if (n.nodeType === 3) out += n.textContent;
      else if (n.nodeName === 'IMG') out += n.getAttribute('alt') || '';
      else n.childNodes.forEach(walk);
    })(node);
    return out.replace(/\s+/g, ' ').trim();
  }
  function weightOf(element) {
    var max = 0;
    [element].concat(Array.from(element.querySelectorAll('span'))).forEach(function (el) {
      max = Math.max(max, parseInt(getComputedStyle(el).fontWeight, 10) || 0);
    });
    return max;
  }
  // Ancienneté approximative en minutes d'après le libellé relatif (0 = « maintenant » ou absent).
  function rankOf(label) {
    var match = label.match(/(\d+)\s*(\p{L}*)/u);
    if (!match) return 0;
    var n = parseInt(match[1], 10), unit = match[2].toLowerCase();
    if (/^(s|sec|secs|seconds?|secondes?)$/.test(unit)) return 0;
    if (/^(h|hr|hrs|hours?|heures?)$/.test(unit)) return n * 60;
    if (/^(d|j|days?|jours?)$/.test(unit)) return n * 1440;
    if (/^(w|wk|wks|weeks?|sem|y|yr|yrs|years?|a|an|ans)$/.test(unit)) return n * 10080;
    return n;
  }
  function timeLabel(row, preview) {
    var walker = document.createTreeWalker(row, NodeFilter.SHOW_TEXT), passed = false, node;
    while ((node = walker.nextNode())) {
      if (preview.contains(node)) { passed = true; continue; }
      var text = node.textContent.trim();
      if (passed && /[\p{L}\p{N}]/u.test(text)) return text.length <= 24 ? text : '';
    }
    return '';
  }
  function isMuted(row) {
    return Array.from(row.querySelectorAll('svg path')).some(function (path) {
      var d = path.getAttribute('d') || '';
      return MUTED_PREFIXES.some(function (p) { return d.indexOf(p) === 0; }) ||
             MUTED_FRAGMENTS.some(function (f) { return d.indexOf(f) !== -1; });
    });
  }

  function readRows() {
    var found = [];
    document.querySelectorAll('a[href*="/t/"]').forEach(function (link) {
      if (link.closest('[role="log"], [role="article"]')) return;   // contenu d'un message
      var row = link.closest('[role="row"], [role="listitem"]');
      var thread = row && threadOf(link.getAttribute('href'));
      if (thread) found.push({ row: row, thread: thread, nav: !!row.closest('[role="navigation"]') });
    });
    if (found.some(function (f) { return f.nav; })) found = found.filter(function (f) { return f.nav; });

    var seen = new Set(), rows = [], unreadable = 0;
    found.forEach(function (f) {
      if (seen.has(f.thread.id)) return;
      seen.add(f.thread.id);
      var texts = Array.from(f.row.querySelectorAll('[dir="auto"]')).filter(function (el) {
        return textOf(el) && !(el.parentElement && el.parentElement.closest('[dir="auto"]'));
      });
      if (texts.length < 2) { unreadable++; return; }
      var avatars = Array.from(f.row.querySelectorAll('img, svg image')).filter(function (img) {
        return !img.closest('[dir="auto"]');
      });
      rows.push({
        id: f.thread.id, path: f.thread.path, row: f.row,
        title: textOf(texts[0]), preview: textOf(texts[1]),
        unread: weightOf(texts[1]) >= 600 ||
          !!f.row.querySelector('[aria-label*="Mark as read" i], [aria-label*="Marquer comme lu" i]'),
        rank: rankOf(timeLabel(f.row, texts[1])),
        group: avatars.length >= 2
      });
    });
    if (!rows.length && unreadable) once('row_text_not_found', unreadable);
    return rows;
  }

  function openThreadId() {
    var thread = threadOf(location.href);
    return thread ? thread.id : null;
  }
  function watching() { return !document.hidden && document.hasFocus(); }

  function remember(state, snapshot) {
    var now = Date.now();
    state.history = state.history.filter(function (h) { return now - h.at < REVERT_MS; });
    state.history.push({ preview: state.preview, at: now });
    state.preview = snapshot.preview;
    state.rank = snapshot.rank;
  }

  // Décision finale, après stabilisation : le gras arrive parfois après le texte.
  function decide(id) {
    var state = threads.get(id);
    state.timer = 0;
    var current = readRows().filter(function (r) { return r.id === id; })[0];
    if (!current) return;
    if (current.preview !== state.preview) remember(state, current);

    var open = openThreadId() === id;
    var reason = null;
    if (OUTGOING.test(current.preview)) reason = 'skip_outgoing';
    else if (isMuted(current.row)) reason = 'skip_muted';
    else if (open && watching()) reason = 'skip_watching';
    else if (!current.unread && !open) reason = 'skip_read';
    else if (current.rank >= 3) reason = 'skip_stale';
    else if (state.announced && state.announced.preview === current.preview &&
             (Date.now() - state.announced.at < REPEAT_MS || current.rank >= state.announced.rank && !state.newer))
      reason = 'skip_duplicate';
    state.newer = false;
    if (reason) { diagnostic(reason); return; }

    state.announced = { preview: current.preview, rank: current.rank, at: Date.now() };
    var sender = current.title, body = current.preview, group = '';
    // Groupe (avatar composite) : « Prénom: texte » -> expéditeur en titre, groupe en sous-titre.
    var match = current.group && body.match(/^([^:]{1,40}?)\s?:\s+(.+)$/);
    if (match) { group = sender; sender = match[1]; body = match[2]; }
    post({ type: 'message', sender: sender.slice(0, 100), preview: body.slice(0, 300),
           group: group.slice(0, 100), thread: current.path });
  }

  // Badge du Dock : la valeur doit être identique à deux analyses de suite (pas de clignotement).
  function setUnread(count) {
    if (count !== pendingUnread) { pendingUnread = count; setTimeout(schedule, 800); return; }   // confirmation rapide
    if (count !== lastUnread) { lastUnread = count; post({ type: 'unread', count: count }); }
  }

  function scan() {
    scheduled = false;
    // Fil Facebook (après connexion ou « Accéder au Fil ») : signalé une fois à Swift.
    var feed = /facebook\.com$/.test(location.hostname) && /^\/(home\.php)?$/.test(location.pathname);
    if (feed && !onFeed) post({ type: 'feed' });
    onFeed = feed;
    var now = Date.now();
    var rows = onMessagesPage() ? readRows() : [];
    if (!rows.length) {
      if (!emptySince) emptySince = now;
      if (now - emptySince > GONE_MS) setUnread(0);   // déconnecté ou liste absente : plus de badge
      if (!primingUntil && now - startedAt > MISSING_MS && onMessagesPage()) once('chat_list_not_found');
      return;
    }
    // Premier affichage (ou liste disparue longtemps) : tout est considéré comme ancien.
    if (!primingUntil || (emptySince && now - emptySince > GONE_MS)) {
      primingUntil = now + BASELINE_MS;
      diagnostic('baseline', rows.length);
    }
    emptySince = 0;
    setUnread(rows.filter(function (r) { return r.unread && !isMuted(r.row); }).length);
    var priming = now < primingUntil;

    rows.forEach(function (snapshot, index) {
      var state = threads.get(snapshot.id);
      var candidate = false;
      if (!state) {
        state = { preview: snapshot.preview, rank: snapshot.rank, history: [], announced: null, timer: 0, newer: false };
        threads.set(snapshot.id, state);
        // Ligne inconnue : seul un message frais en tête de liste compte (pas le défilement).
        candidate = !priming && index === 0 && snapshot.unread && snapshot.rank <= 1;
      } else {
        var textChanged = snapshot.preview !== state.preview;
        var newer = snapshot.rank < state.rank;   // même texte renvoyé : l'heure repart à zéro
        var reverted = textChanged && state.history.some(function (h) {
          return h.preview === snapshot.preview && now - h.at < REVERT_MS;
        });
        if (textChanged) remember(state, snapshot);
        state.rank = snapshot.rank;
        candidate = !priming && (newer || (textChanged && !reverted));
        if (candidate && newer) state.newer = true;
      }
      if (candidate && !state.timer) {
        state.timer = setTimeout(function () { decide(snapshot.id); }, SETTLE_MS);
      }
    });
  }

  function schedule() {
    if (!scheduled) { scheduled = true; setTimeout(scan, SCAN_MS); }
  }

  window.__mcNotify = {
    // Test du pont JavaScript -> Swift (aucune donnée de conversation).
    synthetic: function () { post({ type: 'test' }); },
    // Ouvre une conversation via le routeur de la page ; false = Swift doit charger l'URL.
    open: function (path) {
      var links = Array.from(document.querySelectorAll('a[href*="/t/"]'));
      var link = links.filter(function (a) {
        var t = threadOf(a.getAttribute('href')); return t && t.path === path;
      })[0];
      if (!link) return false;
      var handled = false;
      var guard = function (ev) { handled = ev.defaultPrevented; ev.preventDefault(); };
      window.addEventListener('click', guard);
      link.click();
      window.removeEventListener('click', guard);
      return handled;
    }
  };

  // Observation du document entier : survit à la reconstruction de la liste par React.
  new MutationObserver(schedule).observe(document.documentElement, {
    subtree: true, childList: true, characterData: true,
    attributes: true, attributeFilter: ['class', 'href', 'alt', 'aria-label', 'd']
  });
  setInterval(schedule, 5000);
  schedule();
})();
"""#
}

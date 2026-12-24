//
//  MessagesOnlyScript.swift
//  MessengerCompanion
//
//  messenger.com redirige vers facebook.com/messages : sur ces pages uniquement, masque la barre
//  Facebook pour n'afficher que la messagerie. CSS seul, sans classe générée par React.
//  Ailleurs (connexion, vérification de sécurité…), la page reste intacte.
//

import WebKit

enum MessagesOnlyScript {
    static let source = #"""
(function () {
  'use strict';
  if (!/^(www\.)?facebook\.com$/.test(location.hostname)) return;
  var CLASS = 'mc-messages-only';
  var style = document.createElement('style');
  style.textContent =
    'html.' + CLASS + ' [role="banner"] { display: none !important; }' +
    // Facebook réserve la place de la barre avec cette variable.
    'html.' + CLASS + ', html.' + CLASS + ' * { --header-height: 0px !important; }';

  // La page est une application à une seule page : l'adresse change sans rechargement.
  function update() {
    var root = document.documentElement;
    if (!root) return;
    if (!style.isConnected) root.appendChild(style);
    var messages = /^\/(messages|t|e2ee)(\/|$)/.test(location.pathname);
    if (root.classList.contains(CLASS) !== messages) root.classList.toggle(CLASS, messages);
  }
  update();
  setInterval(update, 300);
})();
"""#

    @MainActor
    static func install(in configuration: WKWebViewConfiguration) {
        configuration.userContentController.addUserScript(
            WKUserScript(source: source, injectionTime: .atDocumentStart,
                         forMainFrameOnly: true, in: .world(name: "mc.messagesOnly")))
    }
}

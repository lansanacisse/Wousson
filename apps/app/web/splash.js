// Le splash disparait lorsque Flutter a rendu sa premiere image.
// Dans un fichier et non en ligne : la CSP n'autorise aucun script en ligne.
window.addEventListener('flutter-first-frame', function () {
  document.body.classList.add('flutter-ready');
});

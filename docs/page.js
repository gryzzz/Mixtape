// Langue partagée avec index.html
(function(){
  var h = document.documentElement, l = null;
  function set(x){ h.lang = x; h.setAttribute('data-lang', x); }
  try { l = localStorage.getItem('mixtape-lang'); } catch(e) {}
  if (l !== 'fr' && l !== 'en') l = (navigator.language || 'en').toLowerCase().indexOf('fr') === 0 ? 'fr' : 'en';
  set(l);
  document.addEventListener('click', function(e){
    var b = e.target.closest && e.target.closest('.lang button');
    if (!b) return;
    set(b.getAttribute('data-set'));
    try { localStorage.setItem('mixtape-lang', h.lang); } catch(x) {}
  });
})();

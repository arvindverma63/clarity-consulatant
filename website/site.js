(function () {
  var APK_URL = 'https://drive.google.com/drive/folders/16CTGflcaCkW1OovRaJaH4QxcYjOBKCtd?usp=sharing';
  var EMAIL = 'support@anktalks.in';
  var page = location.pathname.split('/').pop() || 'index.html';

  var logo =
    '<svg class="logo-mark" viewBox="0 0 40 40" aria-hidden="true">' +
      '<rect width="40" height="40" rx="11" fill="#0F766E"/>' +
      '<path d="M11 13.5a3.5 3.5 0 0 1 3.5-3.5h11a3.5 3.5 0 0 1 3.5 3.5v7a3.5 3.5 0 0 1-3.5 3.5H19l-4.6 3.6c-.6.5-1.4 0-1.4-.7V24h0a3.5 3.5 0 0 1-2-3.2z" fill="#fff"/>' +
      '<circle cx="16" cy="17" r="1.5" fill="#0F766E"/><circle cx="20" cy="17" r="1.5" fill="#0F766E"/><circle cx="24" cy="17" r="1.5" fill="#0F766E"/>' +
    '</svg>';

  var links = [
    ['index.html', 'Home'],
    ['features.html', 'Features'],
    ['experts.html', 'Experts'],
    ['about.html', 'About']
  ];

  var nav = document.getElementById('site-nav');
  if (nav) {
    nav.className = 'nav';
    nav.innerHTML =
      '<div class="nav-inner">' +
        '<a href="index.html" class="nav-logo">' + logo + '<span>Ank Talks</span></a>' +
        '<div class="nav-links" id="navLinks">' +
          links.map(function (l) {
            return '<a href="' + l[0] + '" class="nav-link' + (l[0] === page ? ' active' : '') + '">' + l[1] + '</a>';
          }).join('') +
          '<a href="' + APK_URL + '" target="_blank" rel="noopener" class="nav-cta">' +
            '<span class="ms" style="font-size:18px">download</span>Get the App</a>' +
        '</div>' +
        '<button class="nav-hamburger" aria-label="Open menu" aria-expanded="false"><span class="ms">menu</span></button>' +
      '</div>';
    var btn = nav.querySelector('.nav-hamburger');
    var menu = nav.querySelector('.nav-links');
    btn.addEventListener('click', function () {
      var open = menu.classList.toggle('open');
      btn.setAttribute('aria-expanded', open);
      btn.firstChild.textContent = open ? 'close' : 'menu';
    });
  }

  var footer = document.getElementById('site-footer');
  if (footer) {
    footer.className = 'footer';
    footer.innerHTML =
      '<div class="footer-inner">' +
        '<div class="footer-top">' +
          '<div>' +
            '<a href="index.html" class="footer-logo">' + logo + '<span>Ank Talks</span></a>' +
            '<p class="footer-tagline">Live video consultations with independent experts across law, health, finance, careers and more.</p>' +
            '<a class="footer-mail" href="mailto:' + EMAIL + '"><span class="ms">mail</span>' + EMAIL + '</a>' +
          '</div>' +
          '<div class="footer-col"><h4>Product</h4><ul>' +
            '<li><a href="features.html">Features</a></li>' +
            '<li><a href="experts.html">Expert categories</a></li>' +
            '<li><a href="about.html">About us</a></li>' +
            '<li><a href="' + APK_URL + '" target="_blank" rel="noopener">Download for Android</a></li>' +
          '</ul></div>' +
          '<div class="footer-col"><h4>Legal</h4><ul>' +
            '<li><a href="privacy.html">Privacy Policy</a></li>' +
            '<li><a href="terms.html">Terms &amp; Conditions</a></li>' +
            '<li><a href="terms.html#payments">Payments &amp; Refunds</a></li>' +
            '<li><a href="delete-account.html">Delete your account</a></li>' +
          '</ul></div>' +
          '<div class="footer-col"><h4>Support</h4><ul>' +
            '<li><a href="mailto:' + EMAIL + '">Contact support</a></li>' +
            '<li><a href="terms.html#grievance">Grievance redressal</a></li>' +
            '<li><a href="experts.html#join">Become an expert</a></li>' +
          '</ul></div>' +
        '</div>' +
        '<div class="footer-bottom">' +
          '<div>&copy; ' + new Date().getFullYear() + ' Ank Talks. All rights reserved.</div>' +
          '<div>Ank Talks is not an emergency service. In an emergency, call 112.</div>' +
        '</div>' +
      '</div>';
  }

  document.querySelectorAll('[data-apk]').forEach(function (a) {
    a.href = APK_URL; a.target = '_blank'; a.rel = 'noopener';
  });

  if ('IntersectionObserver' in window) {
    var obs = new IntersectionObserver(function (entries) {
      entries.forEach(function (e) {
        if (e.isIntersecting) { e.target.classList.add('in'); obs.unobserve(e.target); }
      });
    }, { threshold: 0.08 });
    document.querySelectorAll('.reveal').forEach(function (el) { obs.observe(el); });
  } else {
    document.querySelectorAll('.reveal').forEach(function (el) { el.classList.add('in'); });
  }

  document.querySelectorAll('.faq-q').forEach(function (q) {
    q.addEventListener('click', function () {
      var item = q.parentElement;
      var open = item.classList.toggle('open');
      q.setAttribute('aria-expanded', open);
    });
  });
})();

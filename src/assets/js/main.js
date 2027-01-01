const navbar = document.querySelector('.navbar');
const toggle = navbar.querySelector('.navbar-toggle');
const menu = document.getElementById(toggle.getAttribute('aria-controls'));
const topButton = document.getElementById('scroll-to-top-button');
const reducedMotion = matchMedia('(prefers-reduced-motion: reduce)');

function setMenu(open) {
  toggle.setAttribute('aria-expanded', String(open));
  menu.classList.toggle('in', open);
  navbar.classList.toggle('top-nav-expanded', open);
}

toggle.addEventListener('click', () => setMenu(!menu.classList.contains('in')));
menu.addEventListener('click', event => {
  if (event.target.closest('a')) setMenu(false);
});
navbar.addEventListener('keydown', event => {
  if (event.key === 'Escape' && menu.classList.contains('in')) {
    setMenu(false);
    toggle.focus();
  }
});

function updateScroll() {
  navbar.classList.toggle('top-nav-short', window.scrollY > 50);
  topButton.hidden = window.scrollY <= 200;
}

updateScroll();
window.addEventListener('scroll', updateScroll, {passive: true});
topButton.addEventListener('click', () => {
  navbar.querySelector('.brand').focus({preventScroll: true});
  window.scrollTo({top: 0, behavior: reducedMotion.matches ? 'instant' : 'smooth'});
});

// Only add tab stops where a keyboard user needs to scroll horizontally.
const overflowObserver = new ResizeObserver(entries => {
  for (const {target} of entries) {
    if (target.scrollWidth > target.clientWidth) target.tabIndex = 0;
    else target.removeAttribute('tabindex');
  }
});
document.querySelectorAll('.prose pre, .prose table').forEach(element => overflowObserver.observe(element));

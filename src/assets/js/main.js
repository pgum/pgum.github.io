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
  window.scrollTo({top: 0, behavior: reducedMotion.matches ? 'instant' : 'smooth'});
});

const header = document.querySelector('.intro-header[data-images]');
if (header) {
  const images = [JSON.parse(header.dataset.images)].flat();
  const caption = header.querySelector('.img-desc');
  function showImage() {
    const image = images[Math.floor(Math.random() * images.length)];
    const [path, description] = typeof image === 'string' ? [image, ''] : Object.entries(image)[0];
    const src = new URL(path, location.origin).href;
    header.style.backgroundImage = 'url(' + JSON.stringify(src) + ')';
    caption.textContent = description;
    caption.hidden = !description;
  }
  if (images.length) showImage();
  if (images.length > 1 && !reducedMotion.matches) setInterval(showImage, 7000);
}

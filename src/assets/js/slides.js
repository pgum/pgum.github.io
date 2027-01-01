// Measure at Reveal's logical canvas size before it scales the whole deck.
const width = 1120;
const height = 630;
const slides = document.querySelector('.reveal .slides');
slides.style.width = width + 'px';
slides.classList.add('measuring');
for (const slide of slides.children) {
  let size = parseFloat(getComputedStyle(slide).fontSize);
  while (slide.offsetHeight > height && size > 16) {
    slide.style.fontSize = --size + 'px';
  }
}
slides.classList.remove('measuring');

const menu = document.querySelector('#slide-menu');
const list = menu.querySelector('ol');
const links = Array.from(slides.children, (slide, index) => {
  const link = document.createElement('a');
  link.href = '#/' + index;
  link.textContent = slide.querySelector('h1,h2,h3,h4,h5,h6')?.textContent || 'Slide ' + (index + 1);
  link.addEventListener('click', event => {
    event.preventDefault();
    menu.hidePopover();
    Reveal.slide(index);
  });
  list.appendChild(document.createElement('li')).append(link);
  return link;
});

menu.addEventListener('toggle', event => {
  if (event.newState !== 'open') return;
  list.querySelector('[aria-current]')?.removeAttribute('aria-current');
  const current = links[Reveal.getIndices().h];
  current.setAttribute('aria-current', 'step');
  current.focus();
  current.scrollIntoView({block: 'nearest'});
});

Reveal.initialize({
  width, height,
  margin: 0.16,
  history: true,
  transition: 'none',
  slideNumber: 'c/t',
  keyboardCondition(event) {
    if (menu.matches(':popover-open')) return event.keyCode === 77;
    // Leave native link and button activation to the browser.
    return !(['Enter', ' '].includes(event.key) && event.target.closest('button, a'));
  },
  keyboard: { 77: () => menu.togglePopover() }
});

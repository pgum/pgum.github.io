const filters = [...document.querySelectorAll('.note-filters a')];
const categories = filters.map(link => link.hash.slice(1));
const select = document.querySelector('#note-tag');
const options = [...select.options].slice(1).map(option => ({option, label: option.text}));
const notes = [...document.querySelectorAll('.notes [data-category]')].map(card => ({
  card,
  tags: [...card.querySelectorAll('.topics a')].map(link => link.hash.slice(1))
}));

function fragment(category, tag) {
  return '#' + [category, tag].filter(Boolean).join('#');
}

function currentFilters() {
  const [first, second] = location.hash.slice(1).split('#');
  return categories.includes(first) ? [first, second || ''] : ['', first];
}

function filterNotes() {
  const [category, requestedTag] = currentFilters();
  select.value = requestedTag;
  const tag = select.value;
  if (!tag) select.value = '';

  const counts = new Map();
  let matches = 0;
  for (const {card, tags} of notes) {
    const inCategory = !category || card.dataset.category === category;
    if (inCategory) {
      for (const key of tags) counts.set(key, (counts.get(key) || 0) + 1);
    }
    card.hidden = !inCategory || (tag && !tags.includes(tag));
    if (!card.hidden) matches++;
  }
  for (const {option, label} of options) {
    const count = counts.get(option.value) || 0;
    option.text = `${String(count).padStart(3, '\u00a0')} | ${label}`;
    option.hidden = !count && !option.selected;
  }
  document.querySelector('#no-results').hidden = matches > 0;
  filters.forEach((link, index) => {
    if (categories[index] === category) link.setAttribute('aria-current', 'true');
    else link.removeAttribute('aria-current');
  });
}

select.addEventListener('change', () => {
  const [category] = currentFilters();
  location.hash = fragment(category, select.value);
});
filterNotes();
window.addEventListener('hashchange', filterNotes);

import assert from 'node:assert/strict';
import {execFileSync} from 'node:child_process';
import {readdirSync} from 'node:fs';
import {createServer} from 'node:http';
import handler from 'serve-handler';
import {chromium} from 'playwright-core';

const SERVER_HOST = '127.0.0.1';
const SERVER_PORT = 8080;
const DEBUG_PORT = 9222;
const PAGE_TIMEOUT_MS = 6_000;
const MOBILE_VIEWPORT_THRESHOLD = 1000;
const LIBRARY_COMPACT_MAX_WIDTH = 760;
const EXPECTED_LOGO_WIDTH = 96;
const EXPECTED_TAG_COUNT_WIDTH = 3;
const MAX_RESUME_PAGES = 2;

const NOTE_FILTERS = {
  standaloneCategory: 'checklists',
  combinedCategory: 'concepts',
  combinedTag: 'lean',
  categoryWithoutTag: 'devops',
  directTag: 'project-management',
  linkedTag: 'inspect-adapt',
  missingTag: 'tag-without-articles',
  alternateCategory: 'scenarios'
};

const origin = `http://${SERVER_HOST}:${SERVER_PORT}`;
const server = createServer((req, res) => handler(req, res, {public: '/site'}));
server.listen(SERVER_PORT, SERVER_HOST);
const browser = await chromium.launch({
  executablePath: '/usr/bin/chromium',
  args: [`--remote-debugging-port=${DEBUG_PORT}`, '--disable-dev-shm-usage']
});

async function smoke(width, height) {
  const isMobile = width < MOBILE_VIEWPORT_THRESHOLD;
  const page = await browser.newPage({viewport: {width, height}, isMobile, hasTouch: isMobile});
  page.setDefaultTimeout(PAGE_TIMEOUT_MS);
  const errors = [];
  page.on('pageerror', error => errors.push(error.message));
  page.on('response', r => {
    if (r.url().startsWith(origin) && r.status() >= 400) errors.push(r.url());
  });
  async function layout() {
    await page.waitForLoadState('load');
    const overflow = await page.evaluate(() => document.documentElement.scrollWidth - innerWidth);
    if (overflow > 1) errors.push(page.url() + ' overflow ' + overflow + 'px');
  }
  async function checkColumns() {
    const list = page.locator('.library-list');
    const configured = Number(await list.getAttribute('data-columns'));
    assert([1, 2].includes(configured));
    const actual = await list.evaluate(el => getComputedStyle(el).gridTemplateColumns.split(' ').length);
    assert.equal(actual, width <= LIBRARY_COMPACT_MAX_WIDTH ? 1 : configured);
  }
  await page.goto(origin);
  await page.locator('#resume').waitFor();
  await layout();
  assert.equal(await page.locator('img:not(.brand img)').count(), 1);
  assert.equal(await page.locator('.brand img').evaluate(img => img.naturalWidth), EXPECTED_LOGO_WIDTH);
  assert(await page.locator('.avatar').evaluate(img => img.naturalWidth > 0));
  for (const prefix of ['mailto:', 'tel:', 'https://github.com/', 'https://linkedin.com/in/']) {
    assert(await page.locator(`#contact a[href^="${prefix}"]`).count(), prefix);
  }
  const printLink = page.getByRole('link', {name: 'Resume', exact: true});
  await page.evaluate(() => {
    window.printCalls = 0;
    window.print = () => window.printCalls++;
  });
  assert(await printLink.evaluate(link => link.matches('.profile .actions a')));
  assert(await page.locator('.actions a[href^="https://linkedin.com/in/"]').isVisible());
  assert.equal(await page.locator('.navbar .print-resume').count(), 0);
  await printLink.click();
  assert.equal(await page.evaluate(() => window.printCalls), 1);
  const cv = page.locator('.print-cv');
  assert(await cv.isHidden());
  const main = await page.locator('.summary-section .summary p').first().textContent();
  assert.equal(await cv.locator('.role + p').textContent(), main);
  assert.equal(await cv.locator('.role ~ p:not(.technologies)').count(), 1);
  await page.emulateMedia({media: 'print'});
  assert(await cv.isVisible());
  assert(await page.locator('#resume').isHidden());
  assert.equal(await cv.locator('.position').count(), await page.locator('#experience .disclosure').count());
  await page.emulateMedia({media: 'screen'});
  for (const entry of await page.locator('#experience .disclosure').all()) {
    const preview = entry.locator('.entry-summary');
    assert(await preview.isVisible());
    assert.match(await preview.innerText(), /[.!?]\s+.+[.!?]/);
    assert.equal(await entry.locator('li:visible').count(), 0);
  }
  const projects = page.locator('#projects details');
  assert.equal(await projects.count(), await cv.locator('.activity').count());
  for (const project of await projects.all()) {
    const summary = project.locator('summary');
    assert(await project.locator('.details').isHidden());
    assert(await summary.getByText('Read more').isVisible());
    await summary.press('Enter');
    assert(await summary.getByText('Show less').isVisible());
    assert(await project.locator('.details').isVisible());
    await summary.press('Enter');
    assert(await project.locator('.details').isHidden());
  }
  assert.equal(await page.locator('#experience .overview .disclosure-action').count(), 0);
  const job = page.locator('#experience details').first();
  await job.getByText('Read more', {exact: true}).click();
  assert(await job.locator('.details').isVisible());
  await layout();
  await job.getByText('Show less', {exact: true}).click();
  assert(await job.locator('.details').isHidden());
  const toggle = page.locator('.navbar-toggle');
  if (await toggle.isVisible()) {
    await toggle.click();
    assert.equal(await toggle.getAttribute('aria-expanded'), 'true');
    await page.keyboard.press('Escape');
    assert.equal(await toggle.getAttribute('aria-expanded'), 'false');
    await toggle.click();
  }
  await page.locator('#main-navbar a[href="/notes"]').click();
  await page.waitForURL(/\/notes\/?$/);
  await layout();
  await checkColumns();
  await page.locator('.library-entry h2 a').first().click();
  await page.locator('.article .prose').waitFor();
  await layout();
  await page.locator('.article-links a').first().click();
  await page.waitForURL(/\/notes\/$/);
  const cards = page.locator('.library-entry');
  assert.equal(await cards.locator('details').count(), 0);
  assert(await cards.first().locator('li').first().isVisible());
  const {standaloneCategory, combinedCategory, combinedTag, categoryWithoutTag,
    directTag, linkedTag, missingTag, alternateCategory} = NOTE_FILTERS;
  const tags = page.locator('#note-tag');
  const visible = page.locator('.library-entry:visible');
  const categoryLink = category => page.locator(`.note-filters a[href="#${category}"]`);
  const activeCategory = category => page.locator(`.note-filters a[href="#${category}"][aria-current]`);
  const tagLink = tag => page.locator(`a[href="/notes/#${tag}"]`);
  const waitForTag = tag => page.waitForFunction(value => document.querySelector('#note-tag').value === value, tag);

  await categoryLink(standaloneCategory).click();
  await activeCategory(standaloneCategory).waitFor();
  assert.equal(await page.locator(`.library-entry:visible:not([data-category="${standaloneCategory}"])`).count(), 0);
  await categoryLink('').click();
  await tags.selectOption(combinedTag);
  await page.waitForURL(`${origin}/notes/#${combinedTag}`);
  const selectedOption = tags.locator(`option[value="${combinedTag}"]`);
  const taggedCards = cards.filter({has: tagLink(combinedTag)});
  const countText = String(await taggedCards.count()).padStart(EXPECTED_TAG_COUNT_WIDTH, '\u00a0');
  assert.equal(await selectedOption.textContent(), `${countText} | ${combinedTag}`);
  await categoryLink(combinedCategory).click();
  await activeCategory(combinedCategory).waitFor();
  assert.equal(await tags.inputValue(), '');
  await tags.selectOption(combinedTag);
  await page.waitForURL(`${origin}/notes/#${combinedCategory}#${combinedTag}`);
  await page.reload();
  await activeCategory(combinedCategory).waitFor();
  assert.equal(await tags.inputValue(), combinedTag);
  assert(await visible.count() > 0);
  assert.equal(await visible.count(), await taggedCards.and(page.locator(`[data-category="${combinedCategory}"]`)).count());
  assert.equal(parseInt(await selectedOption.textContent(), 10), await visible.count());
  await categoryLink('slides').click();
  await activeCategory('slides').waitFor();
  assert.equal(await tags.inputValue(), '');
  await page.goBack();
  await waitForTag(combinedTag);
  assert.equal(await tags.locator(`option[value="${categoryWithoutTag}"]`).count(), 0);
  await categoryLink('').click();
  await activeCategory('').waitFor();
  await page.goto(`${origin}/notes/#${directTag}`);
  await waitForTag(directTag);
  assert(await visible.count() > 0);
  assert.equal(await visible.count(), await visible.filter({has: tagLink(directTag)}).count());
  await page.goto(`${origin}/notes/#${missingTag}`);
  await page.locator('#no-results').waitFor();
  assert.equal(await visible.count(), 0);
  const count = await cards.count();
  assert(count > 1);
  for (const hash of [combinedCategory, alternateCategory, '[', '']) {
    await page.evaluate(value => location.hash = value, hash);
    await page.waitForFunction(() => {
      const cards = [...document.querySelectorAll('.library-entry')];
      const category = location.hash.slice(1);
      const active = cards.some(c => c.dataset.category === category);
      return cards.every(c => Boolean(c.offsetWidth) === (!active || c.dataset.category === category));
    });
  }
  await page.locator('.library-entry .topics').locator(tagLink(linkedTag)).first().click();
  await waitForTag(linkedTag);
  await layout();
  await page.locator('.note-filters a[href="#"]').click();
  await page.waitForFunction(() => !document.querySelector('#note-tag').value);
  await page.evaluate(() => window.scrollTo(0, document.body.scrollHeight));
  await page.locator('#scroll-to-top-button').click();
  await page.waitForFunction(() => window.scrollY === 0);
  await page.goto(origin + '/notes/1-preparation/');
  await layout();
  await page.locator('.contents').getByText('Read more').click();
  await page.emulateMedia({media: 'print'});
  assert(await page.locator('.contents .disclosure-action').isHidden());
  await page.emulateMedia({media: 'screen'});
  await page.locator('#toc a').first().click();
  await page.locator('.prose :target').waitFor();
  assert(await page.locator('.prose pre').count() > 0);
  await layout();
  for (const [category, section] of [[categoryWithoutTag, 'notes'], ['slides', 'slides']]) {
    await page.goto(origin + '/notes/#' + category);
    const filter = page.locator(`.note-filters a[href="#${category}"][aria-current]`);
    await filter.waitFor();
    assert.equal(await page.locator(`.library-entry:visible:not([data-category="${category}"])`).count(), 0);
    await layout();
    const current = page.locator('#main-navbar [aria-current]');
    assert.equal(await current.getAttribute('href'), '/notes');
    const entries = page.locator('.library-entry:visible');
    assert(await entries.count() > 1);
    const first = entries.first();
    const tag = first.locator('.topics a').first();
    const target = await tag.getAttribute('href');
    await tag.click();
    await page.waitForURL(origin + target);
    await page.waitForFunction(() => document.querySelector('#note-tag').value === location.hash.slice(1));
    await page.goBack();
    await filter.waitFor();
    await first.locator('h2 a').click();
    await page.waitForURL(new RegExp('/' + section + '/.+'));
    await layout();
  }
  await page.waitForFunction(() => window.Reveal?.isReady());
  const menu = page.locator('#slide-menu');
  const menuToggle = page.getByRole('button', {name: 'Slide menu'});
  const icon = await menuToggle.locator('svg').boundingBox();
  const counter = await page.locator('.slide-number').boundingBox();
  const arrow = await page.locator('.navigate-right .controls-arrow').boundingBox();
  assert(icon.x + icon.width <= counter.x && counter.x - icon.x < 64);
  assert(Math.abs(icon.y + icon.height / 2 - counter.y - counter.height / 2) < 1);
  assert(Math.abs(icon.height - arrow.height) < 1 && Math.abs(icon.y - arrow.y) < 1);
  assert(Math.abs(width - arrow.x - arrow.width - icon.x) < 1);
  await menuToggle.click();
  await menu.locator('[aria-current]').waitFor();
  assert.equal((await menu.boundingBox()).x, 0);
  await menu.locator('li a').nth(2).click();
  await menu.waitFor({state: 'hidden'});
  assert.equal(await page.evaluate(() => Reveal.getIndices().h), 2);
  await page.keyboard.press('m');
  await menu.waitFor();
  await page.keyboard.press('Escape');
  await menu.waitFor({state: 'hidden'});
  assert.equal(await page.evaluate(() => Reveal.isOverview()), false);
  await page.keyboard.press('ArrowRight');
  await page.waitForFunction(() => Reveal.getIndices().h === 3);
  await page.keyboard.press('End');
  await page.locator('section.end.present').waitFor();
  const back = page.locator('.back-to-slides');
  await back.waitFor();
  assert.equal(await page.locator('.controls .navigate-right').isVisible(), false);
  const prev = await page.locator('.controls .navigate-left').boundingBox();
  assert(prev.x + prev.width <= (await back.boundingBox()).x);
  await back.click();
  await page.locator('.note-filters a[href="#slides"][aria-current]').waitFor();
  await page.close();
  console.log(width, height, errors);
  return errors;
}

async function checkDecks() {
  const page = await browser.newPage();
  await page.goto(origin + '/notes/#slides');
  assert.equal(await page.locator('body.deck').count(), 0);
  const links = await page.locator('.library-entry[data-category="slides"] h2 a').evaluateAll(nodes => nodes.map(a => a.href));
  assert(links.length > 0);
  for (const href of links) {
    await page.goto(href);
    await page.waitForFunction(() => window.Reveal?.isReady());
    for (const width of [1280, 960]) {
      await page.setViewportSize({width, height: 720});
      const overflow = await page.evaluate(() => {
        Reveal.layout();
        const {width, height} = Reveal.getConfig();
        return Reveal.getSlides().flatMap((slide, i) => {
          Reveal.slide(i);
          return slide.scrollHeight > height + 1 || slide.scrollWidth > width + 1 ? [i] : [];
        });
      });
      assert.deepEqual(overflow, [], href + ' at ' + width);
    }
  }
  await page.close();
}

async function checkTheme() {
  const page = await browser.newPage({colorScheme: 'dark'});
  page.setDefaultTimeout(PAGE_TIMEOUT_MS);
  await page.goto(origin);
  const button = page.locator('.footer-tools a + #theme-toggle');
  const background = () => page.evaluate(() => getComputedStyle(document.body).backgroundColor);
  const dark = await background();
  assert.equal(await button.innerText(), 'Light mode');
  await page.emulateMedia({colorScheme: 'light'});
  await page.waitForSelector('html[data-theme="light"]');
  const light = await background();
  assert.notEqual(light, dark);
  await button.press('Enter');
  assert.equal(await background(), dark);
  await page.goto(origin + '/notes/');
  assert.equal(await background(), dark);
  await page.emulateMedia({media: 'print'});
  assert.equal(await background(), 'rgb(255, 255, 255)');
  await page.emulateMedia({media: 'screen'});
  await button.click();
  assert.equal(await background(), light);
  assert.equal(await page.evaluate(() => localStorage.getItem('theme')), null);
  await page.goto(origin + '/slides/introduction/');
  assert.equal(await button.count(), 0);
  assert.equal(await background(), dark);
  await page.close();
}

async function checkAccessibility() {
  const page = await browser.newPage({reducedMotion: 'reduce'});
  page.setDefaultTimeout(PAGE_TIMEOUT_MS);
  const paths = ['/', '/404.html', '/notes/'];
  for (const section of ['notes', 'slides']) {
    for (const entry of readdirSync('/site/' + section, {withFileTypes: true})) {
      if (entry.isDirectory()) paths.push('/' + section + '/' + entry.name + '/');
    }
  }

  const violations = [];
  for (const path of paths) {
    await page.goto(origin + path);
    if (path === '/') {
      await page.keyboard.press('Tab');
      await page.locator('.skip:focus-visible').waitFor();
      await page.keyboard.press('Enter');
      await page.locator('main:focus').waitFor();
    }
    if (path.startsWith('/slides/')) await page.waitForFunction(() => window.Reveal?.isReady());
    await page.evaluate(() => document.querySelectorAll('details').forEach(el => el.open = true));
    await page.addScriptTag({path: '/qa/node_modules/axe-core/axe.min.js'});
    const findings = await page.evaluate(async () => {
      const results = [];
      const count = window.Reveal ? Reveal.getSlides().length : 1;
      for (let i = 0; i < count; i++) {
        if (window.Reveal) Reveal.slide(i);
        const {violations} = await axe.run();
        for (const {id, nodes} of violations) {
          results.push({step: i + 1, id, target: nodes[0].target, reason: nodes[0].failureSummary});
        }
      }
      return results;
    });
    if (findings.length) violations.push({path, findings});
    if (!path.startsWith('/slides/')) {
      await page.locator('#theme-toggle').click();
      const dark = await page.evaluate(async () => (await axe.run()).violations.map(({id, nodes}) =>
        ({id, target: nodes[0].target, reason: nodes[0].failureSummary})));
      if (dark.length) violations.push({path, dark});
      await page.locator('#theme-toggle').click();
    }
  }
  assert.deepEqual(violations, []);
  console.log('Accessibility checked on', paths.length, 'pages');

  await page.goto(origin + '/slides/introduction/');
  await page.waitForFunction(() => window.Reveal?.isReady());
  await page.keyboard.press('Tab');
  await page.keyboard.press('Tab');
  const menuButton = page.locator('#menu-toggle');
  assert(await menuButton.evaluate(el => el.matches(':focus-visible') && getComputedStyle(el).outlineStyle !== 'none'));
  await page.keyboard.press('Space');
  await page.locator('#slide-menu a:focus').waitFor();
  await page.keyboard.press('Escape');
  await page.locator('#menu-toggle:focus').waitFor();
  assert.equal(await page.locator('.controls .navigate-right').evaluate(el => getComputedStyle(el).transitionDuration), '0s');
  await page.close();
}

async function checkResumePrint() {
  const page = await browser.newPage();
  await page.emulateMedia({media: 'print'});
  await page.goto(origin);
  assert(await page.locator('.print-cv .position').first().isVisible(), 'Missing printable experience');
  assert(await page.locator('#resume').isHidden(), 'Screen resume is visible in print');
  await page.evaluate(() => document.fonts.ready);
  const pdf = await page.pdf({format: 'A4', preferCSSPageSize: true});
  const info = execFileSync('pdfinfo', ['-'], {input: pdf, encoding: 'utf8'});
  const pages = Number(info.match(/^Pages:\s+(\d+)/m)?.[1]);
  assert(pages > 0, 'Unable to count resume pages');
  console.log(`Resume print: ${pages} A4 page(s), maximum ${MAX_RESUME_PAGES}`);
  assert(pages <= MAX_RESUME_PAGES, `Resume exceeds the ${MAX_RESUME_PAGES}-page limit by ${pages - MAX_RESUME_PAGES}`);
  await page.close();
}

try {
  if (process.argv.includes('--resume-print')) {
    await checkResumePrint();
  } else if (process.argv.includes('--audit')) {
    const {default: lighthouse} = await import('lighthouse');
    for (const path of ['/', '/notes/']) {
      const {lhr} = await lighthouse(origin + path, {
        port: DEBUG_PORT, onlyCategories: ['performance', 'accessibility']
      });
      const {performance, accessibility} = lhr.categories;
      console.log(path, 'performance', performance.score, 'accessibility', accessibility.score);
      console.log(accessibility.auditRefs.filter(a => lhr.audits[a.id].score === 0).map(a => a.id));
    }
  } else {
    const errors = [];
    for (const size of [[375, 812], [768, 1024], [1440, 900]]) errors.push(...await smoke(...size));
    assert.deepEqual(errors, []);
    await checkDecks();
    await checkTheme();
    await checkAccessibility();
  }
} finally {
  await browser.close();
  server.close();
}

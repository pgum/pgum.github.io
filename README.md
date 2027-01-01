# pgum

## Local preview

Install GNU Make and Docker with the Compose plugin. Start Docker and run
the following commands from the repository root. The first run downloads
Ruby 3.3 and installs the gems from the root lockfile inside Docker.

| Command | Purpose |
| --- | --- |
| `make help` | List targets and options. |
| `make dev` or `make run` | Serve the site and rebuild on edits. Refresh the browser to see changes. |
| `make prod` | Build with `JEKYLL_ENV=production` and serve that snapshot without watching files. |
| `make` or `make build` | Generate the production site in `_site/` and exit. |
| `make check` | Run all regression tests, as on pull requests. |
| `make tests-plugins` | Test custom Liquid includes and code snippets. |
| `make tests-browser` | Test navigation, filters, tags and slide controls in Chromium. |
| `make resume-print` | Render the resume in Chromium and fail if it exceeds two A4 pages. Also runs in `make check`. |
| `make lighthouse` | Report mobile performance and accessibility scores. |
| `make tests-site` | Build and check HTML, links, tag coverage, canonical URLs and RSS ordering. |

`make check` and `make tests-site` warn about missing local pages, assets,
anchors and external HTTP links. The checker follows redirects and checks
each external URL once, ignoring external fragments. HTTP 404 and 410
indicate broken links. Timeouts and access restrictions are reported as
unverified. Link warnings alone do not fail the build. Use
`make check EXTERNAL_LINKS=0` to skip outbound link requests.

Open <http://127.0.0.1:4000/>. Make and Docker Compose share the default
port in the tracked `.env` file. Keep secrets out of this file. Use `make dev PORT=4100` or
`make prod PORT=4100` to change the port. Stop with Ctrl+C.
Run one mode at a time because they share `_site/`. Restart after changing
`src/_config.yml` or dependencies. The preview binds to loopback only.
These commands do not push or deploy.

## Local releases

Run `make release` with Ruby 3+ and a clean Git working tree. It runs
`make check`, then creates an annotated local tag on the tested commit.
The site uses Git tags as its version history. No files are edited, pushed
or deployed. The first patch is `v0.0.1`. Subsequent releases increment
the highest local stable version. Use `make release minor`, `make release major`
or `make release 1.2.3` to choose another increment or a specific newer version.

## Code layout

- Run Jekyll from the repository root. The root Gemfile and lockfile serve
  local builds, Docker and Pages. Site content lives in `src/`.
- The homepage, indexes and articles share `src/_layouts/site.html` and
  `src/assets/css/site.css`. Edit the navigation and footer in `site-nav.html`
  and `site-footer.html`. Page-specific rules live in `resume.css`, `library.css`
  and `article.css`.
- Set each entry under `listing_columns` in `src/_config.yml` to 1 or 2
  for Notes. Screens up to 760px always use one column.
- Define note categories in `src/_data/categories.yml`. Each key matches the
  note’s `category`, with a display `label` and Font Awesome solid `icon`.
  Articles live in `src/_notes/` at `/notes/<slug>/`. Decks stay in `src/_slides/`
  at `/slides/<slug>/` and appear under `/notes/#slides`.
- Link to a tag in article prose with `#lean`, `#inspect&adapt` or
  `#"project management"`. Readers see just the term. The link opens Notes
  filtered by the tag slug, for example `/notes/#project-management`.
  Jekyll only links existing tag slugs and category keys. For example,
  `#concepts` opens that category, while `#1` stays literal unless a tag
  or category named `1` exists. Builds (including `make check`) warn once
  per article for each unknown hashtag. Quoted references such as
  `#"missing topic"` and `#"1"` always warn when unresolved. Bare numbers
  such as `#1` are silent.
  Keep using front matter `tags` to categorize the article itself. Use inline
  code for a literal hashtag.
- Notes articles use `post.html`. Set `toc: true` in front matter
  to add a collapsible table of contents. The indexes and articles share
  `page-heading.html` and `topic-links.html`.
- Notes uses the `library` layout. Notes and Slides share `library-entry.html`. Cards display `key-points` when
  available, followed by a fallback to `summary` or an excerpt.
- `src/assets/js/main.js` handles navigation and `notes.js` handles category
  and tag filters. Category links clear the tag. Select a tag after choosing
  a category to combine them, for example `/notes/#concepts#lean`.
  Counts reflect the selected category.
- Jekyll renders Markdown from `src/_slides/` into Reveal.js sections. Separate
  slides with a horizontal rule and start speaker notes with a standalone
  `Note:` paragraph. Notes are hidden during projection but public in the HTML.
  Use arrows to navigate, M for the slide menu, O for overview, F for fullscreen, B to blank
  the screen and S for speaker view.
- Regenerate `src/bober.html` in the budget app repository.
- Browser QA dependencies live in `test/browser/`. Update package.json and
  package-lock.json together. The Docker image installs them with `npm ci`.

## QA baseline

Browser tests serve the production build inside a Docker container with
external networking disabled. Chromium checks for page errors, failed local
resources and horizontal overflow at 375×812, 768×1024 and 1440×900.
The generated Bober demo is outside the test scope.

The browser suite runs axe-core on the homepage, 404 page, Notes listing,
articles with disclosures open and every slide in each deck. It also checks
keyboard navigation, focus visibility and reduced motion. Automated checks
still need manual review with assistive technology.

Offline Lighthouse accessibility scores on 2027-01-01 were 100 for Home
and 100 for Notes. External fonts and analytics were unavailable.

### Search and sharing

`src/_includes/metadata.html` builds canonical URLs, Open Graph and Twitter
cards, plus Person and Article JSON-LD. Use `meta-description` for a custom
description. Otherwise the lead, summary, subtitle or key points supply it.
RSS uses the same descriptions. Set `share-img` and `share-img-alt` together
to override the author portrait. Run `make tests-site` to validate the
production sitemap, canonical URLs, RSS and structured data.

### Site logo

Edit the light, dark and slide palettes in `src/_data/theme.yml`. Jekyll
uses them for CSS custom properties, the web manifest and the slide theme
color. The site and Reveal.js decks share `src/_includes/brand.html` and
`src/assets/css/shared.css` for the wordmark, fonts and focus styles. The solid
blue terminal mark uses `src/assets/logo.png`. Browser and app icons live
in `src/assets/favicon/` and `src/favicon.ico`.

### jekyll-toc

* https://github.com/allejo/jekyll-toc

### jekyll-revealjs 

* https://github.com/dploeger/jekyll-revealjs

### Reveal.js

* https://github.com/hakimel/reveal.js

### Beautiful Jekyll

* https://deanattali.com/beautiful-jekyll/

### images

* https://www.pxfuel.com/

### My modification to beautiful-jekyll

I have modified the original beautiful-jekyll to include two features I wanted for my own portfolio webpage - a resume page and ready to use presentations decks of slides.  
I also tried to sanitize configuration a bit, as it's now expanded to accomodate more stuff.

### Deployment

Pushing to `master` triggers the GitHub Pages deployment workflow.


---

### Sharing blog posts on social media

By default, all blog posts will have buttons at the bottom of the post to allow people to share the current page on Twitter/Facebook/LinkedIn.  You can choose to enable/disable specific social media websites in the `_config.yml` file. You can also turn off the social media buttons on specific blog posts using `social-share: false` in the YAML front matter.

### RSS feed

Beautiful Jekyll automatically generates a simple RSS feed of your blog posts, to allow others to subscribe to your posts.  If you want to add a link to your RSS feed in the footer of every page, find the `rss: false` line in `_config.yml` and change it to `rss: true`.

### Page types

- `site` is the default layout for standalone pages. It provides the navigation, main content area and footer.
- `resume`, `library` and `post` extend `site` for the homepage, Notes listing and individual notes respectively.
- `slides` builds the sections for each presentation. Its parent `reveal` supplies the dark theme and presentation controls.
- Use `layout: null` for generated files such as the RSS feed.
- If you want to completely bypass the template engine and just write your own HTML page, simply omit the YAML front matter. Only do this if you know how to write HTML!

### YAML front matter parameters

These are the main parameters you can place inside a page's YAML front matter that **Beautiful Jekyll** supports.

Parameter   | Description
----------- | -----------
title       | Page or blog post title
subtitle    | Short description of page or blog post that goes under the title
tags        | List of tags to categorize the post. Separate the tags with commas and place them inside square brackets. Example: `[personal, self help, finance]`
bigimg      | Include a large full-width image at the top of the page.  You can either give the path to a single image, or provide a list of images to cycle through (see [my personal website](https://deanattali.com/) as an example).
comments    | If you want do add comments to a specific page, use `comments: true`. Comments are automatically enabled on blog posts; to turn comments off for a specific post, use `comments: false`. Comments only work if you enable at least one provider(diqus, staticman, just-comments) in `_config.yml` file.
show-avatar | If you have an avatar configured in the `_config.yml` but you want to turn it off on a specific page, use `show-avatar: false`. If you want to turn it off by default, locate the line `show-avatar: true` in the file `_config.yml` and change the `true` to `false`; then you can selectively turn it on in specific pages using `show-avatar: true`.
image       | If you want to add a personalized image to your blog post that will show up next to the post's excerpt and on the post itself, use `image: /path/to/img`.
share-img   | If you want to specify an image to use when sharing the page on Facebook or Twitter, then provide the image's full URL here.
social-share | If you don't want to show buttons to share a blog post on social media, use `social-share: false` (this feature is turned on by default).
layout      | Defaults to `site` for standalone pages, `post` for notes and `slides` for presentations.
js          | List of local JavaScript files to include in the page (eg. `/js/mypage.js`)
ext-js      | List of external JavaScript files to include in the page (eg. `//cdnjs.cloudflare.com/ajax/libs/underscore.js/1.8.2/underscore-min.js`). External JavaScript files that support [Subresource Integrity (SRI)](https://developer.mozilla.org/en-US/docs/Web/Security/Subresource_Integrity) can be specified using the `href` and `sri` parameters eg.<br/>`href: "//code.jquery.com/jquery-3.1.1.min.js"`<br/>`sri: "sha256-hVVnYaiADRTO2PzUGmuLJr8BLUSjGIZsDYGmIJLv2b8="`
css         | List of local CSS files to include in the page
ext-css      | List of external CSS files to include in the page. External CSS files using SRI (see `ext-js` parameter) are also supported.
googlefonts | List of Google fonts to include in the page (eg. `["Monoton", "Lobster"]`)
gh-repo   | If you want to show GitHub buttons at the top of a post, this sets the GitHub repo name (eg. `daattali/beautiful-jekyll`). You must also use the `gh-badge` parameter to specify what buttons to show.
gh-badge  | Select which GitHub buttons to display, available options are: [star, watch, fork, follow]. You must also use the `gh-repo` parameter to specify the GitHub repo.

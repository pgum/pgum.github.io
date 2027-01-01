# Builds and previews share _site. Keep targets sequential even under -j.
.NOTPARALLEL:
.PHONY: all clean setup build dev run prod tests-site tests-plugins tests-browser resume-print qa-image lighthouse check release help

export LOCAL_UID := $(shell id -u)
export LOCAL_GID := $(shell id -g)
include .env
export PORT ?= $(DEFAULT_PORT)

# Flatpak editors may only have access to Docker through the host.
DOCKER := docker
ifeq ($(shell command -v docker),)
ifneq ($(shell command -v flatpak-spawn),)
DOCKER := flatpak-spawn --host --env=LOCAL_UID=$(LOCAL_UID) --env=LOCAL_GID=$(LOCAL_GID) --env=PORT=$(PORT) docker
endif
endif
COMPOSE := $(DOCKER) compose
RUN := $(COMPOSE) run --rm $(if $(wildcard CNAME),-v ./CNAME:/site/CNAME:ro)
JEKYLL := bundle exec jekyll
QA := $(DOCKER) run --rm --network none -v "$(CURDIR)/_site:/site:ro" pgum-qa
SITE := --source src --destination _site --disable-disk-cache

all: build ## Build the production site (default)

clean: ## Remove the generated site and local Jekyll and Sass caches
	rm -rf _site .jekyll-cache .sass-cache

setup: ## Prepare the output directory and build the Docker image
	mkdir -p _site
	$(COMPOSE) build

build: setup ## Generate the production site in _site/
	$(RUN) -e JEKYLL_ENV=production jekyll $(JEKYLL) build $(SITE)

dev: setup ## Start the development server and rebuild on edits
	$(RUN) --service-ports jekyll

run: dev ## Alias for dev

prod: build ## Serve a local production snapshot without watching files
	$(RUN) --service-ports -e JEKYLL_ENV=production jekyll $(JEKYLL) serve $(SITE) \
		--host 0.0.0.0 --port $(PORT) --skip-initial-build --no-watch

EXTERNAL_LINKS ?= 1
tests-site: build ## Validate site and warn on broken links (EXTERNAL_LINKS=0 for offline)
	$(RUN) -T -v ./test:/site/test:ro jekyll bundle exec ruby test/link_checker_test.rb
	$(RUN) -T -v ./test:/site/test:ro -e EXTERNAL_LINKS=$(EXTERNAL_LINKS) jekyll bundle exec ruby test/site.rb

tests-plugins: setup ## Test custom Jekyll tags
	$(RUN) -T jekyll bundle exec ruby < test/plugins.rb

qa-image:
	$(DOCKER) build -t pgum-qa test/browser

tests-browser: build qa-image ## Check navigation and layouts in Chromium
	$(QA)

resume-print: build qa-image ## Verify the printed resume fits on two A4 pages
	$(QA) --resume-print

lighthouse: build qa-image ## Measure offline performance and accessibility
	$(QA) --audit

check: tests-site tests-plugins resume-print tests-browser ## Run all regression tests

# Treat a positional version as an argument only for standalone releases.
ifneq ($(filter release,$(MAKECMDGOALS)),)
ifneq ($(firstword $(MAKECMDGOALS)),release)
$(error Run make release separately)
endif
export SITE_RELEASE := $(strip $(wordlist 2,$(words $(MAKECMDGOALS)),$(MAKECMDGOALS)) $(version))
ifneq ($(word 2,$(SITE_RELEASE)),)
$(error Provide only one release version)
endif
ifneq ($(origin version),undefined)
ifeq ($(strip $(version)),)
$(error Provide a nonempty version)
endif
endif
release_goal := $(filter patch minor major 0% 1% 2% 3% 4% 5% 6% 7% 8% 9%,$(word 2,$(MAKECMDGOALS)))
ifneq ($(release_goal),)
.PHONY: $(release_goal)
$(release_goal): release
	@:
endif
endif

release: export MAKE := $(MAKE)
release: ## Run checks and tag the current commit locally
	ruby scripts/release.rb

help: ## Show available targets and options
	@printf '%s\n' 'Usage: make <target> [PORT=$(DEFAULT_PORT)]' ''
	@awk -F ' ## ' '/^[a-z-]+:.* ## / { sub(/:.*/, "", $$1); printf "  %-17s %s\n", $$1, $$2 }' Makefile
	@printf '%s\n' '' 'Preview at http://127.0.0.1:$(PORT)/' 'Example: make dev PORT=4100'
	@printf '%s\n' 'Release: make release [patch|minor|major|X.Y.Z] (default: patch)'

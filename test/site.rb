require "json"
require "nokogiri"
require "time"
require "uri"
require "yaml"

require "./src/_lib/site_domain"

RSS_ARTICLE_LIMIT = YAML.safe_load_file("src/_config.yml").fetch("rss_article_limit")
LEGACY_DEVOPS_PATH = "/devops/"

host = SiteDomain.host
origin = "https://#{host}"
manifest = JSON.parse(File.read("_site/assets/site.webmanifest"))
abort "Wrong published domain" unless File.read("_site/CNAME").strip == host
abort "Wrong manifest domain" unless manifest.values_at("name", "short_name") == [host, host]
manifest.fetch("icons").each do |icon|
  path = File.join("_site/assets", icon.fetch("src"))
  size = File.binread(path, 8, 16).unpack("NN").join("x")
  abort "Wrong PNG dimensions for #{path}" unless size == icon.fetch("sizes")
end

pages = {}
Dir["_site/**/index.html", "_site/404.html"].each do |file|
  path = file.delete_prefix("_site").delete_suffix("index.html")
  doc = Nokogiri::HTML5.parse(File.read(file), max_errors: 10)
  abort "#{file}: #{doc.errors.join}" unless doc.errors.empty?
  abort "Wrong canonical URL for #{path}" unless doc.at_css('link[rel="canonical"]')&.[]("href") == origin + path
  pages[path] = doc
end

abort "Unexpected DevOps route" if pages.keys.any? { |path| path.start_with?(LEGACY_DEVOPS_PATH) }
articles = pages.select { |path, _| path.match?(%r{^/notes/[^/]+/$}) }
articles.each do |path, doc|
  abort "Missing article layout: #{path}" unless doc.at_css("article .prose") && doc.at_css('link[href="/assets/css/article.css"]')
  abort "Expected one article heading: #{path}" unless doc.css("h1").size == 1
  abort "Missing active collection: #{path}" unless doc.at_css("#main-navbar [aria-current]")&.[]("href") == "/notes"
end
puts "Checked #{articles.size} article layouts"

abort "Unexpected Tags page" if pages.key?("/tags/")
tags = pages.fetch("/notes/").css("#note-tag option").map { |option| option["value"] }.reject(&:empty?)
registered = YAML.safe_load_file("src/_data/categories.yml").keys
used = pages.fetch("/notes/").css(".library-entry").map { |card| card["data-category"] }
categories = registered & used
filters = pages.fetch("/notes/").css(".note-filters a[href] i").map { |icon| icon.parent["href"].delete_prefix("#") }
abort "Check category icons and filters" unless categories.sort == filters.sort
listed = pages.fetch("/notes/").css(".library-entry h2 a").map { |a| a["href"] }
decks = pages.keys.grep(%r{^/slides/[^/]+/$})
abort "Notes must list each article and deck once" unless listed.sort == (articles.keys + decks).sort
abort "Unexpected standalone Slides listing" if pages.key?("/slides/")
pages.each do |path, doc|
  doc.css("a[href], img[src], script[src], link[href]").each do |node|
    href = node["href"] || node["src"]
    next if href.match?(%r{\A(?:[a-z][a-z0-9+.-]*:|//)}i) && !href.start_with?(origin + "/")
    url = URI.join(origin + path, href)
    next unless url.host == host
    target = URI::DEFAULT_PARSER.unescape(url.path)
    target += "/" if pages.key?(target + "/")
    abort "#{path}: missing #{href}" unless File.exist?("_site#{target}")
    next if url.fragment.to_s.empty? || url.fragment.start_with?("/")
    fragment = URI::DEFAULT_PARSER.unescape(url.fragment)
    next if target == "/notes/" && (categories + tags).include?(fragment)
    abort "#{path}: missing anchor #{href}" unless pages.fetch(target).at_xpath("//*[@id=$id]", nil, id: fragment)
  end
end

feed = Nokogiri::XML(File.read("_site/feed.xml")) { |config| config.strict.nonet }
sitemap = Nokogiri::XML(File.read("_site/sitemap.xml")) { |config| config.strict.nonet }
locations = sitemap.xpath("/s:urlset/s:url/s:loc", "s" => "http://www.sitemaps.org/schemas/sitemap/0.9").map(&:text)
expected = pages.keys - ["/404.html"]
expected << "/bober.html" if File.file?("_site/bober.html")
abort "Sitemap must list each public page once" unless locations.sort == expected.map { |path| origin + path }.sort
abort "Missing sitemap in robots.txt" unless File.read("_site/robots.txt").include?("Sitemap: #{origin}/sitemap.xml")

pages.each do |path, doc|
  meta = lambda do |name|
    nodes = doc.css(%Q(meta[name="#{name}"], meta[property="#{name}"]))
    abort "Missing or duplicate #{name} on #{path}" unless nodes.one? && !nodes.first["content"].to_s.strip.empty?
    nodes.first["content"]
  end
  abort "Canonical mismatch: #{path}" unless doc.css('link[rel="canonical"]').one? && meta.call("og:url") == origin + path
  abort "Missing title: #{path}" unless doc.css("title").one? && doc.at_css("title").text.include?(meta.call("og:title"))
  %w[title description image image:alt].each do |field|
    abort "Inconsistent #{field}: #{path}" unless meta.call("og:#{field}") == meta.call("twitter:#{field}")
  end
  abort "Description mismatch: #{path}" unless meta.call("description") == meta.call("og:description")
  image = URI(meta.call("og:image"))
  abort "Invalid preview: #{path}" unless image.scheme == "https" && (image.host != host || File.file?("_site#{image.path}"))
  next unless path == "/" || articles.key?(path)

  graph = JSON.parse(doc.at_css('script[type="application/ld+json"]').text).fetch("@graph")
  author = graph.find { |node| node["@type"] == "Person" }
  abort "Invalid author: #{path}" unless author && author["name"] == meta.call("author") && author["@id"] == origin + "/#person"
  next if path == "/"

  article = graph.find { |node| node["@type"] == "Article" }
  abort "Invalid article: #{path}" unless article && article["mainEntityOfPage"] == origin + path &&
    article.dig("author", "@id") == author["@id"] && article["headline"] == meta.call("og:title")
  Time.iso8601(article.fetch("datePublished"))
end

channel = feed.at_xpath("/rss/channel")
abort "Incorrect RSS home" unless channel.at_xpath("link").text == origin + "/"
abort "Incorrect RSS self link" unless channel.at_xpath("atom:link", "atom" => "http://www.w3.org/2005/Atom")["href"] == origin + "/feed.xml"
items = channel.xpath("item")
links = items.map { |item| item.at_xpath("link").text }
abort "Wrong RSS coverage" unless links.uniq.size == [articles.size, RSS_ARTICLE_LIMIT].min && links.uniq == links
items.each do |item|
  url = item.at_xpath("link").text
  article = articles[url.delete_prefix(origin)]
  abort "Unexpected RSS URL: #{url}" unless url.start_with?(origin + "/") && article && item.at_xpath("guid").text == url
  abort "RSS summary mismatch: #{url}" unless item.at_xpath("description").text == article.at_css('meta[name="description"]')["content"]
end
dates = feed.xpath("//item/pubDate").map { |date| Time.rfc2822(date.text) }
abort "Expected recent notes first" if dates.empty? || dates != dates.sort.reverse
puts "Checked #{pages.size} pages and #{dates.size} feed dates"

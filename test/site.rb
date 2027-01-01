require "json"
require "nokogiri"
require "time"
require "uri"

origin = "https://gumulka.net"
manifest = JSON.parse(File.read("_site/assets/site.webmanifest"))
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

abort "Unexpected DevOps route" if pages.keys.any? { |path| path.start_with?("/devops/") }
articles = pages.select { |path, _| path.match?(%r{^/notes/[^/]+/$}) }
articles.each do |path, doc|
  abort "Missing article layout: #{path}" unless doc.at_css("article .prose") && doc.at_css('link[href="/assets/css/article.css"]')
  abort "Expected one article heading: #{path}" unless doc.css("h1").size == 1
  abort "Missing active collection: #{path}" unless doc.at_css("#main-navbar [aria-current]")&.[]("href") == "/notes"
end
puts "Checked #{articles.size} article layouts"

abort "Unexpected Tags page" if pages.key?("/tags/")
tags = pages.fetch("/notes/").css("#note-tag option").map { |option| option["value"] }.reject(&:empty?)
categories = pages.fetch("/notes/").css(".library-entry").map { |card| card["data-category"] }
filters = pages.fetch("/notes/").css(".note-filters a[href] i").map { |icon| icon.parent["href"].delete_prefix("#") }
abort "Check category icons and filters" unless categories.uniq.sort == filters.sort
listed = pages.fetch("/notes/").css(".library-entry h2 a").map { |a| a["href"] }
decks = pages.keys.grep(%r{^/slides/[^/]+/$})
abort "Notes must list each article and deck once" unless listed.sort == (articles.keys + decks).sort
abort "Unexpected standalone Slides listing" if pages.key?("/slides/")
pages.each do |path, doc|
  doc.css("a[href], img[src], script[src], link[href]").each do |node|
    href = node["href"] || node["src"]
    next if href.match?(%r{\A(?:[a-z][a-z0-9+.-]*:|//)}i) && !href.start_with?(origin + "/")
    url = URI.join(origin + path, href)
    next unless url.host == "gumulka.net"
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
feed.xpath("//item/link").each do |link|
  abort "Unexpected note URL: #{link.text}" unless articles.key?(link.text.delete_prefix(origin))
end
dates = feed.xpath("//item/pubDate").map { |date| Time.rfc2822(date.text) }
abort "Expected recent notes first" if dates.empty? || dates != dates.sort.reverse
puts "Checked #{pages.size} pages and #{dates.size} feed dates"

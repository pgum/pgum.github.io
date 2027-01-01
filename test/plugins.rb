require "jekyll"
require "tmpdir"
require "stringio"
require "./src/_plugins/include_absolute"
require "./src/_plugins/code_snippets"
require "./src/_plugins/site_urls"

Dir.mktmpdir do |source|
  config = Jekyll.configuration("config" => "src/_config.yml", "source" => source,
                                 "disable_disk_cache" => true)
  site = Jekyll::Site.new(config)
  Dir.mkdir("#{source}/code")
  File.write("#{source}/code/sample.txt", "first\nsecond\nthird\n")
  File.write("#{source}/message.txt", "Hello {{ include.name }}")
  render = lambda do |markup|
    Liquid::Template.parse(markup).render!({"site" => site.config}, registers: {site: site})
  end

  ["message.txt", "'message.txt'"].each do |file|
    result = render.call("{% include_absolute #{file} name='reader' %}")
    abort "Include failed: #{result}" unless result == "Hello reader"
  end

  snippet = render.call("{% code sample.txt cfrom=2 cto=3 noshell=true noout=true %}")
  abort "Wrong line range: #{snippet}" unless snippet.include?("\nsecond\nthird\n") && !snippet.include?("first")
  abort "Missing source URL" unless snippet.include?("#{config['repository_url']}/tree/#{config['repository_branch']}/src/code/sample.txt")
  selected = render.call("{% code sample.txt clines='1,3' noheader=true noshell=true noout=true %}")
  abort "Wrong line selection" unless selected.include?("\nfirst\nthird\n") && !selected.include?("sample.txt")
end
puts "Checked includes, snippet ranges, line selection and source URLs"

require "./src/_plugins/note_links"
markdown = <<~MD
  Use #lupa and #"lupa lipa", (#inspect&adapt) and #lean.
  Use #concepts. Leave #1, #unknown, C#, /page/#fragment, `#code` and [#existing](/) alone.

      #shell

  Unknown #unknown, #"missing topic", #"1" and `#literal`.
  [#unlinked](/)

MD
html = Kramdown::Document.new(markdown, input: 'GFM').to_html
template = Liquid::Template.parse("{{ html | note_links: '/notes/', tags, categories, '_notes/example.md' }}")
tags = ["lupa", "lupa lipa", "inspect&adapt", "lean", "code", "existing", "shell"].to_h { |tag| [tag, []] }
warnings = StringIO.new
begin
  original_stderr = $stderr
  $stderr = warnings
  result = template.render!("html" => html, "tags" => tags, "categories" => {"concepts" => {}})
ensure
  $stderr = original_stderr
end
expected_warnings = ['#unknown', '#"missing topic"', '#"1"']
actual = warnings.string.lines.map { |line| line[/Warning: _notes\/example.md: (.+) was left as text/, 1] }
abort "Unexpected hashtag warnings: #{warnings.string}" unless actual == expected_warnings
doc = Nokogiri::HTML5.fragment(result)
abort "Lost text around note links: #{result}" unless doc.text.start_with?("Use lupa and lupa lipa, (inspect&adapt) and lean.")
links = doc.css("a.note-tag").map { |link| [link.text, link["href"]] }
expected = [["lupa", "/notes/#lupa"], ["lupa lipa", "/notes/#lupa-lipa"],
            ["inspect&adapt", "/notes/#inspect-adapt"], ["lean", "/notes/#lean"],
            ["concepts", "/notes/#concepts"]]
abort "Unexpected note links: #{result}" unless links == expected && doc.css("a").size == 7
abort "Unknown references must stay literal" unless doc.text.include?("Leave #1, #unknown")
numeric = template.render!("html" => "<p>See #1 and #2.</p>", "tags" => {}, "categories" => {"1" => {}})
abort "Numeric category not linked correctly" unless numeric.include?('href="/notes/#1"') && numeric.include?("and #2.")
puts "Checked inline note tag links"
